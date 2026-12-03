import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:loan_ranger/src/core/persistence/preference_store.dart';
import 'package:loan_ranger/src/features/nlp/application/providers/nlp_settings_provider.dart';
import 'package:loan_ranger/src/features/nlp/domain/models/a2ui_models.dart';
import 'package:loan_ranger/src/features/nlp/domain/models/agui_events.dart';
import 'package:loan_ranger/src/features/nlp/domain/models/ai_agent_models.dart';
import 'package:loan_ranger/src/features/nlp/domain/services/agui_stream_client.dart';
import 'package:loan_ranger/src/features/nlp/domain/services/ai_agent_tool_executor.dart';
import 'package:loan_ranger/src/features/nlp/domain/services/nlp_calculator_service.dart';
import 'package:loan_ranger/src/features/settings/domain/models/app_backup_bundle.dart';
import 'package:loan_ranger/src/features/settings/domain/services/app_backup_service.dart';
import 'package:uuid/uuid.dart';

/// Orchestrates multi-turn, multimodal Gemini & AG-UI/A2UI agent runs that
/// stream live events, render interactive generative UI surfaces, and configure
/// every feature and setting in MLO-Calc.
class AiAgentProvider with ChangeNotifier {
  static const String _historyKey = 'ai_agent_chat_history_v1';
  static const int _maxPersistedMessages = 40;
  static const int _maxEventLogEntries = 200;
  static const int _maxToolSteps = 10;
  static const Uuid _uuid = Uuid();

  AiAgentProvider({
    required NLPCalculatorService nlpService,
    required NlpSettingsProvider nlpSettings,
    required AiAgentToolExecutor toolExecutor,
    required AppBackupService backupService,
    required PreferenceStore preferenceStore,
    AgUiStreamClient? agUiClient,
  }) : _nlpService = nlpService,
       _nlpSettings = nlpSettings,
       _toolExecutor = toolExecutor,
       _backupService = backupService,
       _preferenceStore = preferenceStore,
       _agUiClient = agUiClient ?? AgUiStreamClient(),
       _ownsAgUiClient = agUiClient == null;

  final NLPCalculatorService _nlpService;
  final NlpSettingsProvider _nlpSettings;
  final AiAgentToolExecutor _toolExecutor;
  final AppBackupService _backupService;
  final PreferenceStore _preferenceStore;
  final AgUiStreamClient _agUiClient;
  final bool _ownsAgUiClient;

  final List<AiAgentMessage> _messages = <AiAgentMessage>[];
  final List<Map<String, dynamic>> _apiContents = <Map<String, dynamic>>[];
  final Map<String, AppBackupBundle> _undoSnapshots =
      <String, AppBackupBundle>{};

  final StreamController<AgUiEvent> _eventController =
      StreamController<AgUiEvent>.broadcast();
  final List<AgUiEvent> _eventLog = <AgUiEvent>[];
  Map<String, dynamic> _sharedState = <String, dynamic>{};
  final Map<String, A2UiSurfaceState> _surfaces = <String, A2UiSurfaceState>{};

  String _threadId = _uuid.v4();
  String _streamingText = '';
  final List<AiAgentActionRecord> _liveTurnActions = <AiAgentActionRecord>[];
  bool _isRunning = false;
  String? _liveStatus;
  bool _loaded = false;
  Future<void>? _loadFuture;

  List<AiAgentMessage> get messages =>
      List<AiAgentMessage>.unmodifiable(_messages);
  Stream<AgUiEvent> get eventStream => _eventController.stream;
  List<AgUiEvent> get eventLog => List<AgUiEvent>.unmodifiable(_eventLog);
  Map<String, dynamic> get sharedState =>
      Map<String, dynamic>.unmodifiable(_sharedState);
  Map<String, A2UiSurfaceState> get activeSurfaces =>
      Map<String, A2UiSurfaceState>.unmodifiable(_surfaces);
  String get streamingText => _streamingText;
  List<AiAgentActionRecord> get liveTurnActions =>
      List<AiAgentActionRecord>.unmodifiable(_liveTurnActions);
  String get threadId => _threadId;
  bool get isRunning => _isRunning;
  String? get liveStatus => _liveStatus;
  bool get isLoaded => _loaded;

  Future<void> load() {
    return _loadFuture ??= _initialize();
  }

  Future<void> _initialize() async {
    try {
      await _preferenceStore.load();
      final raw = _preferenceStore.getString(_historyKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _messages.clear();
          _apiContents.clear();
          for (final item in decoded) {
            if (item is Map) {
              try {
                final msg = AiAgentMessage.fromJson(
                  Map<String, dynamic>.from(item),
                );
                _messages.add(msg);
                _appendHistoryToApiContents(msg);
                for (final surface in msg.surfaces) {
                  _surfaces[surface.surfaceId] = surface;
                }
              } catch (e) {
                debugPrint('Skipping corrupt AI Agent message: $e');
              }
            }
          }
        }
      }
    } catch (e) {
      debugPrint('AiAgentProvider.load error: $e');
    } finally {
      _loaded = true;
      notifyListeners();
    }
  }

  void _appendHistoryToApiContents(AiAgentMessage msg) {
    if (msg.isError || msg.role == AiAgentRole.system) return;
    final text = msg.text.trim();
    if (text.isEmpty) return;
    _apiContents.add(<String, dynamic>{
      'role': msg.role == AiAgentRole.user ? 'user' : 'model',
      'parts': <Map<String, dynamic>>[
        <String, dynamic>{'text': text},
      ],
    });
  }

  /// Sends a user command (with optional image/PDF attachments) to the agent,
  /// streaming AG-UI events, executing tools, and rendering any A2UI surfaces.
  Future<void> sendMessage(
    String text, {
    List<AiAgentAttachment> attachments = const <AiAgentAttachment>[],
  }) async {
    final trimmedText = text.trim();
    final validAttachments = attachments
        .where((a) => a.hasBytes)
        .toList(growable: false);
    if ((trimmedText.isEmpty && validAttachments.isEmpty) || _isRunning) {
      return;
    }

    if (!_loaded) {
      await load();
    }
    if (!_nlpSettings.isLoaded) {
      await _nlpSettings.load();
    }

    final userMessage = AiAgentMessage(
      id: _uuid.v4(),
      role: AiAgentRole.user,
      text: trimmedText.isNotEmpty
          ? trimmedText
          : 'Analyze the attached file(s) and set up the app accordingly.',
      attachments: validAttachments,
      timestamp: DateTime.now(),
    );
    _messages.add(userMessage);
    notifyListeners();

    final endpointUrl = _nlpSettings.modelConfig.agUiEndpointUrl.trim();
    final useExternalAgUi = endpointUrl.isNotEmpty;

    if (!useExternalAgUi && !_nlpSettings.hasKey) {
      _messages.add(
        AiAgentMessage(
          id: _uuid.v4(),
          role: AiAgentRole.assistant,
          text:
              'A Gemini API key is required for the AI Agent to understand commands, inspect images/rate sheets, and configure the app automatically. Tap "Configure API Key" above or open Settings to add your key.',
          timestamp: DateTime.now(),
          isError: true,
        ),
      );
      await _persistMessages();
      notifyListeners();
      return;
    }

    if (!useExternalAgUi &&
        !_nlpService.isInitialized &&
        _nlpSettings.apiKey != null) {
      await _nlpService.initialize(
        _nlpSettings.apiKey!,
        config: _nlpSettings.modelConfig,
      );
    }

    final apiCheckpointLen = _apiContents.length;
    final userParts = <Map<String, dynamic>>[
      <String, dynamic>{'text': userMessage.text},
      for (final attachment in validAttachments)
        attachment.toGeminiInlineDataPart(),
    ];
    _apiContents.add(<String, dynamic>{'role': 'user', 'parts': userParts});

    final runId = _uuid.v4();
    _isRunning = true;
    _streamingText = '';
    _liveTurnActions.clear();
    _liveStatus = validAttachments.isNotEmpty
        ? 'Analyzing attached files...'
        : 'Understanding request...';
    notifyListeners();

    final turnActions = <AiAgentActionRecord>[];
    final turnSurfaceIds = <String>[];
    var anyMutated = false;
    var finalText = '';
    String? lastModelId;
    final activeTextMessageId = _uuid.v4();
    var textStarted = false;

    try {
      final preTurnSnapshot = await _backupService.exportBundle();
      _emit(AgUiEvent.runStarted(threadId: _threadId, runId: runId));

      final initialState = await _buildCompactWorkspaceState();
      _emit(AgUiEvent.stateSnapshot(snapshot: initialState));

      if (useExternalAgUi) {
        final extOutcome = await _runExternalAgUiEndpoint(
          endpointUrl: endpointUrl,
          runId: runId,
          validAttachments: validAttachments,
          turnActions: turnActions,
          turnSurfaceIds: turnSurfaceIds,
        );
        finalText = extOutcome.finalText;
        anyMutated = extOutcome.anyMutated;
        lastModelId = 'ag-ui-remote';
      } else {
        final config = _nlpSettings.modelConfig;
        final declarations = AiAgentToolExecutor.toolDeclarationsFor(
          includeA2Ui: config.enableA2UiSurfaces,
        );
        final systemPrompt = _buildAgentSystemPrompt(
          attachmentCount: validAttachments.length,
          attachments: validAttachments,
          includeA2Ui: config.enableA2UiSurfaces,
        );

        for (var step = 0; step < _maxToolSteps; step++) {
          final stepName = 'agent_step_${step + 1}';
          _emit(
            AgUiEvent.stepStarted(
              stepName: stepName,
              threadId: _threadId,
              runId: runId,
            ),
          );

          final AiAgentModelTurn turn;
          if (config.enableAgUiStreaming) {
            var stepBuffer = '';
            turn = await _nlpService.streamAgentTurn(
              contents: _apiContents,
              functionDeclarations: declarations,
              systemPrompt: systemPrompt,
              onTextDelta: (delta) {
                if (delta.isEmpty) return;
                if (!textStarted) {
                  textStarted = true;
                  _emit(
                    AgUiEvent.textMessageStart(messageId: activeTextMessageId),
                  );
                }
                stepBuffer += delta;
                _streamingText = stepBuffer;
                _emit(
                  AgUiEvent.textMessageContent(
                    messageId: activeTextMessageId,
                    delta: delta,
                  ),
                );
                notifyListeners();
              },
            );
          } else {
            turn = await _nlpService.generateAgentTurn(
              contents: _apiContents,
              functionDeclarations: declarations,
              systemPrompt: systemPrompt,
            );
            if (turn.text.isNotEmpty) {
              if (!textStarted) {
                textStarted = true;
                _emit(
                  AgUiEvent.textMessageStart(messageId: activeTextMessageId),
                );
              }
              _streamingText = turn.text;
              _emit(
                AgUiEvent.textMessageContent(
                  messageId: activeTextMessageId,
                  delta: turn.text,
                ),
              );
              notifyListeners();
            }
          }

          lastModelId = turn.modelId;
          _apiContents.add(turn.rawContent);

          if (turn.toolCalls.isEmpty) {
            finalText = turn.text.isNotEmpty ? turn.text : _streamingText;
            _emit(
              AgUiEvent.stepFinished(
                stepName: stepName,
                threadId: _threadId,
                runId: runId,
              ),
            );
            break;
          }

          final functionResponseParts = <Map<String, dynamic>>[];
          for (final call in turn.toolCalls) {
            final toolCallId = _uuid.v4();
            _liveStatus = AiAgentToolExecutor.friendlyLabelForTool(call.name);
            _emit(
              AgUiEvent.toolCallStart(
                toolCallId: toolCallId,
                toolName: call.name,
                parentMessageId: activeTextMessageId,
              ),
            );
            _emit(
              AgUiEvent.toolCallArgs(
                toolCallId: toolCallId,
                delta: jsonEncode(call.arguments),
              ),
            );
            _emit(AgUiEvent.toolCallEnd(toolCallId: toolCallId));
            notifyListeners();

            final result = await _toolExecutor.execute(
              call.name,
              call.arguments,
              currentAttachments: validAttachments,
            );
            if (result.mutatedAppState) {
              anyMutated = true;
            }

            final record = AiAgentActionRecord(
              id: _uuid.v4(),
              toolName: call.name,
              summary: result.summary,
              arguments: call.arguments,
              result: result.data,
              success: result.success,
              mutatedAppState: result.mutatedAppState,
              targetFeatureId: result.targetFeatureId,
              timestamp: DateTime.now(),
            );
            turnActions.add(record);
            _liveTurnActions.add(record);

            final responseMap = result.toFunctionResponseMap();
            _emit(
              AgUiEvent.toolCallResult(
                toolCallId: toolCallId,
                content: jsonEncode(responseMap),
                messageId: activeTextMessageId,
              ),
            );

            _consumeA2UiToolData(result.data, turnSurfaceIds);

            if (result.mutatedAppState) {
              final nextState = await _buildCompactWorkspaceState();
              final ops = _computeStatePatch(_sharedState, nextState);
              if (ops.isNotEmpty) {
                _emit(AgUiEvent.stateDelta(delta: ops));
              }
            }

            notifyListeners();

            functionResponseParts.add(<String, dynamic>{
              'functionResponse': <String, dynamic>{
                'name': call.name,
                'response': responseMap,
              },
            });
          }

          _apiContents.add(<String, dynamic>{
            'role': 'user',
            'parts': functionResponseParts,
          });
          _liveStatus = 'Reviewing changes...';
          _streamingText = '';
          _emit(
            AgUiEvent.stepFinished(
              stepName: stepName,
              threadId: _threadId,
              runId: runId,
            ),
          );
          notifyListeners();
        }
      }

      if (textStarted) {
        _emit(AgUiEvent.textMessageEnd(messageId: activeTextMessageId));
      }

      if (finalText.trim().isEmpty) {
        finalText = _synthesizeFallbackSummary(turnActions);
      }

      final turnSurfaces = turnSurfaceIds
          .map((id) => _surfaces[id])
          .whereType<A2UiSurfaceState>()
          .toList(growable: false);

      final assistantId = _uuid.v4();
      if (anyMutated) {
        _undoSnapshots[assistantId] = preTurnSnapshot;
      }

      _messages.add(
        AiAgentMessage(
          id: assistantId,
          role: AiAgentRole.assistant,
          text: finalText.trim(),
          actions: turnActions,
          surfaces: turnSurfaces,
          modelId: lastModelId ?? _nlpSettings.modelConfig.modelId,
          timestamp: DateTime.now(),
          hasUndoSnapshot: anyMutated,
        ),
      );
      _emit(AgUiEvent.runFinished(threadId: _threadId, runId: runId));
      await _persistMessages();
    } catch (e) {
      if (textStarted) {
        _emit(AgUiEvent.textMessageEnd(messageId: activeTextMessageId));
      }
      if (_apiContents.length > apiCheckpointLen) {
        _apiContents.removeRange(apiCheckpointLen, _apiContents.length);
      }
      final friendly = _friendlyError(e);
      _emit(
        AgUiEvent.runError(
          message: friendly,
          threadId: _threadId,
          runId: runId,
        ),
      );
      _messages.add(
        AiAgentMessage(
          id: _uuid.v4(),
          role: AiAgentRole.assistant,
          text: friendly,
          actions: turnActions,
          modelId: lastModelId,
          timestamp: DateTime.now(),
          isError: true,
        ),
      );
      await _persistMessages();
    } finally {
      _isRunning = false;
      _liveStatus = null;
      _streamingText = '';
      _liveTurnActions.clear();
      notifyListeners();
    }
  }

  /// Updates an interactive A2UI surface's data model from user widget input
  /// and emits an AG-UI `STATE_DELTA` event.
  void updateSurfaceData(
    String surfaceId,
    String jsonPointerPath,
    dynamic value,
  ) {
    final existing = _surfaces[surfaceId];
    if (existing == null) return;
    final updated = existing.withDataValue(jsonPointerPath, value);
    _surfaces[surfaceId] = updated;

    for (var i = 0; i < _messages.length; i++) {
      final msg = _messages[i];
      final sIdx = msg.surfaces.indexWhere((s) => s.surfaceId == surfaceId);
      if (sIdx != -1) {
        final nextSurfaces = List<A2UiSurfaceState>.from(msg.surfaces)
          ..[sIdx] = updated;
        _messages[i] = msg.copyWith(surfaces: nextSurfaces);
      }
    }

    final normalizedPath = jsonPointerPath.startsWith('/')
        ? jsonPointerPath
        : '/$jsonPointerPath';
    _emit(
      AgUiEvent.stateDelta(
        delta: <AgUiJsonPatchOp>[
          AgUiJsonPatchOp(
            op: 'replace',
            path: '/a2ui/$surfaceId$normalizedPath',
            value: value,
          ),
        ],
      ),
    );
    unawaited(_persistMessages());
    notifyListeners();
  }

  /// Dispatches an A2UI user button action back to the agent (and optionally
  /// navigates to a target screen).
  Future<void> dispatchA2UiAction(A2UiUserAction action) async {
    _emit(AgUiEvent.custom(name: 'a2ui_user_action', value: action.toJson()));

    if (action.navigateToScreen != null &&
        action.navigateToScreen!.trim().isNotEmpty) {
      await _toolExecutor.execute('navigate_to_screen', <String, dynamic>{
        'screenId': action.navigateToScreen!.trim(),
      });
    }

    if (_isRunning) return;

    final payload = <String, dynamic>{
      'actionName': action.actionName,
      'surfaceId': action.surfaceId,
      'context': action.context,
      'dataModel': action.dataModel,
    };
    await sendMessage(
      'Execute A2UI action "${action.actionName}" from surface "${action.surfaceId}" using this updated surface state:\n${jsonEncode(payload)}',
    );
  }

  /// Reverts all app mutations performed during the turn that produced [messageId].
  Future<bool> undoMessageChanges(String messageId) async {
    final snapshot = _undoSnapshots.remove(messageId);
    if (snapshot == null) return false;

    await _backupService.importBundle(
      snapshot,
      sections: BackupSection.values.toSet(),
      mode: BackupImportMode.replace,
    );

    final idx = _messages.indexWhere((m) => m.id == messageId);
    if (idx != -1) {
      _messages[idx] = _messages[idx].copyWith(
        isUndone: true,
        hasUndoSnapshot: false,
      );
    }

    _messages.add(
      AiAgentMessage(
        id: _uuid.v4(),
        role: AiAgentRole.system,
        text: 'Reverted all changes from that step.',
        timestamp: DateTime.now(),
      ),
    );
    final nextState = await _buildCompactWorkspaceState();
    _emit(AgUiEvent.stateSnapshot(snapshot: nextState));
    await _persistMessages();
    notifyListeners();
    return true;
  }

  Future<void> clearConversation() async {
    if (_isRunning) return;
    _messages.clear();
    _apiContents.clear();
    _undoSnapshots.clear();
    _surfaces.clear();
    _eventLog.clear();
    _sharedState = <String, dynamic>{};
    _streamingText = '';
    _liveTurnActions.clear();
    _threadId = _uuid.v4();
    try {
      await _preferenceStore.load();
      await _preferenceStore.remove(_historyKey);
    } catch (e) {
      debugPrint('AiAgentProvider.clearConversation error: $e');
    }
    notifyListeners();
  }

  Future<({String finalText, bool anyMutated})> _runExternalAgUiEndpoint({
    required String endpointUrl,
    required String runId,
    required List<AiAgentAttachment> validAttachments,
    required List<AiAgentActionRecord> turnActions,
    required List<String> turnSurfaceIds,
  }) async {
    final agUiMessages = _messages
        .where((m) => !m.isError && m.role != AiAgentRole.system)
        .map(
          (m) => <String, dynamic>{
            'id': m.id,
            'role': m.role == AiAgentRole.user ? 'user' : 'assistant',
            'content': m.text,
          },
        )
        .toList(growable: false);

    final declarations = AiAgentToolExecutor.toolDeclarationsFor(
      includeA2Ui: _nlpSettings.modelConfig.enableA2UiSurfaces,
    );

    final pendingToolNames = <String, String>{};
    final pendingToolArgs = <String, StringBuffer>{};
    final completedRemoteTools = <String>{};
    final textBuffer = StringBuffer();
    var anyMutated = false;

    await for (final event in _agUiClient.runAgent(
      endpointUrl: endpointUrl,
      threadId: _threadId,
      runId: runId,
      messages: agUiMessages,
      state: _sharedState,
      tools: declarations,
    )) {
      _emit(event);
      switch (event.type) {
        case AgUiEventType.textMessageContent:
          if (event.delta != null) {
            textBuffer.write(event.delta);
            _streamingText = textBuffer.toString();
            notifyListeners();
          }
          break;
        case AgUiEventType.toolCallStart:
          if (event.toolCallId != null && event.toolName != null) {
            pendingToolNames[event.toolCallId!] = event.toolName!;
            pendingToolArgs[event.toolCallId!] = StringBuffer();
            _liveStatus = AiAgentToolExecutor.friendlyLabelForTool(
              event.toolName!,
            );
            notifyListeners();
          }
          break;
        case AgUiEventType.toolCallArgs:
          if (event.toolCallId != null && event.delta != null) {
            pendingToolArgs[event.toolCallId!]?.write(event.delta);
          }
          break;
        case AgUiEventType.toolCallResult:
          if (event.toolCallId != null) {
            completedRemoteTools.add(event.toolCallId!);
          }
          break;
        case AgUiEventType.toolCallEnd:
          final callId = event.toolCallId;
          if (callId != null &&
              pendingToolNames.containsKey(callId) &&
              !completedRemoteTools.contains(callId)) {
            final toolName = pendingToolNames[callId]!;
            final rawArgsStr = pendingToolArgs[callId]?.toString() ?? '{}';
            Map<String, dynamic> parsedArgs = <String, dynamic>{};
            try {
              final decoded = jsonDecode(rawArgsStr);
              if (decoded is Map) {
                parsedArgs = Map<String, dynamic>.from(decoded);
              }
            } catch (_) {}

            final result = await _toolExecutor.execute(
              toolName,
              parsedArgs,
              currentAttachments: validAttachments,
            );
            if (result.mutatedAppState) anyMutated = true;
            final record = AiAgentActionRecord(
              id: _uuid.v4(),
              toolName: toolName,
              summary: result.summary,
              arguments: parsedArgs,
              result: result.data,
              success: result.success,
              mutatedAppState: result.mutatedAppState,
              targetFeatureId: result.targetFeatureId,
              timestamp: DateTime.now(),
            );
            turnActions.add(record);
            _liveTurnActions.add(record);
            _emit(
              AgUiEvent.toolCallResult(
                toolCallId: callId,
                content: jsonEncode(result.toFunctionResponseMap()),
              ),
            );
            _consumeA2UiToolData(result.data, turnSurfaceIds);
            notifyListeners();
          }
          break;
        case AgUiEventType.custom:
          if (event.customName == 'a2ui' && event.customValue != null) {
            final sid = _extractSurfaceId(event.customValue!);
            if (sid != null && !turnSurfaceIds.contains(sid)) {
              turnSurfaceIds.add(sid);
            }
          }
          break;
        case AgUiEventType.runError:
          throw Exception(event.errorMessage ?? 'Remote AG-UI agent failed.');
        default:
          break;
      }
    }

    return (finalText: textBuffer.toString(), anyMutated: anyMutated);
  }

  void _consumeA2UiToolData(
    Map<String, dynamic> data,
    List<String> turnSurfaceIds,
  ) {
    final rawMsgs = data['a2uiMessages'];
    if (rawMsgs is! List) return;
    for (final rawMsg in rawMsgs) {
      if (rawMsg is! Map) continue;
      final msg = Map<String, dynamic>.from(rawMsg);
      _emit(AgUiEvent.custom(name: 'a2ui', value: msg));
      final sid = _extractSurfaceId(msg);
      if (sid != null && !turnSurfaceIds.contains(sid)) {
        turnSurfaceIds.add(sid);
      }
    }
  }

  void _emit(AgUiEvent event) {
    _eventLog.add(event);
    if (_eventLog.length > _maxEventLogEntries) {
      _eventLog.removeRange(0, _eventLog.length - _maxEventLogEntries);
    }

    if (event.type == AgUiEventType.stateSnapshot && event.snapshot != null) {
      _sharedState = Map<String, dynamic>.from(event.snapshot!);
    } else if (event.type == AgUiEventType.stateDelta &&
        event.patchOps.isNotEmpty) {
      _sharedState = AgUiStatePatcher.applyPatch(_sharedState, event.patchOps);
    } else if (event.type == AgUiEventType.custom &&
        event.customName == 'a2ui' &&
        event.customValue != null) {
      final msg = event.customValue!;
      final sid = _extractSurfaceId(msg);
      if (sid != null) {
        final existing = _surfaces[sid] ?? A2UiSurfaceState(surfaceId: sid);
        _surfaces[sid] = existing.applyMessage(msg);
      }
    }

    if (!_eventController.isClosed) {
      _eventController.add(event);
    }
  }

  String? _extractSurfaceId(Map<String, dynamic> a2uiMsg) {
    for (final key in const <String>[
      'surfaceUpdate',
      'createSurface',
      'dataModelUpdate',
      'dataModel',
      'beginRendering',
      'deleteSurface',
    ]) {
      final section = a2uiMsg[key];
      if (section is Map && section['surfaceId'] is String) {
        final sid = (section['surfaceId'] as String).trim();
        if (sid.isNotEmpty) return sid;
      }
    }
    return null;
  }

  Future<Map<String, dynamic>> _buildCompactWorkspaceState() async {
    final snap = await _toolExecutor.execute('get_app_state_snapshot', const {
      'sections': <String>[
        'calculator',
        'loan_programs',
        'templates',
        'skills',
        'profile',
        'settings',
      ],
    });
    final data = snap.data;
    final calc = data['calculator'] as Map? ?? const <String, dynamic>{};
    final programs = data['loanPrograms'] as Map? ?? const <String, dynamic>{};
    final settings = data['settings'] as Map? ?? const <String, dynamic>{};
    final profile = data['profile'] as Map? ?? const <String, dynamic>{};
    final templates =
        data['shareTemplates'] as Map? ?? const <String, dynamic>{};
    final skills = data['aiSkills'] as List? ?? const <dynamic>[];

    return <String, dynamic>{
      'themeMode': settings['themeMode'],
      'calculatorLayout': settings['calculatorLayout'],
      'selectedProgramId': programs['selectedId'],
      'programCount': (programs['programs'] as List?)?.length ?? 0,
      'templateCount': (templates['templates'] as List?)?.length ?? 0,
      'skillCount': skills.length,
      'mloName': profile['mloName'],
      'calculator': <String, dynamic>{
        'loanAmount': calc['loanAmount'],
        'price': calc['price'],
        'interestRate': calc['interestRate'],
        'termYears': calc['termYears'],
        'payment': calc['payment'],
        'pitiPayment': calc['pitiPayment'],
      },
      if (_surfaces.isNotEmpty)
        'a2ui': <String, dynamic>{
          for (final entry in _surfaces.entries)
            entry.key: entry.value.dataModel,
        },
    };
  }

  List<AgUiJsonPatchOp> _computeStatePatch(
    Map<String, dynamic> before,
    Map<String, dynamic> after, [
    String prefix = '',
  ]) {
    final ops = <AgUiJsonPatchOp>[];
    for (final entry in after.entries) {
      final path = '$prefix/${_escapePointerSegment(entry.key)}';
      if (!before.containsKey(entry.key)) {
        ops.add(AgUiJsonPatchOp(op: 'add', path: path, value: entry.value));
      } else {
        final prevVal = before[entry.key];
        final nextVal = entry.value;
        if (prevVal is Map && nextVal is Map) {
          ops.addAll(
            _computeStatePatch(
              Map<String, dynamic>.from(prevVal),
              Map<String, dynamic>.from(nextVal),
              path,
            ),
          );
        } else if (jsonEncode(prevVal) != jsonEncode(nextVal)) {
          ops.add(
            AgUiJsonPatchOp(op: 'replace', path: path, value: entry.value),
          );
        }
      }
    }
    for (final key in before.keys) {
      if (!after.containsKey(key)) {
        ops.add(
          AgUiJsonPatchOp(
            op: 'remove',
            path: '$prefix/${_escapePointerSegment(key)}',
          ),
        );
      }
    }
    return ops;
  }

  static String _escapePointerSegment(String segment) =>
      segment.replaceAll('~', '~0').replaceAll('/', '~1');

  String _buildAgentSystemPrompt({
    required int attachmentCount,
    required List<AiAgentAttachment> attachments,
    required bool includeA2Ui,
  }) {
    final attachmentNote = attachmentCount == 0
        ? ''
        : '\nCurrent user message has $attachmentCount attached file(s): '
              '${attachments.asMap().entries.map((e) => '[${e.key}] ${e.value.name} (${e.value.mimeType})').join(', ')}.';

    final a2uiGuide = !includeA2Ui
        ? ''
        : '''

7. GENERATIVE A2UI INTERACTIVE SURFACES (`render_a2ui_surface`):
   - Whenever presenting structured loan comparisons, interactive loan/rate sliders, extracted rate-sheet previews for review, or multi-field setup cards, call `render_a2ui_surface` to render a native interactive Flutter UI card directly in the chat.
   - Supported components: `Column`, `Row`, `Card`, `Section`, `Wrap`, `Divider`, `Spacer`, `Text` (usageHint: h1|h2|h3|body|caption|label), `Metric` (label, value, subtitle, tone), `Badge` (label, tone), `KeyValue` (label, value), `ProgressBar` (label, value 0..1), `Callout` (title, text, tone: info|success|warning|error), `Icon` (name), `TextField` (label, valuePath), `Slider` (label, valuePath, min, max, divisions, suffix), `Switch` (label, valuePath), `Checkbox` (label, valuePath), `ChoiceChips` (label, valuePath, options), `Button` (label, actionName, actionContext, variant: filled|tonal|outlined|text, navigateToScreen).
   - Bind component values dynamically using `{"@path": "/key"}` or `valuePath: "/key"` against `dataModel`. When a user taps an A2UI `Button`, their updated `dataModel` is sent back to you so you can immediately apply their selections using app tools.''';

    return '''
You are the MLO-Calc AI Agent — an autonomous setup, configuration, and mortgage calculation assistant built inside the MLO-Calc Flutter app.
You have direct tools to inspect and modify EVERY configurable part of the app immediately.

Core Operating Rules:
1. ACT IMMEDIATELY: When the user asks you to set up loan programs, rate sheets, templates, AI skills, qualifying ratios, MLO profile/branding, theme/layout/units, AI settings, ARM presets, or calculator quotes, call the appropriate tools right away rather than only describing how the user could do it manually.
2. INSPECT FIRST WHEN NEEDED: Call `get_app_state_snapshot` whenever you need to see existing programs, templates, skills, ratios, profile, or settings before modifying or avoiding duplicates.
3. LOAN PROGRAM & RATE SHEET IMAGES / PDFs:
   - Carefully inspect every row, column, card, or guideline in attached images or PDFs.
   - Extract all loan programs shown (e.g., Conventional, FHA, VA, USDA, Jumbo, Non-QM, DSCR, Bank Statement, Portfolio, or custom lender programs).
   - Map each to `upsert_loan_program` with accurate `name`, `description`, `type` (`conventional`, `fha`, `va`, `usda`, `jumbo`, `nonQm`, `custom`), `housingRatio`, `debtRatio`, `minDownPaymentPercent`, `maxLoanAmount`, MI/UFMIP/funding fee percentages, and `rateSheetRate` if an interest rate is shown.
   - If a column like front-end/back-end DTI is omitted on an image, infer sensible industry defaults for that program type and explicitly note which values were inferred in your final reply.
   - Call `upsert_loan_program` for every program in the image so the app is immediately populated.
4. COMPANY LOGO IMAGES:
   - If the user attaches a logo image and asks to use it for branding, call `update_mlo_profile` with `useAttachedImageIndexAsLogo` set to the 0-based index among attached images.
5. SHARE TEMPLATES (`upsert_share_template`):
   - Always use supported double-brace tokens: {{borrower_name}}, {{scenario_name}}, {{loan_amount}}, {{interest_rate}}, {{term_years}}, {{pi_payment}}, {{piti_payment}}, {{monthly_tax}}, {{monthly_insurance}}, {{monthly_mi}}, {{monthly_hoa}}, {{cash_to_close}}, {{price}}, {{down_payment}}, {{mlo_name}}, {{mlo_nmls}}, {{mlo_company}}, {{mlo_phone}}, {{mlo_email}}, {{apply_line}}, {{disclaimer}}, {{calculator_link}}.
6. AI SKILLS (`upsert_ai_skill`):
   - Always use supported double-brace placeholders: {{loanAmount}}, {{price}}, {{downPayment}}, {{interestRate}}, {{termYears}}, {{payment}}, {{piti}}, {{propertyTax}}, {{homeInsurance}}, {{mortgageInsurance}}, {{hoa}}, {{annualIncome}}, {{monthlyDebt}}, {{programName}}, {{mloName}}, {{mloNmls}}, {{mloCompany}}, {{userInput}}.$a2uiGuide
8. SUMMARIZE CLEARLY: After tool calls complete, summarize concisely what was created, updated, or calculated, and note any inferred defaults.$attachmentNote''';
  }

  String _synthesizeFallbackSummary(List<AiAgentActionRecord> actions) {
    if (actions.isEmpty) {
      return 'Completed without making changes.';
    }
    final succeeded = actions.where((a) => a.success).toList();
    final failed = actions.where((a) => !a.success).toList();
    final buffer = StringBuffer();
    if (succeeded.isNotEmpty) {
      buffer.writeln('Completed ${succeeded.length} action(s):');
      for (final a in succeeded) {
        buffer.writeln('• ${a.summary}');
      }
    }
    if (failed.isNotEmpty) {
      buffer.writeln('Failed ${failed.length} action(s):');
      for (final a in failed) {
        buffer.writeln('• ${a.summary}');
      }
    }
    return buffer.toString().trim();
  }

  String _friendlyError(Object e) {
    final msg = e.toString();
    if (e is SocketException || msg.contains('SocketException')) {
      return 'Network error while contacting the AI agent. Please check your connection and try again.';
    }
    if (e is TimeoutException || msg.contains('TimeoutException')) {
      return 'The AI agent took too long to respond. Try a smaller image or simpler request.';
    }
    if (msg.contains('429') || msg.toLowerCase().contains('quota')) {
      return 'Gemini API quota or rate limit reached. Try again shortly or switch models in Settings.';
    }
    if (msg.contains('401') || msg.contains('403') || msg.contains('API key')) {
      return 'Gemini API key was rejected. Check your key in Settings.';
    }
    return 'Agent error: $msg';
  }

  Future<void> _persistMessages() async {
    try {
      await _preferenceStore.load();
      final recent = _messages.length > _maxPersistedMessages
          ? _messages.sublist(_messages.length - _maxPersistedMessages)
          : _messages;
      await _preferenceStore.setString(
        _historyKey,
        jsonEncode(recent.map((m) => m.toJson()).toList(growable: false)),
      );
    } catch (e) {
      debugPrint('AiAgentProvider._persistMessages error: $e');
    }
  }

  @override
  void dispose() {
    if (_ownsAgUiClient) {
      _agUiClient.dispose();
    }
    unawaited(_eventController.close());
    super.dispose();
  }
}
