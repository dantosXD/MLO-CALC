import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:loan_ranger/src/features/nlp/domain/models/a2ui_models.dart';

/// Sender role for messages in an AI Agent conversation.
enum AiAgentRole {
  user,
  assistant,
  system;

  static AiAgentRole fromName(String? raw) {
    if (raw == null || raw.isEmpty) return AiAgentRole.user;
    for (final value in AiAgentRole.values) {
      if (value.name == raw) return value;
    }
    return AiAgentRole.user;
  }
}

/// An image or PDF file attached to a user message for the AI Agent.
@immutable
class AiAgentAttachment {
  const AiAgentAttachment({
    required this.id,
    required this.name,
    required this.mimeType,
    this.bytes,
    required this.sizeBytes,
  });

  final String id;
  final String name;
  final String mimeType;
  final Uint8List? bytes;
  final int sizeBytes;

  bool get isImage => mimeType.startsWith('image/');
  bool get isPdf => mimeType == 'application/pdf';
  bool get hasBytes => bytes != null && bytes!.isNotEmpty;

  /// Encodes the attachment as a Gemini `inlineData` content part.
  Map<String, dynamic> toGeminiInlineDataPart() {
    final data = bytes;
    if (data == null || data.isEmpty) {
      throw StateError('Attachment "$name" has no byte payload.');
    }
    return <String, dynamic>{
      'inlineData': <String, dynamic>{
        'mimeType': mimeType,
        'data': base64Encode(data),
      },
    };
  }

  /// Persists lightweight metadata only (intentionally omits [bytes]).
  Map<String, dynamic> toMetadataJson() => <String, dynamic>{
    'id': id,
    'name': name,
    'mimeType': mimeType,
    'sizeBytes': sizeBytes,
  };

  factory AiAgentAttachment.fromMetadataJson(Map<String, dynamic> json) {
    return AiAgentAttachment(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'attachment',
      mimeType: json['mimeType'] as String? ?? 'application/octet-stream',
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Records a single tool invocation performed by the AI Agent.
@immutable
class AiAgentActionRecord {
  const AiAgentActionRecord({
    required this.id,
    required this.toolName,
    required this.summary,
    this.arguments = const <String, dynamic>{},
    this.result = const <String, dynamic>{},
    required this.success,
    required this.mutatedAppState,
    this.targetFeatureId,
    required this.timestamp,
  });

  final String id;
  final String toolName;
  final String summary;
  final Map<String, dynamic> arguments;
  final Map<String, dynamic> result;
  final bool success;
  final bool mutatedAppState;
  final String? targetFeatureId;
  final DateTime timestamp;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'toolName': toolName,
    'summary': summary,
    'arguments': arguments,
    'result': result,
    'success': success,
    'mutatedAppState': mutatedAppState,
    'targetFeatureId': targetFeatureId,
    'timestamp': timestamp.toIso8601String(),
  };

  factory AiAgentActionRecord.fromJson(Map<String, dynamic> json) {
    final rawArgs = json['arguments'];
    final rawResult = json['result'];
    return AiAgentActionRecord(
      id: json['id'] as String? ?? '',
      toolName: json['toolName'] as String? ?? '',
      summary: json['summary'] as String? ?? '',
      arguments: rawArgs is Map
          ? Map<String, dynamic>.from(rawArgs)
          : const <String, dynamic>{},
      result: rawResult is Map
          ? Map<String, dynamic>.from(rawResult)
          : const <String, dynamic>{},
      success: json['success'] as bool? ?? false,
      mutatedAppState: json['mutatedAppState'] as bool? ?? false,
      targetFeatureId: json['targetFeatureId'] as String?,
      timestamp: json['timestamp'] is String
          ? (DateTime.tryParse(json['timestamp'] as String) ??
                DateTime.fromMillisecondsSinceEpoch(0, isUtc: true))
          : DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }
}

/// A message in the AI Agent conversation timeline.
@immutable
class AiAgentMessage {
  const AiAgentMessage({
    required this.id,
    required this.role,
    required this.text,
    this.attachments = const <AiAgentAttachment>[],
    this.actions = const <AiAgentActionRecord>[],
    this.surfaces = const <A2UiSurfaceState>[],
    this.modelId,
    required this.timestamp,
    this.isError = false,
    this.hasUndoSnapshot = false,
    this.isUndone = false,
  });

  final String id;
  final AiAgentRole role;
  final String text;
  final List<AiAgentAttachment> attachments;
  final List<AiAgentActionRecord> actions;
  final List<A2UiSurfaceState> surfaces;
  final String? modelId;
  final DateTime timestamp;
  final bool isError;
  final bool hasUndoSnapshot;
  final bool isUndone;

  AiAgentMessage copyWith({
    String? id,
    AiAgentRole? role,
    String? text,
    List<AiAgentAttachment>? attachments,
    List<AiAgentActionRecord>? actions,
    List<A2UiSurfaceState>? surfaces,
    String? modelId,
    DateTime? timestamp,
    bool? isError,
    bool? hasUndoSnapshot,
    bool? isUndone,
  }) {
    return AiAgentMessage(
      id: id ?? this.id,
      role: role ?? this.role,
      text: text ?? this.text,
      attachments: attachments ?? this.attachments,
      actions: actions ?? this.actions,
      surfaces: surfaces ?? this.surfaces,
      modelId: modelId ?? this.modelId,
      timestamp: timestamp ?? this.timestamp,
      isError: isError ?? this.isError,
      hasUndoSnapshot: hasUndoSnapshot ?? this.hasUndoSnapshot,
      isUndone: isUndone ?? this.isUndone,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'role': role.name,
    'text': text,
    'attachments': attachments.map((a) => a.toMetadataJson()).toList(),
    'actions': actions.map((a) => a.toJson()).toList(),
    if (surfaces.isNotEmpty)
      'surfaces': surfaces.map((s) => s.toJson()).toList(),
    'modelId': modelId,
    'timestamp': timestamp.toIso8601String(),
    'isError': isError,
    // Undo snapshots live in memory only, so persisted turns cannot be undone.
    'hasUndoSnapshot': false,
    'isUndone': isUndone,
  };

  factory AiAgentMessage.fromJson(Map<String, dynamic> json) {
    final rawAttachments = json['attachments'];
    final attachments = <AiAgentAttachment>[];
    if (rawAttachments is List) {
      for (final item in rawAttachments) {
        if (item is Map) {
          attachments.add(
            AiAgentAttachment.fromMetadataJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    final rawActions = json['actions'];
    final actions = <AiAgentActionRecord>[];
    if (rawActions is List) {
      for (final item in rawActions) {
        if (item is Map) {
          actions.add(
            AiAgentActionRecord.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    final rawSurfaces = json['surfaces'];
    final surfaces = <A2UiSurfaceState>[];
    if (rawSurfaces is List) {
      for (final item in rawSurfaces) {
        if (item is Map) {
          surfaces.add(
            A2UiSurfaceState.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    return AiAgentMessage(
      id: json['id'] as String? ?? '',
      role: AiAgentRole.fromName(json['role'] as String?),
      text: json['text'] as String? ?? '',
      attachments: attachments,
      actions: actions,
      surfaces: surfaces,
      modelId: json['modelId'] as String?,
      timestamp: json['timestamp'] is String
          ? (DateTime.tryParse(json['timestamp'] as String) ??
                DateTime.fromMillisecondsSinceEpoch(0, isUtc: true))
          : DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      isError: json['isError'] as bool? ?? false,
      hasUndoSnapshot: false,
      isUndone: json['isUndone'] as bool? ?? false,
    );
  }
}

/// A function call requested by Gemini during an agent turn.
@immutable
class AiAgentToolCall {
  const AiAgentToolCall({required this.name, required this.arguments});

  final String name;
  final Map<String, dynamic> arguments;
}

/// Parsed Gemini response for a single tool-calling turn.
@immutable
class AiAgentModelTurn {
  const AiAgentModelTurn({
    required this.text,
    required this.toolCalls,
    required this.rawContent,
    required this.modelId,
    this.promptTokens,
    this.outputTokens,
  });

  final String text;
  final List<AiAgentToolCall> toolCalls;
  final Map<String, dynamic> rawContent;
  final String modelId;
  final int? promptTokens;
  final int? outputTokens;
}
