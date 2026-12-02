import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/calculator_provider.dart';
import 'package:loan_ranger/src/features/loan_programs/application/providers/loan_programs_provider.dart';
import 'package:loan_ranger/src/features/nlp/domain/models/ai_model_config.dart';
import 'package:loan_ranger/src/features/nlp/domain/services/nlp_calculator_service.dart';
import 'package:loan_ranger/src/features/settings/domain/providers/mlo_profile_provider.dart';

/// Organization categories for reusable MLO Agent Skills.
enum AiSkillCategory {
  clientComms('Client Comms'),
  underwriting('Underwriting'),
  strategy('Strategy'),
  calculator('Calculator Agent'),
  custom('Custom');

  const AiSkillCategory(this.displayName);

  final String displayName;

  static AiSkillCategory fromName(String? name) {
    if (name == null || name.isEmpty) return AiSkillCategory.custom;
    for (final value in AiSkillCategory.values) {
      if (value.name == name) return value;
    }
    return AiSkillCategory.custom;
  }
}

/// Reusable prompt + model configuration forming an MLO Agent Skill.
@immutable
class AiSkill {
  const AiSkill({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.systemPrompt,
    required this.promptTemplate,
    this.canApplyToCalculator = false,
    this.modelIdOverride,
    this.temperatureOverride,
    this.thinkingLevelOverride,
    this.enableGoogleSearchOverride,
    this.isBuiltIn = false,
    this.isPinned = false,
    this.successCount = 0,
    this.lastRunAt,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String description;
  final AiSkillCategory category;
  final String systemPrompt;
  final String promptTemplate;
  final bool canApplyToCalculator;
  final String? modelIdOverride;
  final double? temperatureOverride;
  final AiThinkingLevel? thinkingLevelOverride;
  final bool? enableGoogleSearchOverride;
  final bool isBuiltIn;
  final bool isPinned;
  final int successCount;
  final DateTime? lastRunAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  AiSkill copyWith({
    String? id,
    String? name,
    String? description,
    AiSkillCategory? category,
    String? systemPrompt,
    String? promptTemplate,
    bool? canApplyToCalculator,
    String? modelIdOverride,
    bool clearModelIdOverride = false,
    double? temperatureOverride,
    bool clearTemperatureOverride = false,
    AiThinkingLevel? thinkingLevelOverride,
    bool clearThinkingLevelOverride = false,
    bool? enableGoogleSearchOverride,
    bool clearSearchOverride = false,
    bool? isBuiltIn,
    bool? isPinned,
    int? successCount,
    DateTime? lastRunAt,
    bool clearLastRunAt = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return AiSkill(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      category: category ?? this.category,
      systemPrompt: systemPrompt ?? this.systemPrompt,
      promptTemplate: promptTemplate ?? this.promptTemplate,
      canApplyToCalculator: canApplyToCalculator ?? this.canApplyToCalculator,
      modelIdOverride: clearModelIdOverride
          ? null
          : (modelIdOverride ?? this.modelIdOverride),
      temperatureOverride: clearTemperatureOverride
          ? null
          : (temperatureOverride ?? this.temperatureOverride),
      thinkingLevelOverride: clearThinkingLevelOverride
          ? null
          : (thinkingLevelOverride ?? this.thinkingLevelOverride),
      enableGoogleSearchOverride: clearSearchOverride
          ? null
          : (enableGoogleSearchOverride ?? this.enableGoogleSearchOverride),
      isBuiltIn: isBuiltIn ?? this.isBuiltIn,
      isPinned: isPinned ?? this.isPinned,
      successCount: successCount ?? this.successCount,
      lastRunAt: clearLastRunAt ? null : (lastRunAt ?? this.lastRunAt),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'category': category.name,
    'systemPrompt': systemPrompt,
    'promptTemplate': promptTemplate,
    'canApplyToCalculator': canApplyToCalculator,
    'modelIdOverride': modelIdOverride,
    'temperatureOverride': temperatureOverride,
    'thinkingLevelOverride': thinkingLevelOverride?.name,
    'enableGoogleSearchOverride': enableGoogleSearchOverride,
    'isBuiltIn': isBuiltIn,
    'isPinned': isPinned,
    'successCount': successCount,
    'lastRunAt': lastRunAt?.toIso8601String(),
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory AiSkill.fromJson(Map<String, dynamic> json) {
    final epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    final rawModelOverride = (json['modelIdOverride'] as String?)?.trim();
    final rawThinking = json['thinkingLevelOverride'] as String?;
    final rawTemp = json['temperatureOverride'];
    return AiSkill(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Untitled Skill',
      description: json['description'] as String? ?? '',
      category: AiSkillCategory.fromName(json['category'] as String?),
      systemPrompt: json['systemPrompt'] as String? ?? '',
      promptTemplate: json['promptTemplate'] as String? ?? '',
      canApplyToCalculator: json['canApplyToCalculator'] as bool? ?? false,
      modelIdOverride: (rawModelOverride == null || rawModelOverride.isEmpty)
          ? null
          : rawModelOverride,
      temperatureOverride: rawTemp is num ? rawTemp.toDouble() : null,
      thinkingLevelOverride: rawThinking != null
          ? AiThinkingLevel.fromName(rawThinking)
          : null,
      enableGoogleSearchOverride: json['enableGoogleSearchOverride'] as bool?,
      isBuiltIn: json['isBuiltIn'] as bool? ?? false,
      isPinned: json['isPinned'] as bool? ?? false,
      successCount: (json['successCount'] as num?)?.toInt() ?? 0,
      lastRunAt: json['lastRunAt'] is String
          ? DateTime.tryParse(json['lastRunAt'] as String)
          : null,
      createdAt: json['createdAt'] is String
          ? (DateTime.tryParse(json['createdAt'] as String) ?? epoch)
          : epoch,
      updatedAt: json['updatedAt'] is String
          ? (DateTime.tryParse(json['updatedAt'] as String) ?? epoch)
          : epoch,
    );
  }
}

/// Recorded execution of an Agent Skill or Prompt Lab run.
@immutable
class AiSkillRunRecord {
  const AiSkillRunRecord({
    required this.id,
    this.skillId,
    required this.skillName,
    required this.modelId,
    required this.promptUsed,
    required this.systemPromptUsed,
    required this.userInput,
    required this.output,
    this.sources = const <AiGroundingSource>[],
    this.usedOnlineAi = false,
    this.worked = false,
    required this.timestamp,
    this.extractedCalculation,
    this.temperatureUsed,
    this.thinkingLevelUsed,
    this.googleSearchUsed,
    this.canApplyToCalculator = false,
  });

  final String id;
  final String? skillId;
  final String skillName;
  final String modelId;
  final String promptUsed;
  final String systemPromptUsed;
  final String userInput;
  final String output;
  final List<AiGroundingSource> sources;
  final bool usedOnlineAi;
  final bool worked;
  final DateTime timestamp;
  final CalculationRequest? extractedCalculation;
  final double? temperatureUsed;
  final AiThinkingLevel? thinkingLevelUsed;
  final bool? googleSearchUsed;
  final bool canApplyToCalculator;

  AiSkillRunRecord copyWith({
    String? id,
    String? skillId,
    bool clearSkillId = false,
    String? skillName,
    String? modelId,
    String? promptUsed,
    String? systemPromptUsed,
    String? userInput,
    String? output,
    List<AiGroundingSource>? sources,
    bool? usedOnlineAi,
    bool? worked,
    DateTime? timestamp,
    CalculationRequest? extractedCalculation,
    bool clearExtractedCalculation = false,
    double? temperatureUsed,
    AiThinkingLevel? thinkingLevelUsed,
    bool? googleSearchUsed,
    bool? canApplyToCalculator,
  }) {
    return AiSkillRunRecord(
      id: id ?? this.id,
      skillId: clearSkillId ? null : (skillId ?? this.skillId),
      skillName: skillName ?? this.skillName,
      modelId: modelId ?? this.modelId,
      promptUsed: promptUsed ?? this.promptUsed,
      systemPromptUsed: systemPromptUsed ?? this.systemPromptUsed,
      userInput: userInput ?? this.userInput,
      output: output ?? this.output,
      sources: sources ?? this.sources,
      usedOnlineAi: usedOnlineAi ?? this.usedOnlineAi,
      worked: worked ?? this.worked,
      timestamp: timestamp ?? this.timestamp,
      extractedCalculation: clearExtractedCalculation
          ? null
          : (extractedCalculation ?? this.extractedCalculation),
      temperatureUsed: temperatureUsed ?? this.temperatureUsed,
      thinkingLevelUsed: thinkingLevelUsed ?? this.thinkingLevelUsed,
      googleSearchUsed: googleSearchUsed ?? this.googleSearchUsed,
      canApplyToCalculator: canApplyToCalculator ?? this.canApplyToCalculator,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'skillId': skillId,
    'skillName': skillName,
    'modelId': modelId,
    'promptUsed': promptUsed,
    'systemPromptUsed': systemPromptUsed,
    'userInput': userInput,
    'output': output,
    'sources': sources.map((s) => s.toJson()).toList(),
    'usedOnlineAi': usedOnlineAi,
    'worked': worked,
    'timestamp': timestamp.toIso8601String(),
    'extractedCalculation': extractedCalculation?.toJson(),
    'temperatureUsed': temperatureUsed,
    'thinkingLevelUsed': thinkingLevelUsed?.name,
    'googleSearchUsed': googleSearchUsed,
    'canApplyToCalculator': canApplyToCalculator,
  };

  factory AiSkillRunRecord.fromJson(Map<String, dynamic> json) {
    final rawSources = json['sources'];
    final parsedSources = <AiGroundingSource>[];
    if (rawSources is List) {
      for (final item in rawSources) {
        if (item is Map<String, dynamic>) {
          parsedSources.add(AiGroundingSource.fromJson(item));
        }
      }
    }
    final rawCalc = json['extractedCalculation'];
    final rawThinking = json['thinkingLevelUsed'] as String?;
    return AiSkillRunRecord(
      id: json['id'] as String? ?? '',
      skillId: json['skillId'] as String?,
      skillName: json['skillName'] as String? ?? 'AI Run',
      modelId: json['modelId'] as String? ?? 'offline-local',
      promptUsed: json['promptUsed'] as String? ?? '',
      systemPromptUsed: json['systemPromptUsed'] as String? ?? '',
      userInput: json['userInput'] as String? ?? '',
      output: json['output'] as String? ?? '',
      sources: parsedSources,
      usedOnlineAi: json['usedOnlineAi'] as bool? ?? false,
      worked: json['worked'] as bool? ?? false,
      timestamp: json['timestamp'] is String
          ? (DateTime.tryParse(json['timestamp'] as String) ??
                DateTime.fromMillisecondsSinceEpoch(0, isUtc: true))
          : DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      extractedCalculation: rawCalc is Map<String, dynamic>
          ? CalculationRequest.fromJson(rawCalc)
          : null,
      temperatureUsed: (json['temperatureUsed'] as num?)?.toDouble(),
      thinkingLevelUsed: rawThinking != null
          ? AiThinkingLevel.fromName(rawThinking)
          : null,
      googleSearchUsed: json['googleSearchUsed'] as bool?,
      canApplyToCalculator: json['canApplyToCalculator'] as bool? ?? false,
    );
  }
}

/// Builds placeholder maps from the live calculator, active loan program, and MLO profile.
class AiSkillContextBuilder {
  const AiSkillContextBuilder._();

  static const List<String> supportedPlaceholders = <String>[
    'loanAmount',
    'price',
    'downPayment',
    'interestRate',
    'termYears',
    'payment',
    'piti',
    'propertyTax',
    'homeInsurance',
    'mortgageInsurance',
    'hoa',
    'annualIncome',
    'monthlyDebt',
    'programName',
    'mloName',
    'mloNmls',
    'mloCompany',
    'userInput',
  ];

  static Map<String, String> build({
    required CalculatorProvider calculator,
    LoanProgramsProvider? programs,
    MloProfileProvider? mloProfile,
    String userInput = '',
  }) {
    final wholeCurrency = NumberFormat.currency(symbol: r'$', decimalDigits: 0);
    final exactCurrency = NumberFormat.currency(symbol: r'$', decimalDigits: 2);

    String fmtWhole(double? value) =>
        value == null ? 'N/A' : wholeCurrency.format(value);
    String fmtExact(double? value) =>
        value == null ? 'N/A' : exactCurrency.format(value);

    final downPct = calculator.downPaymentPercentage;
    final String downFormatted;
    if (calculator.downPayment == null) {
      downFormatted = 'N/A';
    } else if (downPct != null && downPct > 0) {
      downFormatted =
          '${wholeCurrency.format(calculator.downPayment)} (${downPct.toStringAsFixed(1)}%)';
    } else {
      downFormatted = wholeCurrency.format(calculator.downPayment);
    }

    final termText = calculator.termYears == null
        ? 'N/A'
        : '${calculator.termYears!.toStringAsFixed(calculator.termYears! % 1 == 0 ? 0 : 1)} years';

    final pitiText = calculator.pitiPayment > 0
        ? exactCurrency.format(calculator.pitiPayment)
        : fmtExact(calculator.payment);

    return <String, String>{
      'loanAmount': fmtWhole(calculator.loanAmount),
      'price': fmtWhole(calculator.price),
      'downPayment': downFormatted,
      'interestRate': calculator.interestRate == null
          ? 'N/A'
          : '${calculator.interestRate!.toStringAsFixed(3)}%',
      'termYears': termText,
      'payment': fmtExact(calculator.payment),
      'piti': pitiText,
      'propertyTax': fmtWhole(calculator.propertyTax),
      'homeInsurance': fmtWhole(calculator.homeInsurance),
      'mortgageInsurance': fmtWhole(calculator.mortgageInsurance),
      'hoa': fmtWhole(calculator.monthlyExpenses),
      'annualIncome': fmtWhole(calculator.annualIncome),
      'monthlyDebt': fmtWhole(calculator.monthlyDebt),
      'programName': programs?.selectedProgram?.name ?? 'Custom',
      'mloName': (mloProfile?.mloName ?? '').trim().isNotEmpty
          ? mloProfile!.mloName.trim()
          : 'Your Loan Officer',
      'mloNmls': (mloProfile?.mloNmls ?? '').trim().isNotEmpty
          ? 'NMLS #${mloProfile!.mloNmls.trim()}'
          : 'NMLS #N/A',
      'mloCompany': (mloProfile?.mloCompany ?? '').trim().isNotEmpty
          ? mloProfile!.mloCompany.trim()
          : 'Mortgage Lending Team',
      'userInput': userInput.trim(),
    };
  }

  /// Replaces `{{key}}` tokens inside [template] using [values].
  static String renderTemplate(String template, Map<String, String> values) {
    if (template.isEmpty || values.isEmpty) return template;
    return template.replaceAllMapped(RegExp(r'\{\{([a-zA-Z0-9_]+)\}\}'), (
      match,
    ) {
      final key = match.group(1);
      if (key == null) return match.group(0) ?? '';
      return values[key] ?? match.group(0) ?? '';
    });
  }
}

/// Curated, editable built-in MLO Agent Skills shipped out of the box.
class DefaultAiSkills {
  const DefaultAiSkills._();

  static final DateTime _epoch = DateTime.utc(2025, 1, 1);

  static List<AiSkill> all() => <AiSkill>[
    AiSkill(
      id: 'client_quote_pitch',
      name: 'Client Quote Pitch',
      description:
          'Turn the active quote into a clear, compliance-safe SMS & email summary.',
      category: AiSkillCategory.clientComms,
      systemPrompt:
          'You are an experienced mortgage loan officer crafting warm, transparent, compliance-safe borrower messages. Avoid guaranteed approval promises.',
      promptTemplate: '''
Write a concise borrower quote summary (one quick SMS version and one short email version) for this active scenario:
- Program: {{programName}}
- Purchase Price: {{price}} | Down Payment: {{downPayment}}
- Loan Amount: {{loanAmount}} at {{interestRate}} for {{termYears}}
- Monthly P&I: {{payment}} | Estimated Total PITI: {{piti}}
- Additional Borrower Context: {{userInput}}

Sign off as {{mloName}} ({{mloNmls}}, {{mloCompany}}). Include a brief note that estimates exclude final underwriting/APR verification.''',
      isBuiltIn: true,
      isPinned: true,
      createdAt: _epoch,
      updatedAt: _epoch,
    ),
    AiSkill(
      id: 'underwriting_prescreen',
      name: 'Underwriting Pre-Screen',
      description:
          'Audit active LTV, DTI, PITI, and program thresholds for early AUS red flags.',
      category: AiSkillCategory.underwriting,
      systemPrompt:
          'You are a senior Fannie Mae / Freddie Mac / FHA / VA mortgage underwriter coaching an MLO.',
      promptTemplate: '''
Perform a fast pre-screen on this scenario:
- Program: {{programName}}
- Price: {{price}} | Down Payment: {{downPayment}} | Loan Amount: {{loanAmount}}
- Rate / Term: {{interestRate}} / {{termYears}}
- Estimated PITI: {{piti}} (Tax: {{propertyTax}}/yr, Ins: {{homeInsurance}}/yr, MI: {{mortgageInsurance}}/yr, HOA: {{hoa}}/mo)
- Borrower Income: {{annualIncome}}/yr | Monthly Debt: {{monthlyDebt}}
- Extra Underwriting Notes: {{userInput}}

Provide:
1. Front-End & Back-End DTI check and LTV/MI observations.
2. Top 2–3 underwriting risks or overlays to watch for.
3. Concrete compensating factors or restructuring options.''',
      thinkingLevelOverride: AiThinkingLevel.low,
      isBuiltIn: true,
      isPinned: true,
      createdAt: _epoch,
      updatedAt: _epoch,
    ),
    AiSkill(
      id: 'objection_handler',
      name: 'Borrower Objection Handler',
      description:
          'Generate empathetic responses to rate, closing cost, or timing objections.',
      category: AiSkillCategory.clientComms,
      systemPrompt:
          'You are a consultative top-producing mortgage advisor helping a borrower make confident decisions without high-pressure sales tactics.',
      promptTemplate: '''
Help me respond to this borrower concern or objection: "{{userInput}}"

Active quote context:
- Program: {{programName}}, Loan Amount: {{loanAmount}}, Rate: {{interestRate}}, P&I: {{payment}}, PITI: {{piti}}

Give 3 concise response options:
1. Empathetic phone script (2–3 sentences)
2. Short text reply
3. Math-backed talking point using the numbers above.''',
      isBuiltIn: true,
      isPinned: false,
      createdAt: _epoch,
      updatedAt: _epoch,
    ),
    AiSkill(
      id: 'option_comparison_coach',
      name: 'Scenario & Strategy Coach',
      description:
          'Compare buydowns, points, term lengths, or FHA vs Conventional tradeoffs.',
      category: AiSkillCategory.strategy,
      systemPrompt:
          'You are a mortgage strategist who explains payment vs cash-to-close vs long-term wealth tradeoffs clearly for both MLOs and borrowers.',
      promptTemplate: '''
Analyze strategic alternatives for this active quote:
- Program: {{programName}} | Price: {{price}} | Down: {{downPayment}}
- Loan: {{loanAmount}} @ {{interestRate}} for {{termYears}} (P&I {{payment}}, PITI {{piti}})
- Goal / Question: {{userInput}}

Compare the current setup against 2 smart alternatives (for example: seller-paid 2-1 buydown, permanent points reduction, or term/down-payment adjustment) and highlight break-even math.''',
      thinkingLevelOverride: AiThinkingLevel.low,
      isBuiltIn: true,
      isPinned: false,
      createdAt: _epoch,
      updatedAt: _epoch,
    ),
    AiSkill(
      id: 'borrower_doc_checklist',
      name: 'Document Checklist Builder',
      description:
          'Produce a clean tailored conditions & document checklist by program and profile.',
      category: AiSkillCategory.underwriting,
      systemPrompt:
          'You are a detail-oriented mortgage processor creating clear, borrower-friendly document checklists.',
      promptTemplate: '''
Create a clean borrower document checklist tailored to:
- Loan Program: {{programName}}
- Purchase Price: {{price}} | Down Payment: {{downPayment}} | Loan Amount: {{loanAmount}}
- Borrower Profile / Notes: {{userInput}}

Group items into Income, Assets/Down Payment, Credit/Housing History, and Property/Program-Specific items so the borrower can gather everything in one upload.''',
      isBuiltIn: true,
      isPinned: false,
      createdAt: _epoch,
      updatedAt: _epoch,
    ),
    AiSkill(
      id: 'scenario_agent',
      name: 'Scenario to Calculator Agent',
      description:
          'Turn plain-English borrower details into ready-to-apply calculator figures.',
      category: AiSkillCategory.calculator,
      systemPrompt:
          'You are an MLO calculator agent. Briefly summarize the proposed loan scenario, highlight any missing assumptions, and explain the recommended calculator figures.',
      promptTemplate: '''
Review this borrower request and summarize the recommended calculator setup:
- Borrower Scenario: {{userInput}}
- Current Calculator Baseline: Price {{price}}, Loan {{loanAmount}}, Down {{downPayment}}, Rate {{interestRate}}, Term {{termYears}}, Income {{annualIncome}}, Monthly Debt {{monthlyDebt}}, Program {{programName}}.

Confirm the key parameters to load into the calculator (Price, Down Payment, Loan Amount, Rate, Term, Tax/Ins/HOA if mentioned) and note 1 next step for qualification.''',
      canApplyToCalculator: true,
      isBuiltIn: true,
      isPinned: true,
      createdAt: _epoch,
      updatedAt: _epoch,
    ),
  ];

  static AiSkill? findDefaultById(String id) {
    for (final skill in all()) {
      if (skill.id == id) return skill;
    }
    return null;
  }
}
