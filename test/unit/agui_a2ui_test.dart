import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:loan_ranger/src/core/di/service_locator.dart';
import 'package:loan_ranger/src/core/persistence/preference_store.dart';
import 'package:loan_ranger/src/core/persistence/secure_store.dart';
import 'package:loan_ranger/src/core/services/connectivity_service.dart';
import 'package:loan_ranger/src/core/theme/theme_provider.dart';
import 'package:loan_ranger/src/core/utils/unit_conversion.dart';
import 'package:loan_ranger/src/features/arm/domain/services/arm_preset_service.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/calculator_provider.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/layout_preference_provider.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/amortization_service.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/core_calculation_service.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/persistence_service.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/qualification_service.dart';
import 'package:loan_ranger/src/features/loan_programs/application/providers/loan_programs_provider.dart';
import 'package:loan_ranger/src/features/nlp/application/providers/ai_agent_provider.dart';
import 'package:loan_ranger/src/features/nlp/application/providers/ai_skills_provider.dart';
import 'package:loan_ranger/src/features/nlp/application/providers/nlp_settings_provider.dart';
import 'package:loan_ranger/src/features/nlp/domain/models/a2ui_models.dart';
import 'package:loan_ranger/src/features/nlp/domain/models/agui_events.dart';
import 'package:loan_ranger/src/features/nlp/domain/models/ai_model_config.dart';
import 'package:loan_ranger/src/features/nlp/domain/services/agui_stream_client.dart';
import 'package:loan_ranger/src/features/nlp/domain/services/ai_agent_tool_executor.dart';
import 'package:loan_ranger/src/features/nlp/domain/services/nlp_cache_service.dart';
import 'package:loan_ranger/src/features/nlp/domain/services/nlp_calculator_service.dart';
import 'package:loan_ranger/src/features/nlp/presentation/screens/ai_agent_screen.dart';
import 'package:loan_ranger/src/features/nlp/presentation/widgets/a2ui_surface_renderer.dart';
import 'package:loan_ranger/src/features/nlp/presentation/widgets/agui_inspector_sheet.dart';
import 'package:loan_ranger/src/features/qualification/application/providers/qualifying_ratios_provider.dart';
import 'package:loan_ranger/src/features/settings/domain/providers/mlo_profile_provider.dart';
import 'package:loan_ranger/src/features/settings/domain/services/app_backup_service.dart';
import 'package:loan_ranger/src/features/share/application/providers/share_templates_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ProtocolHarness {
  _ProtocolHarness({http.Client? httpClient, AgUiStreamClient? agUiClient}) {
    prefs = PreferenceStore();
    secure = InMemorySecureStore();
    mlo = MloProfileProvider(preferenceStore: prefs, secureStore: secure);
    theme = ThemeProvider(preferenceStore: prefs);
    layout = LayoutPreferenceProvider(preferenceStore: prefs);
    units = UnitConversionProvider(preferenceStore: prefs);
    ratios = QualifyingRatiosProvider(preferenceStore: prefs);
    programs = LoanProgramsProvider(preferenceStore: prefs);
    templates = ShareTemplatesProvider(preferenceStore: prefs);
    connectivity = ConnectivityService();
    nlpCache = NlpCacheService(secureStore: secure, preferenceStore: prefs);
    nlpCalc = NLPCalculatorService(httpClient: httpClient);
    nlp = NlpSettingsProvider(
      connectivity: connectivity,
      cache: nlpCache,
      calculatorService: nlpCalc,
      secureStore: secure,
      preferenceStore: prefs,
    );
    skills = AiSkillsProvider(preferenceStore: prefs);
    calc = CalculatorProvider(
      coreCalculationService: serviceLocator<CoreCalculationService>(),
      amortizationService: serviceLocator<AmortizationService>(),
      qualificationService: serviceLocator<QualificationService>(),
      persistenceService: CalculatorPersistenceService(
        secureStore: secure,
        legacyStore: prefs,
      ),
    );
    armStorage = ArmPresetStorage(secureStore: secure);
    backup = AppBackupService(
      mloProfile: mlo,
      theme: theme,
      layout: layout,
      units: units,
      ratios: ratios,
      loanPrograms: programs,
      shareTemplates: templates,
      nlpSettings: nlp,
      aiSkills: skills,
      calculator: calc,
      preferenceStore: prefs,
      armPresetStorage: armStorage,
    );
    executor = AiAgentToolExecutor(
      mloProfile: mlo,
      theme: theme,
      layout: layout,
      units: units,
      ratios: ratios,
      loanPrograms: programs,
      shareTemplates: templates,
      nlpSettings: nlp,
      aiSkills: skills,
      calculator: calc,
      preferenceStore: prefs,
      armPresetStorage: armStorage,
    );
    agent = AiAgentProvider(
      nlpService: nlpCalc,
      nlpSettings: nlp,
      toolExecutor: executor,
      backupService: backup,
      preferenceStore: prefs,
      agUiClient: agUiClient,
    );
  }

  late final PreferenceStore prefs;
  late final InMemorySecureStore secure;
  late final MloProfileProvider mlo;
  late final ThemeProvider theme;
  late final LayoutPreferenceProvider layout;
  late final UnitConversionProvider units;
  late final QualifyingRatiosProvider ratios;
  late final LoanProgramsProvider programs;
  late final ShareTemplatesProvider templates;
  late final ConnectivityService connectivity;
  late final NlpCacheService nlpCache;
  late final NLPCalculatorService nlpCalc;
  late final NlpSettingsProvider nlp;
  late final AiSkillsProvider skills;
  late final CalculatorProvider calc;
  late final ArmPresetStorage armStorage;
  late final AppBackupService backup;
  late final AiAgentToolExecutor executor;
  late final AiAgentProvider agent;

  Future<void> loadAll({String? apiKey}) async {
    if (apiKey != null) {
      await secure.write(key: 'geminiApiKey', value: apiKey);
    }
    await prefs.load();
    await Future.wait([
      mlo.load(),
      theme.load(),
      layout.load(),
      units.load(),
      ratios.load(),
      programs.load(),
      templates.load(),
      skills.load(),
      nlp.load(),
      agent.load(),
      calc.initialize(),
    ]);
  }

  void dispose() {
    agent.dispose();
    mlo.dispose();
    theme.dispose();
    layout.dispose();
    units.dispose();
    ratios.dispose();
    programs.dispose();
    templates.dispose();
    nlp.dispose();
    skills.dispose();
    calc.dispose();
    connectivity.dispose();
    nlpCalc.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await configureDependencies();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'calculator_layout': 'classic',
    });
  });

  group('AG-UI Protocol Unit Tests', () {
    test('round-trips AG-UI events and SSE frames across all event types', () {
      final events = <AgUiEvent>[
        AgUiEvent.runStarted(threadId: 't1', runId: 'r1'),
        AgUiEvent.stepStarted(stepName: 'step_1', threadId: 't1', runId: 'r1'),
        AgUiEvent.textMessageStart(messageId: 'm1'),
        AgUiEvent.textMessageContent(messageId: 'm1', delta: 'Hello '),
        AgUiEvent.textMessageEnd(messageId: 'm1'),
        AgUiEvent.toolCallStart(
          toolCallId: 'tc1',
          toolName: 'configure_calculator',
        ),
        AgUiEvent.toolCallArgs(toolCallId: 'tc1', delta: '{"price":500000}'),
        AgUiEvent.toolCallEnd(toolCallId: 'tc1'),
        AgUiEvent.toolCallResult(toolCallId: 'tc1', content: '{"ok":true}'),
        AgUiEvent.stateSnapshot(snapshot: {'themeMode': 'dark'}),
        AgUiEvent.stateDelta(
          delta: const [
            AgUiJsonPatchOp(op: 'replace', path: '/themeMode', value: 'light'),
          ],
        ),
        AgUiEvent.custom(name: 'a2ui', value: {'surfaceId': 's1'}),
        AgUiEvent.runFinished(threadId: 't1', runId: 'r1'),
        AgUiEvent.runError(message: 'boom', threadId: 't1', runId: 'r1'),
      ];

      for (final event in events) {
        final decoded = AgUiEvent.fromJson(event.toJson());
        expect(decoded.type, event.type);
        expect(event.toSseFrame(), startsWith('data: '));
      }
    });

    test(
      'AgUiSseParser parses chunked SSE streams and ignores comments and [DONE]',
      () async {
        final sseText = [
          ': keepalive comment\n\n',
          AgUiEvent.runStarted(threadId: 't1', runId: 'r1').toSseFrame(),
          AgUiEvent.textMessageContent(
            messageId: 'm1',
            delta: 'Chunk 1',
          ).toSseFrame(),
          'data: [DONE]\n\n',
        ].join();

        final bytes = utf8.encode(sseText);
        // Split arbitrarily across byte boundaries to test chunk buffering.
        final stream = Stream<List<int>>.fromIterable(<List<int>>[
          bytes.sublist(0, 17),
          bytes.sublist(17, 65),
          bytes.sublist(65),
        ]);

        final parsed = await AgUiSseParser.parseByteStream(stream).toList();
        expect(parsed.length, 2);
        expect(parsed[0].type, AgUiEventType.runStarted);
        expect(parsed[1].type, AgUiEventType.textMessageContent);
        expect(parsed[1].delta, 'Chunk 1');
      },
    );

    test('AgUiStatePatcher applies add, replace, and remove RFC 6902 ops', () {
      final initial = <String, dynamic>{
        'theme': 'light',
        'calc': {'rate': 6.5, 'legacy': true},
      };

      final patched = AgUiStatePatcher.applyPatch(initial, const [
        AgUiJsonPatchOp(op: 'replace', path: '/theme', value: 'dark'),
        AgUiJsonPatchOp(op: 'add', path: '/calc/price', value: 450000),
        AgUiJsonPatchOp(op: 'remove', path: '/calc/legacy'),
      ]);

      expect(patched['theme'], 'dark');
      expect((patched['calc'] as Map)['price'], 450000);
      expect((patched['calc'] as Map).containsKey('legacy'), isFalse);
      // Original map stays immutable.
      expect(initial['theme'], 'light');
    });

    test('AgUiStreamClient posts RunAgentInput and streams events', () async {
      late Map<String, dynamic> capturedBody;
      final mockHttp = MockClient.streaming((request, bodyStream) async {
        final rawBody = await bodyStream.bytesToString();
        capturedBody = jsonDecode(rawBody) as Map<String, dynamic>;
        final payload = [
          AgUiEvent.runStarted(threadId: 'th_1', runId: 'run_1').toSseFrame(),
          AgUiEvent.textMessageContent(
            messageId: 'm1',
            delta: 'Hi!',
          ).toSseFrame(),
          AgUiEvent.runFinished(threadId: 'th_1', runId: 'run_1').toSseFrame(),
        ].join();
        return http.StreamedResponse(
          Stream<List<int>>.value(utf8.encode(payload)),
          200,
          headers: {'content-type': 'text/event-stream'},
        );
      });

      final client = AgUiStreamClient(httpClient: mockHttp);
      final events = await client
          .runAgent(
            endpointUrl: 'https://agent.example.com/ag-ui',
            threadId: 'th_1',
            runId: 'run_1',
            messages: const [
              {'id': 'u1', 'role': 'user', 'content': 'Hello'},
            ],
            state: const {'themeMode': 'light'},
            tools: const [],
          )
          .toList();

      expect(capturedBody['threadId'], 'th_1');
      expect(capturedBody['runId'], 'run_1');
      expect(events.map((e) => e.type).toList(), [
        AgUiEventType.runStarted,
        AgUiEventType.textMessageContent,
        AgUiEventType.runFinished,
      ]);
      client.dispose();
    });
  });

  group('A2UI Protocol Unit Tests', () {
    test(
      'A2UiJsonPointer reads, writes, and resolves bindings + interpolation',
      () {
        var model = <String, dynamic>{
          'loan': {'price': 500000, 'rate': 6.25},
        };
        expect(A2UiJsonPointer.read(model, '/loan/price'), 500000);

        model = A2UiJsonPointer.write(model, '/loan/rate', 5.875);
        expect(A2UiJsonPointer.read(model, '/loan/rate'), 5.875);

        expect(
          A2UiJsonPointer.resolveBoundValue({'@path': '/loan/rate'}, model),
          5.875,
        );
        expect(
          A2UiJsonPointer.resolveBoundValue({
            '@path': '/loan/missing',
            'literalString': 'Fallback',
          }, model),
          'Fallback',
        );
        expect(
          A2UiJsonPointer.resolveBoundValue(
            'Rate is {{/loan/rate}}% on {{/loan/price}}',
            model,
          ),
          'Rate is 5.875% on 500000',
        );
      },
    );

    test(
      'A2UiSurfaceState applies surfaceUpdate (flat & nested), dataModelUpdate, beginRendering, and deleteSurface',
      () {
        var surface = const A2UiSurfaceState(surfaceId: 's1');

        surface = surface.applyMessage({
          'surfaceUpdate': {
            'surfaceId': 's1',
            'components': [
              {
                'id': 'root',
                'component': 'Column',
                'children': {
                  'explicitList': ['title', 'subtitle'],
                },
              },
              {
                'id': 'title',
                'component': {
                  'Text': {
                    'text': {'@path': '/scenario/title'},
                  },
                },
              },
              {
                'id': 'subtitle',
                'component': 'Text',
                'properties': {
                  'text': {'@path': '/scenario/rate'},
                },
              },
            ],
          },
        });
        surface = surface.applyMessage({
          'dataModelUpdate': {
            'surfaceId': 's1',
            'path': '/scenario',
            'contents': [
              {'key': 'title', 'valueString': 'FHA 30-Year'},
              {'key': 'rate', 'valueNumber': 6.125},
            ],
          },
        });
        expect(surface.isReady, isFalse);

        surface = surface.applyMessage({
          'beginRendering': {'surfaceId': 's1', 'root': 'root'},
        });
        expect(surface.isReady, isTrue);
        expect(surface.rootId, 'root');
        expect(
          A2UiJsonPointer.read(surface.dataModel, '/scenario/title'),
          'FHA 30-Year',
        );
        expect(
          A2UiJsonPointer.read(surface.dataModel, '/scenario/rate'),
          6.125,
        );

        surface = surface.applyMessage({
          'deleteSurface': {'surfaceId': 's1'},
        });
        expect(surface.isReady, isFalse);
        expect(surface.components, isEmpty);
      },
    );

    test(
      'AiAgentToolExecutor executes render_a2ui_surface and update_a2ui_surface_data',
      () async {
        final h = _ProtocolHarness();
        await h.loadAll();

        final renderRes = await h.executor.execute('render_a2ui_surface', {
          'surfaceId': 'quote_card',
          'title': 'Quick Loan Card',
          'root': 'col',
          'components': [
            {
              'id': 'col',
              'component': 'Column',
              'children': ['rate_metric'],
            },
            {
              'id': 'rate_metric',
              'component': 'Metric',
              'properties': {
                'label': 'Rate',
                'value': {'@path': '/rateLabel'},
              },
            },
          ],
          'dataModel': {'rateLabel': '6.250%'},
        });

        expect(renderRes.success, isTrue);
        expect(renderRes.mutatedAppState, isFalse);
        expect((renderRes.data['a2uiMessages'] as List).length, 3);

        final updateRes = await h.executor.execute('update_a2ui_surface_data', {
          'surfaceId': 'quote_card',
          'path': '/',
          'updates': {'rateLabel': '5.990%'},
        });
        expect(updateRes.success, isTrue);
        expect((updateRes.data['a2uiMessages'] as List).length, 1);

        h.dispose();
      },
    );
  });

  group('End-to-End Gemini SSE Streaming + AG-UI + A2UI', () {
    test(
      'streams Gemini SSE chunks, emits AG-UI lifecycle events, and attaches A2UI surface',
      () async {
        var callCount = 0;
        final mockHttp = MockClient.streaming((request, bodyStream) async {
          callCount++;
          if (callCount == 1) {
            final sse = [
              'data: ${jsonEncode({
                'candidates': [
                  {
                    'content': {
                      'role': 'model',
                      'parts': [
                        {
                          'functionCall': {
                            'name': 'render_a2ui_surface',
                            'args': {
                              'surfaceId': 'builder_1',
                              'title': 'Loan Builder',
                              'root': 'root_col',
                              'components': [
                                {
                                  'id': 'root_col',
                                  'component': 'Column',
                                  'children': ['rate_slider', 'apply_btn'],
                                },
                                {
                                  'id': 'rate_slider',
                                  'component': 'Slider',
                                  'properties': {'label': 'Interest Rate', 'valuePath': '/rate', 'min': 3.0, 'max': 10.0, 'divisions': 28, 'suffix': '%'},
                                },
                                {
                                  'id': 'apply_btn',
                                  'component': 'Button',
                                  'properties': {'label': 'Apply Rate', 'actionName': 'apply_rate'},
                                },
                              ],
                              'dataModel': {'rate': 6.25},
                            },
                          },
                          'thoughtSignature': 'sig_stream_1',
                        },
                      ],
                    },
                  },
                ],
              })}\n\n',
            ].join();
            return http.StreamedResponse(
              Stream<List<int>>.value(utf8.encode(sse)),
              200,
              headers: {'content-type': 'text/event-stream'},
            );
          }

          final sseText = [
            'data: ${jsonEncode({
              'candidates': [
                {
                  'content': {
                    'role': 'model',
                    'parts': [
                      {'text': 'Here is your '},
                    ],
                  },
                },
              ],
            })}\n\n',
            'data: ${jsonEncode({
              'candidates': [
                {
                  'content': {
                    'role': 'model',
                    'parts': [
                      {'text': 'interactive builder!'},
                    ],
                  },
                },
              ],
            })}\n\n',
          ].join();
          return http.StreamedResponse(
            Stream<List<int>>.value(utf8.encode(sseText)),
            200,
            headers: {'content-type': 'text/event-stream'},
          );
        });

        final h = _ProtocolHarness(httpClient: mockHttp);
        await h.loadAll(apiKey: 'AIza-stream-test');

        final emitted = <AgUiEvent>[];
        final sub = h.agent.eventStream.listen(emitted.add);

        await h.agent.sendMessage('Show me an interactive loan builder');
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await sub.cancel();

        expect(callCount, 2);
        final types = emitted.map((e) => e.type).toList();
        expect(types, contains(AgUiEventType.runStarted));
        expect(types, contains(AgUiEventType.stateSnapshot));
        expect(types, contains(AgUiEventType.stepStarted));
        expect(types, contains(AgUiEventType.toolCallStart));
        expect(types, contains(AgUiEventType.toolCallResult));
        expect(types, contains(AgUiEventType.custom));
        expect(types, contains(AgUiEventType.textMessageStart));
        expect(types, contains(AgUiEventType.textMessageContent));
        expect(types, contains(AgUiEventType.textMessageEnd));
        expect(types, contains(AgUiEventType.runFinished));

        final assistantMsg = h.agent.messages.last;
        expect(assistantMsg.text, 'Here is your interactive builder!');
        expect(assistantMsg.surfaces.length, 1);
        expect(assistantMsg.surfaces.first.surfaceId, 'builder_1');
        expect(
          A2UiJsonPointer.read(assistantMsg.surfaces.first.dataModel, '/rate'),
          6.25,
        );

        h.dispose();
      },
    );

    test(
      'connects to an external AG-UI HTTP SSE endpoint when configured',
      () async {
        final mockAgUiHttp = MockClient.streaming((request, bodyStream) async {
          final sse = [
            AgUiEvent.runStarted(
              threadId: 'ext_t1',
              runId: 'ext_r1',
            ).toSseFrame(),
            AgUiEvent.custom(
              name: 'a2ui',
              value: {
                'surfaceUpdate': {
                  'surfaceId': 'ext_surface',
                  'components': [
                    {
                      'id': 't1',
                      'component': 'Text',
                      'properties': {
                        'text': {'@path': '/msg'},
                      },
                    },
                  ],
                },
              },
            ).toSseFrame(),
            AgUiEvent.custom(
              name: 'a2ui',
              value: {
                'dataModelUpdate': {
                  'surfaceId': 'ext_surface',
                  'path': '/',
                  'value': {'msg': 'From Remote AG-UI Server'},
                },
              },
            ).toSseFrame(),
            AgUiEvent.custom(
              name: 'a2ui',
              value: {
                'beginRendering': {'surfaceId': 'ext_surface', 'root': 't1'},
              },
            ).toSseFrame(),
            AgUiEvent.textMessageContent(
              messageId: 'm_ext',
              delta: 'Rendered from external AG-UI!',
            ).toSseFrame(),
            AgUiEvent.runFinished(
              threadId: 'ext_t1',
              runId: 'ext_r1',
            ).toSseFrame(),
          ].join();
          return http.StreamedResponse(
            Stream<List<int>>.value(utf8.encode(sse)),
            200,
            headers: {'content-type': 'text/event-stream'},
          );
        });

        final h = _ProtocolHarness(
          agUiClient: AgUiStreamClient(httpClient: mockAgUiHttp),
        );
        await h.loadAll();
        await h.nlp.updateModelConfig(
          const AiModelConfig(
            agUiEndpointUrl: 'https://agent.example.com/ag-ui',
          ),
        );

        await h.agent.sendMessage('Hello remote agent');

        final msg = h.agent.messages.last;
        expect(msg.isError, isFalse);
        expect(msg.text, 'Rendered from external AG-UI!');
        expect(msg.surfaces.length, 1);
        expect(msg.surfaces.first.surfaceId, 'ext_surface');
        expect(
          A2UiJsonPointer.read(msg.surfaces.first.dataModel, '/msg'),
          'From Remote AG-UI Server',
        );

        h.dispose();
      },
    );
  });

  group('A2UI Renderer, Two-Way Action & AG-UI Inspector Widget Tests', () {
    testWidgets(
      'renders interactive A2UI components, emits STATE_DELTA on edits, dispatches action, and opens AG-UI Inspector',
      (tester) async {
        var round = 0;
        String? capturedActionMessage;
        final mockHttp = MockClient.streaming((request, bodyStream) async {
          round++;
          final body =
              jsonDecode(await bodyStream.bytesToString())
                  as Map<String, dynamic>;
          final contents = body['contents'] as List;
          if (round >= 3) {
            final lastUser = contents.last as Map;
            capturedActionMessage =
                ((lastUser['parts'] as List).first as Map)['text'] as String?;
          }

          if (round == 1) {
            final sse = [
              'data: ${jsonEncode({
                'candidates': [
                  {
                    'content': {
                      'role': 'model',
                      'parts': [
                        {
                          'functionCall': {
                            'name': 'render_a2ui_surface',
                            'args': {
                              'surfaceId': 'interactive_form',
                              'title': 'Scenario Setup',
                              'root': 'root_col',
                              'components': [
                                {
                                  'id': 'root_col',
                                  'component': 'Column',
                                  'children': ['headline', 'kpi', 'price_input', 'io_switch', 'term_chips', 'apply_button'],
                                },
                                {
                                  'id': 'headline',
                                  'component': 'Text',
                                  'properties': {'text': 'Adjust and Apply', 'usageHint': 'h3'},
                                },
                                {
                                  'id': 'kpi',
                                  'component': 'Metric',
                                  'properties': {
                                    'label': 'Price',
                                    'value': {'@path': '/price'},
                                    'tone': 'info',
                                  },
                                },
                                {
                                  'id': 'price_input',
                                  'component': 'TextField',
                                  'properties': {'label': 'Purchase Price', 'valuePath': '/price'},
                                },
                                {
                                  'id': 'io_switch',
                                  'component': 'Switch',
                                  'properties': {'label': 'Interest Only', 'valuePath': '/interestOnly'},
                                },
                                {
                                  'id': 'term_chips',
                                  'component': 'ChoiceChips',
                                  'properties': {
                                    'label': 'Term',
                                    'valuePath': '/term',
                                    'options': ['15 yr', '30 yr'],
                                  },
                                },
                                {
                                  'id': 'apply_button',
                                  'component': 'Button',
                                  'properties': {'label': 'Apply Scenario', 'actionName': 'apply_scenario'},
                                },
                              ],
                              'dataModel': {'price': '400000', 'interestOnly': false, 'term': '30 yr'},
                            },
                          },
                        },
                      ],
                    },
                  },
                ],
              })}\n\n',
            ].join();
            return http.StreamedResponse(
              Stream<List<int>>.value(utf8.encode(sse)),
              200,
              headers: {'content-type': 'text/event-stream'},
            );
          }

          if (round == 2) {
            final sse = [
              'data: ${jsonEncode({
                'candidates': [
                  {
                    'content': {
                      'role': 'model',
                      'parts': [
                        {'text': 'Interactive form ready.'},
                      ],
                    },
                  },
                ],
              })}\n\n',
            ].join();
            return http.StreamedResponse(
              Stream<List<int>>.value(utf8.encode(sse)),
              200,
              headers: {'content-type': 'text/event-stream'},
            );
          }

          // Round 3: triggered when user taps "Apply Scenario" button on the A2UI surface
          final sse = [
            'data: ${jsonEncode({
              'candidates': [
                {
                  'content': {
                    'role': 'model',
                    'parts': [
                      {'text': 'Applied your updated scenario!'},
                    ],
                  },
                },
              ],
            })}\n\n',
          ].join();
          return http.StreamedResponse(
            Stream<List<int>>.value(utf8.encode(sse)),
            200,
            headers: {'content-type': 'text/event-stream'},
          );
        });

        final h = _ProtocolHarness(httpClient: mockHttp);
        await tester.runAsync(() => h.loadAll(apiKey: 'AIza-widget-agui'));

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: h.mlo),
              ChangeNotifierProvider.value(value: h.theme),
              ChangeNotifierProvider.value(value: h.layout),
              ChangeNotifierProvider.value(value: h.units),
              ChangeNotifierProvider.value(value: h.ratios),
              ChangeNotifierProvider.value(value: h.programs),
              ChangeNotifierProvider.value(value: h.templates),
              ChangeNotifierProvider.value(value: h.nlp),
              ChangeNotifierProvider.value(value: h.skills),
              ChangeNotifierProvider.value(value: h.calc),
              ChangeNotifierProvider.value(value: h.agent),
            ],
            child: const MaterialApp(home: AiAgentScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // Ask agent to render the interactive A2UI form.
        await tester.enterText(find.byType(TextField).last, 'Build form');
        await tester.pump();
        await tester.tap(find.byTooltip('Send'));
        await tester.pump();
        await tester.runAsync(() async {
          for (var i = 0; i < 100 && h.agent.isRunning; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
          }
        });
        await tester.pumpAndSettle();

        expect(find.byType(A2UiSurfaceRenderer), findsOneWidget);
        expect(find.text('Scenario Setup'), findsOneWidget);
        expect(find.text('Interactive form ready.'), findsOneWidget);

        // Edit A2UI TextField, toggle Switch, and tap ChoiceChip -> two-way binding + STATE_DELTA.
        await tester.enterText(
          find.widgetWithText(TextField, 'Purchase Price'),
          '525000',
        );
        await tester.pump();

        await tester.tap(find.byType(Switch));
        await tester.pump();

        await tester.tap(find.text('15 yr'));
        await tester.pump();

        final liveModel = h.agent.activeSurfaces['interactive_form']!.dataModel;
        expect(liveModel['price'], '525000');
        expect(liveModel['interestOnly'], isTrue);
        expect(liveModel['term'], '15 yr');
        expect(
          h.agent.eventLog.any((e) => e.type == AgUiEventType.stateDelta),
          isTrue,
        );

        // Tap A2UI action button -> dispatches updated dataModel back to the agent.
        await tester.tap(find.text('Apply Scenario'));
        await tester.pump();
        await tester.runAsync(() async {
          for (var i = 0; i < 100 && h.agent.isRunning; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
          }
        });
        await tester.pumpAndSettle();

        expect(capturedActionMessage, contains('apply_scenario'));
        expect(capturedActionMessage, contains('525000'));
        expect(find.text('Applied your updated scenario!'), findsOneWidget);

        // Open AG-UI Inspector sheet and verify tabs render cleanly.
        await tester.tap(find.byTooltip('AG-UI Inspector'));
        await tester.pumpAndSettle();
        expect(find.byType(AgUiInspectorSheet), findsOneWidget);
        expect(find.text('AG-UI & A2UI Inspector'), findsOneWidget);

        await tester.tap(find.text('Shared State'));
        await tester.pumpAndSettle();
        expect(find.textContaining('themeMode'), findsOneWidget);

        await tester.tap(find.textContaining('A2UI ('));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(AgUiInspectorSheet),
            matching: find.textContaining('interactive_form'),
          ),
          findsOneWidget,
        );

        h.dispose();
      },
    );
  });
}
