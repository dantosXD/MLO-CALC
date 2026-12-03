import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

/// Standard AG-UI (Agent-User Interaction) protocol event discriminators.
enum AgUiEventType {
  runStarted('RUN_STARTED'),
  runFinished('RUN_FINISHED'),
  runError('RUN_ERROR'),
  stepStarted('STEP_STARTED'),
  stepFinished('STEP_FINISHED'),
  textMessageStart('TEXT_MESSAGE_START'),
  textMessageContent('TEXT_MESSAGE_CONTENT'),
  textMessageEnd('TEXT_MESSAGE_END'),
  toolCallStart('TOOL_CALL_START'),
  toolCallArgs('TOOL_CALL_ARGS'),
  toolCallEnd('TOOL_CALL_END'),
  toolCallResult('TOOL_CALL_RESULT'),
  stateSnapshot('STATE_SNAPSHOT'),
  stateDelta('STATE_DELTA'),
  custom('CUSTOM');

  const AgUiEventType(this.wireName);

  final String wireName;

  static AgUiEventType? fromWireName(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final normalized = raw.trim().toUpperCase();
    for (final value in AgUiEventType.values) {
      if (value.wireName == normalized) return value;
    }
    return null;
  }
}

/// RFC 6902 JSON Patch operation carried inside an AG-UI `STATE_DELTA` event.
@immutable
class AgUiJsonPatchOp {
  const AgUiJsonPatchOp({required this.op, required this.path, this.value});

  final String op;
  final String path;
  final dynamic value;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'op': op,
    'path': path,
    if (op != 'remove') 'value': value,
  };

  factory AgUiJsonPatchOp.fromJson(Map<String, dynamic> json) {
    return AgUiJsonPatchOp(
      op: (json['op'] as String?)?.trim() ?? 'replace',
      path: (json['path'] as String?)?.trim() ?? '',
      value: json['value'],
    );
  }
}

/// Event emitted over the AG-UI protocol stream.
@immutable
class AgUiEvent {
  const AgUiEvent({
    required this.type,
    required this.timestamp,
    this.threadId,
    this.runId,
    this.stepName,
    this.messageId,
    this.role,
    this.delta,
    this.toolCallId,
    this.toolName,
    this.resultContent,
    this.snapshot,
    this.patchOps = const <AgUiJsonPatchOp>[],
    this.customName,
    this.customValue,
    this.errorMessage,
    this.metadata,
  });

  final AgUiEventType type;
  final DateTime timestamp;
  final String? threadId;
  final String? runId;
  final String? stepName;
  final String? messageId;
  final String? role;
  final String? delta;
  final String? toolCallId;
  final String? toolName;
  final String? resultContent;
  final Map<String, dynamic>? snapshot;
  final List<AgUiJsonPatchOp> patchOps;
  final String? customName;
  final Map<String, dynamic>? customValue;
  final String? errorMessage;
  final Map<String, dynamic>? metadata;

  factory AgUiEvent.runStarted({
    required String threadId,
    required String runId,
    Map<String, dynamic>? metadata,
  }) => AgUiEvent(
    type: AgUiEventType.runStarted,
    timestamp: DateTime.now().toUtc(),
    threadId: threadId,
    runId: runId,
    metadata: metadata,
  );

  factory AgUiEvent.runFinished({
    required String threadId,
    required String runId,
    Map<String, dynamic>? metadata,
  }) => AgUiEvent(
    type: AgUiEventType.runFinished,
    timestamp: DateTime.now().toUtc(),
    threadId: threadId,
    runId: runId,
    metadata: metadata,
  );

  factory AgUiEvent.runError({
    required String message,
    String? threadId,
    String? runId,
    Map<String, dynamic>? metadata,
  }) => AgUiEvent(
    type: AgUiEventType.runError,
    timestamp: DateTime.now().toUtc(),
    threadId: threadId,
    runId: runId,
    errorMessage: message,
    metadata: metadata,
  );

  factory AgUiEvent.stepStarted({
    required String stepName,
    String? threadId,
    String? runId,
  }) => AgUiEvent(
    type: AgUiEventType.stepStarted,
    timestamp: DateTime.now().toUtc(),
    threadId: threadId,
    runId: runId,
    stepName: stepName,
  );

  factory AgUiEvent.stepFinished({
    required String stepName,
    String? threadId,
    String? runId,
  }) => AgUiEvent(
    type: AgUiEventType.stepFinished,
    timestamp: DateTime.now().toUtc(),
    threadId: threadId,
    runId: runId,
    stepName: stepName,
  );

  factory AgUiEvent.textMessageStart({
    required String messageId,
    String role = 'assistant',
  }) => AgUiEvent(
    type: AgUiEventType.textMessageStart,
    timestamp: DateTime.now().toUtc(),
    messageId: messageId,
    role: role,
  );

  factory AgUiEvent.textMessageContent({
    required String messageId,
    required String delta,
  }) => AgUiEvent(
    type: AgUiEventType.textMessageContent,
    timestamp: DateTime.now().toUtc(),
    messageId: messageId,
    delta: delta,
  );

  factory AgUiEvent.textMessageEnd({required String messageId}) => AgUiEvent(
    type: AgUiEventType.textMessageEnd,
    timestamp: DateTime.now().toUtc(),
    messageId: messageId,
  );

  factory AgUiEvent.toolCallStart({
    required String toolCallId,
    required String toolName,
    String? parentMessageId,
  }) => AgUiEvent(
    type: AgUiEventType.toolCallStart,
    timestamp: DateTime.now().toUtc(),
    toolCallId: toolCallId,
    toolName: toolName,
    messageId: parentMessageId,
  );

  factory AgUiEvent.toolCallArgs({
    required String toolCallId,
    required String delta,
  }) => AgUiEvent(
    type: AgUiEventType.toolCallArgs,
    timestamp: DateTime.now().toUtc(),
    toolCallId: toolCallId,
    delta: delta,
  );

  factory AgUiEvent.toolCallEnd({required String toolCallId}) => AgUiEvent(
    type: AgUiEventType.toolCallEnd,
    timestamp: DateTime.now().toUtc(),
    toolCallId: toolCallId,
  );

  factory AgUiEvent.toolCallResult({
    required String toolCallId,
    required String content,
    String? messageId,
  }) => AgUiEvent(
    type: AgUiEventType.toolCallResult,
    timestamp: DateTime.now().toUtc(),
    toolCallId: toolCallId,
    resultContent: content,
    messageId: messageId,
  );

  factory AgUiEvent.stateSnapshot({required Map<String, dynamic> snapshot}) =>
      AgUiEvent(
        type: AgUiEventType.stateSnapshot,
        timestamp: DateTime.now().toUtc(),
        snapshot: snapshot,
      );

  factory AgUiEvent.stateDelta({required List<AgUiJsonPatchOp> delta}) =>
      AgUiEvent(
        type: AgUiEventType.stateDelta,
        timestamp: DateTime.now().toUtc(),
        patchOps: delta,
      );

  factory AgUiEvent.custom({
    required String name,
    required Map<String, dynamic> value,
  }) => AgUiEvent(
    type: AgUiEventType.custom,
    timestamp: DateTime.now().toUtc(),
    customName: name,
    customValue: value,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'type': type.wireName,
    'timestamp': timestamp.millisecondsSinceEpoch,
    if (threadId != null) 'threadId': threadId,
    if (runId != null) 'runId': runId,
    if (stepName != null) 'stepName': stepName,
    if (messageId != null) 'messageId': messageId,
    if (role != null) 'role': role,
    if (delta != null) 'delta': delta,
    if (toolCallId != null) 'toolCallId': toolCallId,
    if (toolName != null) 'toolName': toolName,
    if (resultContent != null) 'content': resultContent,
    if (snapshot != null) 'snapshot': snapshot,
    if (type == AgUiEventType.stateDelta)
      'delta': patchOps.map((op) => op.toJson()).toList(),
    if (customName != null) 'name': customName,
    if (customValue != null) 'value': customValue,
    if (errorMessage != null) 'message': errorMessage,
    if (metadata != null) 'metadata': metadata,
  };

  factory AgUiEvent.fromJson(Map<String, dynamic> json) {
    final type = AgUiEventType.fromWireName(json['type'] as String?);
    if (type == null) {
      throw FormatException('Unsupported AG-UI event type: ${json['type']}');
    }

    final rawTs = json['timestamp'];
    DateTime timestamp;
    if (rawTs is num) {
      timestamp = DateTime.fromMillisecondsSinceEpoch(
        rawTs.toInt(),
        isUtc: true,
      );
    } else if (rawTs is String) {
      timestamp = DateTime.tryParse(rawTs)?.toUtc() ?? DateTime.now().toUtc();
    } else {
      timestamp = DateTime.now().toUtc();
    }

    final rawDelta = json['delta'];
    String? textDelta;
    var patchOps = const <AgUiJsonPatchOp>[];
    if (type == AgUiEventType.stateDelta) {
      if (rawDelta is List) {
        patchOps = rawDelta
            .whereType<Map>()
            .map((e) => AgUiJsonPatchOp.fromJson(Map<String, dynamic>.from(e)))
            .toList(growable: false);
      } else if (rawDelta is Map) {
        patchOps = <AgUiJsonPatchOp>[
          AgUiJsonPatchOp.fromJson(Map<String, dynamic>.from(rawDelta)),
        ];
      }
    } else if (rawDelta is String) {
      textDelta = rawDelta;
    }

    final rawSnapshot = json['snapshot'];
    final rawCustomVal = json['value'];
    final rawMeta = json['metadata'];

    return AgUiEvent(
      type: type,
      timestamp: timestamp,
      threadId:
          (json['threadId'] as String?) ??
          (rawMeta is Map ? rawMeta['threadId'] as String? : null),
      runId: json['runId'] as String?,
      stepName: json['stepName'] as String?,
      messageId:
          (json['messageId'] as String?) ??
          (json['parentMessageId'] as String?),
      role: json['role'] as String?,
      delta: textDelta,
      toolCallId: json['toolCallId'] as String?,
      toolName: json['toolName'] as String?,
      resultContent: json['content'] as String?,
      snapshot: rawSnapshot is Map
          ? Map<String, dynamic>.from(rawSnapshot)
          : null,
      patchOps: patchOps,
      customName: json['name'] as String?,
      customValue: rawCustomVal is Map
          ? Map<String, dynamic>.from(rawCustomVal)
          : null,
      errorMessage: json['message'] as String?,
      metadata: rawMeta is Map ? Map<String, dynamic>.from(rawMeta) : null,
    );
  }

  /// Formats this event as a standard Server-Sent Events (SSE) frame.
  String toSseFrame() => 'data: ${jsonEncode(toJson())}\n\n';
}

/// Parses an HTTP `text/event-stream` byte stream into [AgUiEvent] instances.
class AgUiSseParser {
  const AgUiSseParser._();

  static Stream<AgUiEvent> parseByteStream(
    Stream<List<int>> byteStream,
  ) async* {
    final dataBuffer = StringBuffer();
    final lines = byteStream
        .transform(utf8.decoder)
        .transform(const LineSplitter());

    await for (final line in lines) {
      if (line.isEmpty) {
        final payload = dataBuffer.toString().trim();
        dataBuffer.clear();
        if (payload.isEmpty || payload == '[DONE]') continue;
        final decoded = jsonDecode(payload);
        if (decoded is Map) {
          yield AgUiEvent.fromJson(Map<String, dynamic>.from(decoded));
        }
        continue;
      }
      if (line.startsWith(':')) continue;
      if (line.startsWith('data:')) {
        if (dataBuffer.isNotEmpty) dataBuffer.writeln();
        dataBuffer.write(line.substring(5).trimLeft());
      }
    }

    final trailing = dataBuffer.toString().trim();
    if (trailing.isNotEmpty && trailing != '[DONE]') {
      final decoded = jsonDecode(trailing);
      if (decoded is Map) {
        yield AgUiEvent.fromJson(Map<String, dynamic>.from(decoded));
      }
    }
  }
}

/// Applies RFC 6902 JSON Patch operations from AG-UI `STATE_DELTA` events.
class AgUiStatePatcher {
  const AgUiStatePatcher._();

  static Map<String, dynamic> applyPatch(
    Map<String, dynamic> state,
    List<AgUiJsonPatchOp> ops,
  ) {
    final root = jsonDecode(jsonEncode(state)) as Map<String, dynamic>;
    for (final op in ops) {
      final segments = _parsePointer(op.path);
      if (segments.isEmpty) {
        if (op.op == 'replace' || op.op == 'add') {
          if (op.value is Map) {
            root
              ..clear()
              ..addAll(Map<String, dynamic>.from(op.value as Map));
          }
        }
        continue;
      }
      _applySingle(root, segments, op);
    }
    return root;
  }

  static void _applySingle(
    Map<String, dynamic> root,
    List<String> segments,
    AgUiJsonPatchOp op,
  ) {
    dynamic current = root;
    for (var i = 0; i < segments.length - 1; i++) {
      final seg = segments[i];
      if (current is Map<String, dynamic>) {
        if (current[seg] is! Map && current[seg] is! List) {
          if (op.op == 'remove') return;
          current[seg] = <String, dynamic>{};
        }
        current = current[seg];
      } else if (current is List) {
        final idx = int.tryParse(seg);
        if (idx == null || idx < 0 || idx >= current.length) return;
        current = current[idx];
      } else {
        return;
      }
    }

    final leaf = segments.last;
    if (current is Map<String, dynamic>) {
      if (op.op == 'remove') {
        current.remove(leaf);
      } else {
        current[leaf] = _deepCopyValue(op.value);
      }
    } else if (current is List) {
      if (leaf == '-' && op.op == 'add') {
        current.add(_deepCopyValue(op.value));
        return;
      }
      final idx = int.tryParse(leaf);
      if (idx == null) return;
      if (op.op == 'remove' && idx >= 0 && idx < current.length) {
        current.removeAt(idx);
      } else if (op.op == 'add' && idx >= 0 && idx <= current.length) {
        current.insert(idx, _deepCopyValue(op.value));
      } else if (op.op == 'replace' && idx >= 0 && idx < current.length) {
        current[idx] = _deepCopyValue(op.value);
      }
    }
  }

  static dynamic _deepCopyValue(dynamic value) {
    if (value is Map || value is List) {
      return jsonDecode(jsonEncode(value));
    }
    return value;
  }

  static List<String> _parsePointer(String pointer) {
    if (pointer.isEmpty || pointer == '/') return const <String>[];
    final normalized = pointer.startsWith('/') ? pointer.substring(1) : pointer;
    return normalized
        .split('/')
        .map((s) => s.replaceAll('~1', '/').replaceAll('~0', '~'))
        .toList(growable: false);
  }
}
