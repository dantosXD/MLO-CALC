import 'package:flutter/foundation.dart';

/// Controls Gemini thinking / reasoning token budget for supported models.
enum AiThinkingLevel {
  off(0, 'Off'),
  low(1024, 'Low'),
  medium(4096, 'Medium'),
  high(8192, 'High');

  const AiThinkingLevel(this.budget, this.label);

  final int budget;
  final String label;

  static AiThinkingLevel fromName(String? name) {
    if (name == null || name.isEmpty) return AiThinkingLevel.off;
    for (final value in AiThinkingLevel.values) {
      if (value.name.toLowerCase() == name.toLowerCase()) {
        return value;
      }
    }
    return AiThinkingLevel.off;
  }
}

/// Metadata describing an available Gemini model (preset, fetched, or custom).
@immutable
class AiModelOption {
  const AiModelOption({
    required this.id,
    required this.displayName,
    this.summary = '',
    this.supportsThinking = true,
    this.supportsSearchGrounding = true,
    this.isCustom = false,
  });

  final String id;
  final String displayName;
  final String summary;
  final bool supportsThinking;
  final bool supportsSearchGrounding;
  final bool isCustom;

  AiModelOption copyWith({
    String? id,
    String? displayName,
    String? summary,
    bool? supportsThinking,
    bool? supportsSearchGrounding,
    bool? isCustom,
  }) {
    return AiModelOption(
      id: id ?? this.id,
      displayName: displayName ?? this.displayName,
      summary: summary ?? this.summary,
      supportsThinking: supportsThinking ?? this.supportsThinking,
      supportsSearchGrounding:
          supportsSearchGrounding ?? this.supportsSearchGrounding,
      isCustom: isCustom ?? this.isCustom,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AiModelOption &&
            other.id == id &&
            other.displayName == displayName &&
            other.summary == summary &&
            other.supportsThinking == supportsThinking &&
            other.supportsSearchGrounding == supportsSearchGrounding &&
            other.isCustom == isCustom);
  }

  @override
  int get hashCode => Object.hash(
    id,
    displayName,
    summary,
    supportsThinking,
    supportsSearchGrounding,
    isCustom,
  );
}

/// Built-in Gemini model presets and lookup helpers.
class AiModelCatalog {
  const AiModelCatalog._();

  static const String defaultModelId = 'gemini-2.5-flash';

  static const List<AiModelOption> presets = <AiModelOption>[
    AiModelOption(
      id: 'gemini-2.5-flash',
      displayName: 'Gemini 2.5 Flash',
      summary: 'Fast & Balanced for daily MLO quotes and reasoning',
      supportsThinking: true,
      supportsSearchGrounding: true,
    ),
    AiModelOption(
      id: 'gemini-2.5-pro',
      displayName: 'Gemini 2.5 Pro',
      summary: 'Deep reasoning for complex underwriting & scenarios',
      supportsThinking: true,
      supportsSearchGrounding: true,
    ),
    AiModelOption(
      id: 'gemini-2.5-flash-lite',
      displayName: 'Gemini 2.5 Flash-Lite',
      summary: 'Ultra-fast & low cost for quick pitches and extraction',
      supportsThinking: true,
      supportsSearchGrounding: true,
    ),
    AiModelOption(
      id: 'gemini-2.0-flash',
      displayName: 'Gemini 2.0 Flash',
      summary: 'Classic fast model with web grounding',
      supportsThinking: false,
      supportsSearchGrounding: true,
    ),
  ];

  static AiModelOption describe(
    String modelId, [
    List<AiModelOption> catalog = presets,
  ]) {
    final trimmed = modelId.trim();
    for (final option in catalog) {
      if (option.id == trimmed) {
        return option;
      }
    }
    for (final option in presets) {
      if (option.id == trimmed) {
        return option;
      }
    }
    return AiModelOption(
      id: trimmed.isEmpty ? defaultModelId : trimmed,
      displayName: trimmed.isEmpty ? 'Custom Model' : trimmed,
      summary: 'Custom Gemini model ID',
      supportsThinking: trimmed.contains('2.5') || trimmed.contains('thinking'),
      supportsSearchGrounding: true,
      isCustom: true,
    );
  }
}

/// User-configured AI model parameters, features, and per-capability switches.
@immutable
class AiModelConfig {
  const AiModelConfig({
    this.modelId = AiModelCatalog.defaultModelId,
    double temperature = 0.4,
    int maxOutputTokens = 1024,
    this.thinkingLevel = AiThinkingLevel.off,
    this.enableGoogleSearch = false,
    this.enableStructuredJson = true,
    this.globalSystemPrompt = '',
    this.enableVoiceNlp = true,
    this.enableClientPitch = true,
    this.enableDtiAdvice = true,
    this.enablePointsAdvice = true,
    this.enablePayoffMilestones = true,
    this.enableRentVsBuyMemo = true,
    this.enableAgUiStreaming = true,
    this.enableA2UiSurfaces = true,
    this.agUiEndpointUrl = '',
  }) : temperature = temperature < 0.0
           ? 0.0
           : (temperature > 2.0 ? 2.0 : temperature),
       maxOutputTokens = maxOutputTokens < 128
           ? 128
           : (maxOutputTokens > 8192 ? 8192 : maxOutputTokens);

  final String modelId;
  final double temperature;
  final int maxOutputTokens;
  final AiThinkingLevel thinkingLevel;
  final bool enableGoogleSearch;
  final bool enableStructuredJson;
  final String globalSystemPrompt;
  final bool enableVoiceNlp;
  final bool enableClientPitch;
  final bool enableDtiAdvice;
  final bool enablePointsAdvice;
  final bool enablePayoffMilestones;
  final bool enableRentVsBuyMemo;
  final bool enableAgUiStreaming;
  final bool enableA2UiSurfaces;
  final String agUiEndpointUrl;

  AiModelConfig copyWith({
    String? modelId,
    double? temperature,
    int? maxOutputTokens,
    AiThinkingLevel? thinkingLevel,
    bool? enableGoogleSearch,
    bool? enableStructuredJson,
    String? globalSystemPrompt,
    bool? enableVoiceNlp,
    bool? enableClientPitch,
    bool? enableDtiAdvice,
    bool? enablePointsAdvice,
    bool? enablePayoffMilestones,
    bool? enableRentVsBuyMemo,
    bool? enableAgUiStreaming,
    bool? enableA2UiSurfaces,
    String? agUiEndpointUrl,
  }) {
    final nextModel = modelId?.trim();
    return AiModelConfig(
      modelId: (nextModel == null || nextModel.isEmpty)
          ? this.modelId
          : nextModel,
      temperature: temperature ?? this.temperature,
      maxOutputTokens: maxOutputTokens ?? this.maxOutputTokens,
      thinkingLevel: thinkingLevel ?? this.thinkingLevel,
      enableGoogleSearch: enableGoogleSearch ?? this.enableGoogleSearch,
      enableStructuredJson: enableStructuredJson ?? this.enableStructuredJson,
      globalSystemPrompt: globalSystemPrompt ?? this.globalSystemPrompt,
      enableVoiceNlp: enableVoiceNlp ?? this.enableVoiceNlp,
      enableClientPitch: enableClientPitch ?? this.enableClientPitch,
      enableDtiAdvice: enableDtiAdvice ?? this.enableDtiAdvice,
      enablePointsAdvice: enablePointsAdvice ?? this.enablePointsAdvice,
      enablePayoffMilestones:
          enablePayoffMilestones ?? this.enablePayoffMilestones,
      enableRentVsBuyMemo: enableRentVsBuyMemo ?? this.enableRentVsBuyMemo,
      enableAgUiStreaming: enableAgUiStreaming ?? this.enableAgUiStreaming,
      enableA2UiSurfaces: enableA2UiSurfaces ?? this.enableA2UiSurfaces,
      agUiEndpointUrl: agUiEndpointUrl ?? this.agUiEndpointUrl,
    );
  }

  Map<String, dynamic> toJson() => {
    'modelId': modelId,
    'temperature': temperature,
    'maxOutputTokens': maxOutputTokens,
    'thinkingLevel': thinkingLevel.name,
    'enableGoogleSearch': enableGoogleSearch,
    'enableStructuredJson': enableStructuredJson,
    'globalSystemPrompt': globalSystemPrompt,
    'enableVoiceNlp': enableVoiceNlp,
    'enableClientPitch': enableClientPitch,
    'enableDtiAdvice': enableDtiAdvice,
    'enablePointsAdvice': enablePointsAdvice,
    'enablePayoffMilestones': enablePayoffMilestones,
    'enableRentVsBuyMemo': enableRentVsBuyMemo,
    'enableAgUiStreaming': enableAgUiStreaming,
    'enableA2UiSurfaces': enableA2UiSurfaces,
    'agUiEndpointUrl': agUiEndpointUrl,
  };

  factory AiModelConfig.fromJson(Map<String, dynamic> json) {
    final rawModelId = (json['modelId'] as String?)?.trim();
    final rawTemp = json['temperature'];
    final rawMaxTokens = json['maxOutputTokens'];
    return AiModelConfig(
      modelId: (rawModelId == null || rawModelId.isEmpty)
          ? AiModelCatalog.defaultModelId
          : rawModelId,
      temperature: rawTemp is num ? rawTemp.toDouble() : 0.4,
      maxOutputTokens: rawMaxTokens is num ? rawMaxTokens.toInt() : 1024,
      thinkingLevel: AiThinkingLevel.fromName(json['thinkingLevel'] as String?),
      enableGoogleSearch: json['enableGoogleSearch'] as bool? ?? false,
      enableStructuredJson: json['enableStructuredJson'] as bool? ?? true,
      globalSystemPrompt: json['globalSystemPrompt'] as String? ?? '',
      enableVoiceNlp: json['enableVoiceNlp'] as bool? ?? true,
      enableClientPitch: json['enableClientPitch'] as bool? ?? true,
      enableDtiAdvice: json['enableDtiAdvice'] as bool? ?? true,
      enablePointsAdvice: json['enablePointsAdvice'] as bool? ?? true,
      enablePayoffMilestones: json['enablePayoffMilestones'] as bool? ?? true,
      enableRentVsBuyMemo: json['enableRentVsBuyMemo'] as bool? ?? true,
      enableAgUiStreaming: json['enableAgUiStreaming'] as bool? ?? true,
      enableA2UiSurfaces: json['enableA2UiSurfaces'] as bool? ?? true,
      agUiEndpointUrl: (json['agUiEndpointUrl'] as String?)?.trim() ?? '',
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AiModelConfig &&
            other.modelId == modelId &&
            other.temperature == temperature &&
            other.maxOutputTokens == maxOutputTokens &&
            other.thinkingLevel == thinkingLevel &&
            other.enableGoogleSearch == enableGoogleSearch &&
            other.enableStructuredJson == enableStructuredJson &&
            other.globalSystemPrompt == globalSystemPrompt &&
            other.enableVoiceNlp == enableVoiceNlp &&
            other.enableClientPitch == enableClientPitch &&
            other.enableDtiAdvice == enableDtiAdvice &&
            other.enablePointsAdvice == enablePointsAdvice &&
            other.enablePayoffMilestones == enablePayoffMilestones &&
            other.enableRentVsBuyMemo == enableRentVsBuyMemo &&
            other.enableAgUiStreaming == enableAgUiStreaming &&
            other.enableA2UiSurfaces == enableA2UiSurfaces &&
            other.agUiEndpointUrl == agUiEndpointUrl);
  }

  @override
  int get hashCode => Object.hash(
    modelId,
    temperature,
    maxOutputTokens,
    thinkingLevel,
    enableGoogleSearch,
    enableStructuredJson,
    globalSystemPrompt,
    enableVoiceNlp,
    enableClientPitch,
    enableDtiAdvice,
    enablePointsAdvice,
    enablePayoffMilestones,
    enableRentVsBuyMemo,
    enableAgUiStreaming,
    enableA2UiSurfaces,
    agUiEndpointUrl,
  );
}

/// Web citation returned by Google Search grounding.
@immutable
class AiGroundingSource {
  const AiGroundingSource({required this.title, required this.uri});

  final String title;
  final String uri;

  Map<String, dynamic> toJson() => {'title': title, 'uri': uri};

  factory AiGroundingSource.fromJson(Map<String, dynamic> json) {
    return AiGroundingSource(
      title: (json['title'] as String?) ?? '',
      uri: (json['uri'] as String?) ?? '',
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AiGroundingSource &&
            other.title == title &&
            other.uri == uri);
  }

  @override
  int get hashCode => Object.hash(title, uri);
}

/// Structured output returned from Gemini REST generation calls.
@immutable
class AiGenerationResponse {
  const AiGenerationResponse({
    required this.text,
    required this.modelId,
    this.sources = const <AiGroundingSource>[],
    this.usedOnlineAi = true,
    this.promptTokens,
    this.outputTokens,
  });

  final String text;
  final String modelId;
  final List<AiGroundingSource> sources;
  final bool usedOnlineAi;
  final int? promptTokens;
  final int? outputTokens;
}
