import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:loan_ranger/src/core/models/calculation_history.dart';
import 'package:loan_ranger/src/core/models/qualifying_ratio.dart';
import 'package:loan_ranger/src/core/navigation/app_router.dart';
import 'package:loan_ranger/src/core/navigation/feature_catalog.dart';
import 'package:loan_ranger/src/core/persistence/preference_store.dart';
import 'package:loan_ranger/src/core/theme/theme_provider.dart';
import 'package:loan_ranger/src/core/utils/type_utils.dart';
import 'package:loan_ranger/src/core/utils/unit_conversion.dart';
import 'package:loan_ranger/src/features/arm/domain/models/arm_scenario.dart';
import 'package:loan_ranger/src/features/arm/domain/services/arm_preset_service.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/calculator_provider.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/layout_preference_provider.dart';
import 'package:loan_ranger/src/features/calculator/domain/models/closing_costs.dart';
import 'package:loan_ranger/src/features/calculator/domain/models/escrow_unit.dart';
import 'package:loan_ranger/src/features/loan_programs/application/providers/loan_programs_provider.dart';
import 'package:loan_ranger/src/features/loan_programs/domain/models/loan_program.dart';
import 'package:loan_ranger/src/features/nlp/application/providers/ai_skills_provider.dart';
import 'package:loan_ranger/src/features/nlp/application/providers/nlp_settings_provider.dart';
import 'package:loan_ranger/src/features/nlp/domain/models/a2ui_models.dart';
import 'package:loan_ranger/src/features/nlp/domain/models/ai_agent_models.dart';
import 'package:loan_ranger/src/features/nlp/domain/models/ai_model_config.dart';
import 'package:loan_ranger/src/features/nlp/domain/models/ai_skill.dart';
import 'package:loan_ranger/src/features/options/application/rate_sheet_store.dart';
import 'package:loan_ranger/src/features/options/domain/models/member_profile.dart';
import 'package:loan_ranger/src/features/qualification/application/providers/qualifying_ratios_provider.dart';
import 'package:loan_ranger/src/features/settings/domain/providers/mlo_profile_provider.dart';
import 'package:loan_ranger/src/features/share/application/providers/share_templates_provider.dart';

/// Result returned by executing a single AI Agent tool call.
@immutable
class AiAgentToolExecutionResult {
  const AiAgentToolExecutionResult({
    required this.success,
    required this.summary,
    this.data = const <String, dynamic>{},
    this.error,
    this.mutatedAppState = false,
    this.targetFeatureId,
  });

  final bool success;
  final String summary;
  final Map<String, dynamic> data;
  final String? error;
  final bool mutatedAppState;
  final String? targetFeatureId;

  Map<String, dynamic> toFunctionResponseMap() => <String, dynamic>{
    'ok': success,
    'summary': summary,
    'data': data,
    if (error != null) 'error': error,
  };
}

/// Executes Gemini function-calling tools directly against MLO-Calc providers
/// and persistent stores.
class AiAgentToolExecutor {
  AiAgentToolExecutor({
    required MloProfileProvider mloProfile,
    required ThemeProvider theme,
    required LayoutPreferenceProvider layout,
    required UnitConversionProvider units,
    required QualifyingRatiosProvider ratios,
    required LoanProgramsProvider loanPrograms,
    required ShareTemplatesProvider shareTemplates,
    required NlpSettingsProvider nlpSettings,
    required AiSkillsProvider aiSkills,
    required CalculatorProvider calculator,
    required PreferenceStore preferenceStore,
    required ArmPresetStorage armPresetStorage,
    this.router,
  }) : _mloProfile = mloProfile,
       _theme = theme,
       _layout = layout,
       _units = units,
       _ratios = ratios,
       _loanPrograms = loanPrograms,
       _shareTemplates = shareTemplates,
       _nlpSettings = nlpSettings,
       _aiSkills = aiSkills,
       _calculator = calculator,
       _preferenceStore = preferenceStore,
       _armPresetStorage = armPresetStorage;

  final MloProfileProvider _mloProfile;
  final ThemeProvider _theme;
  final LayoutPreferenceProvider _layout;
  final UnitConversionProvider _units;
  final QualifyingRatiosProvider _ratios;
  final LoanProgramsProvider _loanPrograms;
  final ShareTemplatesProvider _shareTemplates;
  final NlpSettingsProvider _nlpSettings;
  final AiSkillsProvider _aiSkills;
  final CalculatorProvider _calculator;
  final PreferenceStore _preferenceStore;
  final ArmPresetStorage _armPresetStorage;
  final AppRouter? router;

  static const int _maxLogoBytes = 500 * 1024;

  static String friendlyLabelForTool(String toolName) {
    switch (toolName) {
      case 'get_app_state_snapshot':
        return 'Inspecting current app setup...';
      case 'upsert_loan_program':
        return 'Configuring loan program...';
      case 'delete_loan_program':
        return 'Deleting custom loan program...';
      case 'select_loan_program':
        return 'Selecting loan program...';
      case 'reset_loan_programs':
        return 'Resetting loan program defaults...';
      case 'update_rate_sheet':
        return 'Updating Options rate sheet...';
      case 'upsert_share_template':
        return 'Creating share template...';
      case 'delete_share_template':
        return 'Deleting share template...';
      case 'assign_share_template_channel':
        return 'Assigning share template channels...';
      case 'upsert_ai_skill':
        return 'Configuring AI skill...';
      case 'delete_ai_skill':
        return 'Deleting custom AI skill...';
      case 'reset_ai_skill':
        return 'Resetting built-in AI skill...';
      case 'upsert_qualifying_ratio':
        return 'Configuring qualifying DTI ratio...';
      case 'delete_qualifying_ratio':
        return 'Deleting custom qualifying ratio...';
      case 'select_qualifying_ratio':
        return 'Selecting qualifying ratio...';
      case 'update_mlo_profile':
        return 'Updating MLO profile & branding...';
      case 'update_app_preferences':
        return 'Updating theme, layout & units...';
      case 'update_ai_settings':
        return 'Updating AI model settings...';
      case 'configure_calculator':
        return 'Running calculator scenario...';
      case 'update_closing_costs':
        return 'Updating closing costs...';
      case 'manage_calculation_history':
        return 'Managing calculation history...';
      case 'update_arm_preset':
        return 'Updating ARM wizard preset...';
      case 'navigate_to_screen':
        return 'Opening screen...';
      case 'render_a2ui_surface':
        return 'Building interactive UI card...';
      case 'update_a2ui_surface_data':
        return 'Updating interactive UI data...';
      default:
        return 'Running $toolName...';
    }
  }

  /// Gemini OpenAPI function declarations for all MLO-Calc tools.
  static List<Map<String, dynamic>> get toolDeclarations =>
      toolDeclarationsFor(includeA2Ui: true);

  /// Returns Gemini OpenAPI function declarations, optionally including A2UI tools.
  static List<Map<String, dynamic>> toolDeclarationsFor({
    bool includeA2Ui = true,
  }) => <Map<String, dynamic>>[
    ..._coreToolDeclarations,
    if (includeA2Ui) ..._a2uiToolDeclarations,
  ];

  static final List<Map<String, dynamic>>
  _coreToolDeclarations = <Map<String, dynamic>>[
    <String, dynamic>{
      'name': 'get_app_state_snapshot',
      'description':
          'Read current MLO-Calc state across loan programs, rate sheet, share templates, AI skills, qualifying ratios, MLO profile, app preferences, AI settings, calculator values, ARM preset, and history.',
      'parameters': <String, dynamic>{
        'type': 'OBJECT',
        'properties': <String, dynamic>{
          'sections': <String, dynamic>{
            'type': 'ARRAY',
            'description':
                'Optional list of sections to include: calculator, loan_programs, rate_sheet, templates, skills, ratios, profile, settings, arm, history. Omit to fetch all sections.',
            'items': <String, dynamic>{'type': 'STRING'},
          },
        },
      },
    },
    <String, dynamic>{
      'name': 'upsert_loan_program',
      'description':
          'Create a new custom loan program or update an existing built-in/custom loan program (DTI ratios, min down payment %, max loan limit, MI/UFMIP/funding fee, and optional rate sheet interest rate).',
      'parameters': <String, dynamic>{
        'type': 'OBJECT',
        'properties': <String, dynamic>{
          'id': <String, dynamic>{
            'type': 'STRING',
            'description':
                'Existing program ID to update (optional). If omitted and name matches an existing program, that program is updated.',
          },
          'name': <String, dynamic>{
            'type': 'STRING',
            'description': 'Display name of the loan program.',
          },
          'description': <String, dynamic>{
            'type': 'STRING',
            'description': 'Short program guidelines or summary.',
          },
          'type': <String, dynamic>{
            'type': 'STRING',
            'description':
                'Program category: conventional, fha, va, usda, jumbo, nonQm, or custom.',
          },
          'housingRatio': <String, dynamic>{
            'type': 'NUMBER',
            'description': 'Front-end housing DTI percentage (e.g. 28).',
          },
          'debtRatio': <String, dynamic>{
            'type': 'NUMBER',
            'description': 'Back-end total DTI percentage (e.g. 36).',
          },
          'minDownPaymentPercent': <String, dynamic>{
            'type': 'NUMBER',
            'description': 'Minimum down payment percentage (e.g. 3.5).',
          },
          'maxLoanAmount': <String, dynamic>{
            'type': 'NUMBER',
            'description': 'Maximum loan amount in dollars (optional).',
          },
          'clearMaxLoanAmount': <String, dynamic>{
            'type': 'BOOLEAN',
            'description': 'Set true to remove max loan amount limit.',
          },
          'upfrontMiPercent': <String, dynamic>{
            'type': 'NUMBER',
            'description': 'Upfront MI / UFMIP percentage (e.g. 1.75).',
          },
          'annualMiPercent': <String, dynamic>{
            'type': 'NUMBER',
            'description': 'Annual MI / MIP percentage (e.g. 0.55).',
          },
          'fundingFeePercent': <String, dynamic>{
            'type': 'NUMBER',
            'description': 'VA funding fee percentage (e.g. 2.15).',
          },
          'miAutoCalculate': <String, dynamic>{
            'type': 'BOOLEAN',
            'description': 'Whether MI is auto-calculated.',
          },
          'miCancelationLtvThreshold': <String, dynamic>{
            'type': 'NUMBER',
            'description': 'LTV % threshold for MI cancelation (e.g. 80).',
          },
          'clearMiConfig': <String, dynamic>{
            'type': 'BOOLEAN',
            'description': 'Set true to remove MI config.',
          },
          'selectAfterSave': <String, dynamic>{
            'type': 'BOOLEAN',
            'description': 'Select this program after saving.',
          },
          'applyToCalculator': <String, dynamic>{
            'type': 'BOOLEAN',
            'description':
                'Apply this program to the active calculator quote (requires purchase price).',
          },
          'rateSheetRate': <String, dynamic>{
            'type': 'NUMBER',
            'description':
                'Optional interest rate (%) to store on the Options rate sheet for this program.',
          },
        },
      },
    },
    <String, dynamic>{
      'name': 'delete_loan_program',
      'description': 'Delete a custom loan program by ID or name.',
      'parameters': <String, dynamic>{
        'type': 'OBJECT',
        'properties': <String, dynamic>{
          'id': <String, dynamic>{'type': 'STRING'},
          'name': <String, dynamic>{'type': 'STRING'},
        },
      },
    },
    <String, dynamic>{
      'name': 'select_loan_program',
      'description':
          'Select an active loan program by ID or name, optionally applying it to the calculator.',
      'parameters': <String, dynamic>{
        'type': 'OBJECT',
        'properties': <String, dynamic>{
          'id': <String, dynamic>{'type': 'STRING'},
          'name': <String, dynamic>{'type': 'STRING'},
          'applyToCalculator': <String, dynamic>{'type': 'BOOLEAN'},
        },
      },
    },
    <String, dynamic>{
      'name': 'reset_loan_programs',
      'description':
          'Reset one built-in loan program (by ID) or all built-in loan programs back to factory defaults.',
      'parameters': <String, dynamic>{
        'type': 'OBJECT',
        'properties': <String, dynamic>{
          'id': <String, dynamic>{'type': 'STRING'},
          'resetAll': <String, dynamic>{'type': 'BOOLEAN'},
        },
      },
    },
    <String, dynamic>{
      'name': 'update_rate_sheet',
      'description':
          'Update the Options screen interest rate sheet for one or more loan programs.',
      'parameters': <String, dynamic>{
        'type': 'OBJECT',
        'properties': <String, dynamic>{
          'rates': <String, dynamic>{
            'type': 'ARRAY',
            'description': 'List of program rates to set.',
            'items': <String, dynamic>{
              'type': 'OBJECT',
              'properties': <String, dynamic>{
                'programIdOrName': <String, dynamic>{'type': 'STRING'},
                'interestRate': <String, dynamic>{'type': 'NUMBER'},
              },
              'required': <String>['programIdOrName', 'interestRate'],
            },
          },
          'replaceAll': <String, dynamic>{
            'type': 'BOOLEAN',
            'description':
                'If true, clears existing rate sheet entries before saving these rates.',
          },
        },
        'required': <String>['rates'],
      },
    },
    <String, dynamic>{
      'name': 'upsert_share_template',
      'description':
          'Create or update a custom quote sharing template (SMS, Email, Share Sheet, Copy, Screenshot). Valid tokens: {{borrower_name}}, {{scenario_name}}, {{loan_amount}}, {{interest_rate}}, {{term_years}}, {{pi_payment}}, {{piti_payment}}, {{monthly_tax}}, {{monthly_insurance}}, {{monthly_mi}}, {{monthly_hoa}}, {{cash_to_close}}, {{price}}, {{down_payment}}, {{mlo_name}}, {{mlo_nmls}}, {{mlo_company}}, {{mlo_phone}}, {{mlo_email}}, {{apply_line}}, {{disclaimer}}, {{calculator_link}}.',
      'parameters': <String, dynamic>{
        'type': 'OBJECT',
        'properties': <String, dynamic>{
          'id': <String, dynamic>{'type': 'STRING'},
          'name': <String, dynamic>{'type': 'STRING'},
          'subject': <String, dynamic>{'type': 'STRING'},
          'body': <String, dynamic>{'type': 'STRING'},
          'assignToChannels': <String, dynamic>{
            'type': 'ARRAY',
            'description':
                'Channels to assign this template to: sms, email, shareSheet, copy, screenshot.',
            'items': <String, dynamic>{'type': 'STRING'},
          },
        },
        'required': <String>['name', 'body'],
      },
    },
    <String, dynamic>{
      'name': 'delete_share_template',
      'description': 'Delete a custom share template by ID or name.',
      'parameters': <String, dynamic>{
        'type': 'OBJECT',
        'properties': <String, dynamic>{
          'id': <String, dynamic>{'type': 'STRING'},
          'name': <String, dynamic>{'type': 'STRING'},
        },
      },
    },
    <String, dynamic>{
      'name': 'assign_share_template_channel',
      'description':
          'Assign a built-in or custom share template to one or more sharing channels (sms, email, shareSheet, copy, screenshot).',
      'parameters': <String, dynamic>{
        'type': 'OBJECT',
        'properties': <String, dynamic>{
          'templateIdOrName': <String, dynamic>{'type': 'STRING'},
          'channels': <String, dynamic>{
            'type': 'ARRAY',
            'items': <String, dynamic>{'type': 'STRING'},
          },
        },
        'required': <String>['templateIdOrName', 'channels'],
      },
    },
    <String, dynamic>{
      'name': 'upsert_ai_skill',
      'description':
          'Create a new reusable AI Skill or update an existing built-in/custom AI Skill. Valid placeholders in promptTemplate/systemPrompt: {{loanAmount}}, {{price}}, {{downPayment}}, {{interestRate}}, {{termYears}}, {{payment}}, {{piti}}, {{propertyTax}}, {{homeInsurance}}, {{mortgageInsurance}}, {{hoa}}, {{annualIncome}}, {{monthlyDebt}}, {{programName}}, {{mloName}}, {{mloNmls}}, {{mloCompany}}, {{userInput}}.',
      'parameters': <String, dynamic>{
        'type': 'OBJECT',
        'properties': <String, dynamic>{
          'id': <String, dynamic>{'type': 'STRING'},
          'name': <String, dynamic>{'type': 'STRING'},
          'description': <String, dynamic>{'type': 'STRING'},
          'category': <String, dynamic>{
            'type': 'STRING',
            'description':
                'clientComms, underwriting, strategy, calculator, or custom.',
          },
          'systemPrompt': <String, dynamic>{'type': 'STRING'},
          'promptTemplate': <String, dynamic>{'type': 'STRING'},
          'canApplyToCalculator': <String, dynamic>{'type': 'BOOLEAN'},
          'modelIdOverride': <String, dynamic>{'type': 'STRING'},
          'temperatureOverride': <String, dynamic>{'type': 'NUMBER'},
          'thinkingLevelOverride': <String, dynamic>{
            'type': 'STRING',
            'description': 'off, low, medium, or high.',
          },
          'enableGoogleSearchOverride': <String, dynamic>{'type': 'BOOLEAN'},
          'isPinned': <String, dynamic>{'type': 'BOOLEAN'},
        },
      },
    },
    <String, dynamic>{
      'name': 'delete_ai_skill',
      'description': 'Delete a custom AI skill by ID or name.',
      'parameters': <String, dynamic>{
        'type': 'OBJECT',
        'properties': <String, dynamic>{
          'id': <String, dynamic>{'type': 'STRING'},
          'name': <String, dynamic>{'type': 'STRING'},
        },
      },
    },
    <String, dynamic>{
      'name': 'reset_ai_skill',
      'description': 'Reset a modified built-in AI skill to default.',
      'parameters': <String, dynamic>{
        'type': 'OBJECT',
        'properties': <String, dynamic>{
          'id': <String, dynamic>{'type': 'STRING'},
        },
        'required': <String>['id'],
      },
    },
    <String, dynamic>{
      'name': 'upsert_qualifying_ratio',
      'description':
          'Create or update a custom DTI qualifying ratio preset (front-end housing % / back-end total debt %).',
      'parameters': <String, dynamic>{
        'type': 'OBJECT',
        'properties': <String, dynamic>{
          'id': <String, dynamic>{'type': 'STRING'},
          'name': <String, dynamic>{'type': 'STRING'},
          'description': <String, dynamic>{'type': 'STRING'},
          'housingRatio': <String, dynamic>{'type': 'NUMBER'},
          'debtRatio': <String, dynamic>{'type': 'NUMBER'},
          'selectAfterSave': <String, dynamic>{'type': 'BOOLEAN'},
        },
        'required': <String>['name', 'housingRatio', 'debtRatio'],
      },
    },
    <String, dynamic>{
      'name': 'delete_qualifying_ratio',
      'description': 'Delete a custom qualifying ratio by ID or name.',
      'parameters': <String, dynamic>{
        'type': 'OBJECT',
        'properties': <String, dynamic>{
          'id': <String, dynamic>{'type': 'STRING'},
          'name': <String, dynamic>{'type': 'STRING'},
        },
      },
    },
    <String, dynamic>{
      'name': 'select_qualifying_ratio',
      'description':
          'Select an active qualifying ratio preset by ID or name and sync it to the calculator.',
      'parameters': <String, dynamic>{
        'type': 'OBJECT',
        'properties': <String, dynamic>{
          'id': <String, dynamic>{'type': 'STRING'},
          'name': <String, dynamic>{'type': 'STRING'},
        },
      },
    },
    <String, dynamic>{
      'name': 'update_mlo_profile',
      'description':
          'Update MLO identity (name, NMLS#, company, phone, email), legal disclaimer, branding URLs, accent color hex, logo image from an attached image, and default calculator rates.',
      'parameters': <String, dynamic>{
        'type': 'OBJECT',
        'properties': <String, dynamic>{
          'name': <String, dynamic>{'type': 'STRING'},
          'nmls': <String, dynamic>{'type': 'STRING'},
          'company': <String, dynamic>{'type': 'STRING'},
          'phone': <String, dynamic>{'type': 'STRING'},
          'email': <String, dynamic>{'type': 'STRING'},
          'disclaimerText': <String, dynamic>{'type': 'STRING'},
          'applyUrl': <String, dynamic>{'type': 'STRING'},
          'logoUrl': <String, dynamic>{'type': 'STRING'},
          'accentColorHex': <String, dynamic>{
            'type': 'STRING',
            'description':
                'Hex color such as #1A365D or 0xFF1A365D for app theme accent.',
          },
          'useAttachedImageIndexAsLogo': <String, dynamic>{
            'type': 'INTEGER',
            'description':
                '0-based index of an attached image in the current user message to set as the cached MLO logo (<= 500 KB).',
          },
          'defaultInterestRate': <String, dynamic>{'type': 'NUMBER'},
          'defaultTermYears': <String, dynamic>{'type': 'NUMBER'},
          'defaultDownPaymentPct': <String, dynamic>{'type': 'NUMBER'},
          'defaultPropertyTaxRate': <String, dynamic>{'type': 'NUMBER'},
          'defaultInsuranceRate': <String, dynamic>{'type': 'NUMBER'},
          'clearDefaultInterestRate': <String, dynamic>{'type': 'BOOLEAN'},
          'clearDefaultTermYears': <String, dynamic>{'type': 'BOOLEAN'},
          'clearDefaultDownPaymentPct': <String, dynamic>{'type': 'BOOLEAN'},
          'clearDefaultPropertyTaxRate': <String, dynamic>{'type': 'BOOLEAN'},
          'clearDefaultInsuranceRate': <String, dynamic>{'type': 'BOOLEAN'},
        },
      },
    },
    <String, dynamic>{
      'name': 'update_app_preferences',
      'description':
          'Change app theme mode, calculator layout, input units, and escrow display periods.',
      'parameters': <String, dynamic>{
        'type': 'OBJECT',
        'properties': <String, dynamic>{
          'themeMode': <String, dynamic>{
            'type': 'STRING',
            'description': 'light or dark',
          },
          'calculatorLayout': <String, dynamic>{
            'type': 'STRING',
            'description': 'classic or modern',
          },
          'taxInsuranceUnit': <String, dynamic>{
            'type': 'STRING',
            'description': 'monthly or annual',
          },
          'downPaymentUnit': <String, dynamic>{
            'type': 'STRING',
            'description': 'percentage or dollar',
          },
          'termUnit': <String, dynamic>{
            'type': 'STRING',
            'description': 'years or months',
          },
          'escrowTaxPeriod': <String, dynamic>{
            'type': 'STRING',
            'description': 'monthly or annual',
          },
          'escrowInsurancePeriod': <String, dynamic>{
            'type': 'STRING',
            'description': 'monthly or annual',
          },
          'escrowPmiPeriod': <String, dynamic>{
            'type': 'STRING',
            'description': 'monthly or annual',
          },
          'escrowHoaPeriod': <String, dynamic>{
            'type': 'STRING',
            'description': 'monthly or annual',
          },
        },
      },
    },
    <String, dynamic>{
      'name': 'update_ai_settings',
      'description':
          'Update Gemini AI model configuration, thinking level, temperature, maxOutputTokens, global system prompt, or feature toggles.',
      'parameters': <String, dynamic>{
        'type': 'OBJECT',
        'properties': <String, dynamic>{
          'modelId': <String, dynamic>{'type': 'STRING'},
          'temperature': <String, dynamic>{'type': 'NUMBER'},
          'maxOutputTokens': <String, dynamic>{'type': 'INTEGER'},
          'thinkingLevel': <String, dynamic>{
            'type': 'STRING',
            'description': 'off, low, medium, or high.',
          },
          'enableGoogleSearch': <String, dynamic>{'type': 'BOOLEAN'},
          'enableStructuredJson': <String, dynamic>{'type': 'BOOLEAN'},
          'globalSystemPrompt': <String, dynamic>{'type': 'STRING'},
          'enableVoiceNlp': <String, dynamic>{'type': 'BOOLEAN'},
          'enableClientPitch': <String, dynamic>{'type': 'BOOLEAN'},
          'enableDtiAdvice': <String, dynamic>{'type': 'BOOLEAN'},
          'enablePointsAdvice': <String, dynamic>{'type': 'BOOLEAN'},
          'enablePayoffMilestones': <String, dynamic>{'type': 'BOOLEAN'},
          'enableRentVsBuyMemo': <String, dynamic>{'type': 'BOOLEAN'},
          'enableAgUiStreaming': <String, dynamic>{'type': 'BOOLEAN'},
          'enableA2UiSurfaces': <String, dynamic>{'type': 'BOOLEAN'},
          'agUiEndpointUrl': <String, dynamic>{'type': 'STRING'},
          'resetToDefaults': <String, dynamic>{'type': 'BOOLEAN'},
        },
      },
    },
    <String, dynamic>{
      'name': 'configure_calculator',
      'description':
          'Set calculator fields (price, downPayment, loanAmount, interestRate, termYears, tax, insurance, MI, HOA, income, debt, interest-only) and run a calculation.',
      'parameters': <String, dynamic>{
        'type': 'OBJECT',
        'properties': <String, dynamic>{
          'clearFirst': <String, dynamic>{'type': 'BOOLEAN'},
          'price': <String, dynamic>{'type': 'NUMBER'},
          'downPayment': <String, dynamic>{
            'type': 'NUMBER',
            'description': 'Dollar amount or percentage (< 100 means %).',
          },
          'loanAmount': <String, dynamic>{'type': 'NUMBER'},
          'interestRate': <String, dynamic>{'type': 'NUMBER'},
          'termYears': <String, dynamic>{'type': 'NUMBER'},
          'payment': <String, dynamic>{'type': 'NUMBER'},
          'propertyTax': <String, dynamic>{
            'type': 'NUMBER',
            'description': 'Annual property tax in dollars.',
          },
          'homeInsurance': <String, dynamic>{
            'type': 'NUMBER',
            'description': 'Annual home insurance in dollars.',
          },
          'mortgageInsurance': <String, dynamic>{
            'type': 'NUMBER',
            'description': 'Annual mortgage insurance in dollars.',
          },
          'monthlyExpenses': <String, dynamic>{
            'type': 'NUMBER',
            'description': 'Monthly HOA / condo fees in dollars.',
          },
          'annualIncome': <String, dynamic>{'type': 'NUMBER'},
          'monthlyDebt': <String, dynamic>{'type': 'NUMBER'},
          'isInterestOnly': <String, dynamic>{'type': 'BOOLEAN'},
          'action': <String, dynamic>{
            'type': 'STRING',
            'description':
                'calculate_payment, calculate_loan_amount, calculate_term, calculate_interest_rate, calculate_max_qualifying_loan, calculate_min_income, generate_amortization, calculate_biweekly, or none.',
          },
        },
      },
    },
    <String, dynamic>{
      'name': 'update_closing_costs',
      'description':
          'Auto-estimate or update itemized Loan Estimate closing costs and prepaids on the active calculator.',
      'parameters': <String, dynamic>{
        'type': 'OBJECT',
        'properties': <String, dynamic>{
          'autoEstimate': <String, dynamic>{'type': 'BOOLEAN'},
          'includeOwnerTitle': <String, dynamic>{'type': 'BOOLEAN'},
          'originationFee': <String, dynamic>{'type': 'NUMBER'},
          'discountPoints': <String, dynamic>{'type': 'NUMBER'},
          'processingFee': <String, dynamic>{'type': 'NUMBER'},
          'underwritingFee': <String, dynamic>{'type': 'NUMBER'},
          'appraisalFee': <String, dynamic>{'type': 'NUMBER'},
          'creditReportFee': <String, dynamic>{'type': 'NUMBER'},
          'floodCertificationFee': <String, dynamic>{'type': 'NUMBER'},
          'titleInsuranceLender': <String, dynamic>{'type': 'NUMBER'},
          'titleInsuranceOwner': <String, dynamic>{'type': 'NUMBER'},
          'settlementFee': <String, dynamic>{'type': 'NUMBER'},
          'recordingFees': <String, dynamic>{'type': 'NUMBER'},
          'transferTaxes': <String, dynamic>{'type': 'NUMBER'},
          'prepaidInterest': <String, dynamic>{'type': 'NUMBER'},
          'prepaidHomeInsurance': <String, dynamic>{'type': 'NUMBER'},
          'prepaidPropertyTaxes': <String, dynamic>{'type': 'NUMBER'},
          'initialEscrow': <String, dynamic>{'type': 'NUMBER'},
          'otherFees': <String, dynamic>{'type': 'NUMBER'},
        },
      },
    },
    <String, dynamic>{
      'name': 'manage_calculation_history',
      'description':
          'List, restore, delete, or clear saved calculation history entries.',
      'parameters': <String, dynamic>{
        'type': 'OBJECT',
        'properties': <String, dynamic>{
          'operation': <String, dynamic>{
            'type': 'STRING',
            'description': 'list, restore, delete, or clear.',
          },
          'entryId': <String, dynamic>{'type': 'STRING'},
          'limit': <String, dynamic>{'type': 'INTEGER'},
        },
        'required': <String>['operation'],
      },
    },
    <String, dynamic>{
      'name': 'update_arm_preset',
      'description':
          'Save or update the ARM Wizard adjustable-rate mortgage preset.',
      'parameters': <String, dynamic>{
        'type': 'OBJECT',
        'properties': <String, dynamic>{
          'loanAmount': <String, dynamic>{'type': 'NUMBER'},
          'termYears': <String, dynamic>{'type': 'NUMBER'},
          'initialRate': <String, dynamic>{'type': 'NUMBER'},
          'initialFixedYears': <String, dynamic>{'type': 'NUMBER'},
          'adjustmentFrequencyYears': <String, dynamic>{'type': 'NUMBER'},
          'rateChangePerAdjustment': <String, dynamic>{'type': 'NUMBER'},
          'periodicCap': <String, dynamic>{'type': 'NUMBER'},
          'lifetimeCap': <String, dynamic>{'type': 'NUMBER'},
          'lifetimeFloor': <String, dynamic>{'type': 'NUMBER'},
        },
      },
    },
    <String, dynamic>{
      'name': 'navigate_to_screen',
      'description': 'Navigate to a specific screen or tool inside MLO-Calc.',
      'parameters': <String, dynamic>{
        'type': 'OBJECT',
        'properties': <String, dynamic>{
          'screenId': <String, dynamic>{
            'type': 'STRING',
            'description':
                'calculator, amortization, qualification, analysis, history, loan_programs, rent_vs_buy, buydown, refinance, second_lien, income, options, ai_studio, settings, arm_wizard, or help.',
          },
        },
        'required': <String>['screenId'],
      },
    },
  ];

  static final List<Map<String, dynamic>>
  _a2uiToolDeclarations = <Map<String, dynamic>>[
    <String, dynamic>{
      'name': 'render_a2ui_surface',
      'description':
          'Render an interactive declarative A2UI surface card inside the chat message (loan comparisons, interactive calculators with sliders/inputs, rate-sheet review forms, KPI cards, and action buttons).',
      'parameters': <String, dynamic>{
        'type': 'OBJECT',
        'properties': <String, dynamic>{
          'surfaceId': <String, dynamic>{
            'type': 'STRING',
            'description': 'Unique surface identifier (e.g. "loan_builder_1").',
          },
          'title': <String, dynamic>{
            'type': 'STRING',
            'description': 'Optional card title.',
          },
          'root': <String, dynamic>{
            'type': 'STRING',
            'description':
                'ID of the root component in components (e.g. "root_col").',
          },
          'components': <String, dynamic>{
            'type': 'ARRAY',
            'description':
                'Adjacency list of A2UI component objects ({id, component, properties, children}).',
            'items': <String, dynamic>{
              'type': 'OBJECT',
              'properties': <String, dynamic>{
                'id': <String, dynamic>{'type': 'STRING'},
                'component': <String, dynamic>{
                  'type': 'STRING',
                  'description':
                      'Column, Row, Card, Section, Wrap, Divider, Spacer, Text, Metric, Badge, KeyValue, ProgressBar, Callout, Icon, TextField, Slider, Switch, Checkbox, ChoiceChips, or Button.',
                },
                'properties': <String, dynamic>{
                  'type': 'OBJECT',
                  'description':
                      'Component props (e.g. text, label, value, valuePath, min, max, divisions, options, actionName, actionContext, navigateToScreen, variant, tone, usageHint).',
                },
                'children': <String, dynamic>{
                  'type': 'ARRAY',
                  'items': <String, dynamic>{'type': 'STRING'},
                },
              },
              'required': <String>['id', 'component'],
            },
          },
          'dataModel': <String, dynamic>{
            'type': 'OBJECT',
            'description':
                'Initial JSON data model bound to components via @path / path / valuePath.',
          },
        },
        'required': <String>['surfaceId', 'root', 'components'],
      },
    },
    <String, dynamic>{
      'name': 'update_a2ui_surface_data',
      'description':
          'Update the bound JSON data model of an active A2UI surface.',
      'parameters': <String, dynamic>{
        'type': 'OBJECT',
        'properties': <String, dynamic>{
          'surfaceId': <String, dynamic>{'type': 'STRING'},
          'path': <String, dynamic>{
            'type': 'STRING',
            'description':
                'JSON Pointer path inside the surface data model (e.g. "/scenario" or "/").',
          },
          'updates': <String, dynamic>{
            'type': 'OBJECT',
            'description': 'Key/value fields to write at path.',
          },
        },
        'required': <String>['surfaceId', 'path', 'updates'],
      },
    },
  ];

  Future<AiAgentToolExecutionResult> execute(
    String toolName,
    Map<String, dynamic> rawArgs, {
    List<AiAgentAttachment> currentAttachments = const <AiAgentAttachment>[],
  }) async {
    final args = Map<String, dynamic>.from(rawArgs);
    try {
      switch (toolName) {
        case 'get_app_state_snapshot':
          return await _getAppStateSnapshot(args);
        case 'upsert_loan_program':
          return await _upsertLoanProgram(args);
        case 'delete_loan_program':
          return await _deleteLoanProgram(args);
        case 'select_loan_program':
          return _selectLoanProgram(args);
        case 'reset_loan_programs':
          return await _resetLoanPrograms(args);
        case 'update_rate_sheet':
          return await _updateRateSheet(args);
        case 'upsert_share_template':
          return await _upsertShareTemplate(args);
        case 'delete_share_template':
          return await _deleteShareTemplate(args);
        case 'assign_share_template_channel':
          return await _assignShareTemplateChannel(args);
        case 'upsert_ai_skill':
          return await _upsertAiSkill(args);
        case 'delete_ai_skill':
          return await _deleteAiSkill(args);
        case 'reset_ai_skill':
          return await _resetAiSkill(args);
        case 'upsert_qualifying_ratio':
          return await _upsertQualifyingRatio(args);
        case 'delete_qualifying_ratio':
          return await _deleteQualifyingRatio(args);
        case 'select_qualifying_ratio':
          return await _selectQualifyingRatio(args);
        case 'update_mlo_profile':
          return await _updateMloProfile(args, currentAttachments);
        case 'update_app_preferences':
          return await _updateAppPreferences(args);
        case 'update_ai_settings':
          return await _updateAiSettings(args);
        case 'configure_calculator':
          return await _configureCalculator(args);
        case 'update_closing_costs':
          return _updateClosingCosts(args);
        case 'manage_calculation_history':
          return _manageCalculationHistory(args);
        case 'update_arm_preset':
          return await _updateArmPreset(args);
        case 'navigate_to_screen':
          return await _navigateToScreen(args);
        case 'render_a2ui_surface':
          return _renderA2UiSurface(args);
        case 'update_a2ui_surface_data':
          return _updateA2UiSurfaceData(args);
        default:
          return AiAgentToolExecutionResult(
            success: false,
            summary: 'Unknown tool: $toolName',
            error: 'Tool "$toolName" is not registered.',
          );
      }
    } catch (e) {
      return AiAgentToolExecutionResult(
        success: false,
        summary: 'Failed running $toolName',
        error: e.toString(),
      );
    }
  }

  Future<AiAgentToolExecutionResult> _getAppStateSnapshot(
    Map<String, dynamic> args,
  ) async {
    final requested = _stringList(
      args['sections'],
    ).map((s) => s.toLowerCase()).toSet();
    bool wants(String name) => requested.isEmpty || requested.contains(name);

    await _preferenceStore.load();
    final data = <String, dynamic>{};

    if (wants('calculator')) {
      data['calculator'] = <String, dynamic>{
        'loanAmount': _calculator.loanAmount,
        'price': _calculator.price,
        'downPayment': _calculator.downPayment,
        'interestRate': _calculator.interestRate,
        'termYears': _calculator.termYears,
        'payment': _calculator.payment,
        'pitiPayment': _calculator.pitiPayment,
        'propertyTax': _calculator.propertyTax,
        'homeInsurance': _calculator.homeInsurance,
        'mortgageInsurance': _calculator.mortgageInsurance,
        'monthlyExpenses': _calculator.monthlyExpenses,
        'annualIncome': _calculator.annualIncome,
        'monthlyDebt': _calculator.monthlyDebt,
        'isInterestOnly': _calculator.isInterestOnly,
        'cashToClose': _calculator.cashToClose,
        'closingCosts': _calculator.closingCosts.toJson(),
      };
    }

    if (wants('loan_programs')) {
      data['loanPrograms'] = <String, dynamic>{
        'selectedId': _loanPrograms.selectedProgram?.id,
        'programs': _loanPrograms.allPrograms.map((p) => p.toJson()).toList(),
      };
    }

    if (wants('rate_sheet')) {
      final rateSheet = RateSheetStore(_preferenceStore).load();
      data['rateSheet'] = rateSheet.ratesByProgramId;
    }

    if (wants('templates')) {
      data['shareTemplates'] = <String, dynamic>{
        'selectedByChannel': <String, String>{
          for (final entry in _shareTemplates.selectedTemplateIds.entries)
            entry.key.name: entry.value,
        },
        'templates': _shareTemplates.allTemplates
            .map(
              (t) => <String, dynamic>{...t.toJson(), 'isDefault': t.isDefault},
            )
            .toList(),
      };
    }

    if (wants('skills')) {
      data['aiSkills'] = _aiSkills.allSkills.map((s) => s.toJson()).toList();
    }

    if (wants('ratios')) {
      data['qualifyingRatios'] = <String, dynamic>{
        'selectedId': _ratios.selectedRatio?.id,
        'ratios': _ratios.allRatios.map((r) => r.toJson()).toList(),
      };
    }

    if (wants('profile')) {
      data['profile'] = <String, dynamic>{
        'mloName': _mloProfile.mloName,
        'mloNmls': _mloProfile.mloNmls,
        'mloCompany': _mloProfile.mloCompany,
        'mloPhone': _mloProfile.mloPhone,
        'mloEmail': _mloProfile.mloEmail,
        'disclaimerText': _mloProfile.disclaimerText,
        'applyUrl': _mloProfile.applyUrl,
        'logoUrl': _mloProfile.logoUrl,
        'hasLogoImage': _mloProfile.logoBytesBase64.isNotEmpty,
        'accentColorHex':
            '#${(_mloProfile.accentColorValue & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}',
        'defaultInterestRate': _mloProfile.defaultInterestRate,
        'defaultTermYears': _mloProfile.defaultTermYears,
        'defaultDownPaymentPct': _mloProfile.defaultDownPaymentPct,
        'defaultPropertyTaxRate': _mloProfile.defaultPropertyTaxRate,
        'defaultInsuranceRate': _mloProfile.defaultInsuranceRate,
      };
    }

    if (wants('settings')) {
      final escrow = await EscrowUnitPreferences.load();
      data['settings'] = <String, dynamic>{
        'themeMode': _theme.themeMode == ThemeMode.dark ? 'dark' : 'light',
        'calculatorLayout': _layout.isModern ? 'modern' : 'classic',
        'taxInsuranceUnit': _units.isTaxInsuranceMonthly ? 'monthly' : 'annual',
        'downPaymentUnit': _units.isDownPaymentDollar ? 'dollar' : 'percentage',
        'termUnit': _units.isTermMonths ? 'months' : 'years',
        'escrowUnits': <String, String>{
          'tax': escrow.tax.name,
          'insurance': escrow.insurance.name,
          'pmi': escrow.pmi.name,
          'hoa': escrow.hoa.name,
        },
        'aiModelConfig': _nlpSettings.modelConfig.toJson(),
      };
    }

    if (wants('arm')) {
      final armPreset = await _armPresetStorage.load();
      data['armPreset'] = armPreset?.toJson();
    }

    if (wants('history')) {
      data['history'] = _calculator.history.entries
          .take(10)
          .map((e) => e.toJson())
          .toList();
    }

    return AiAgentToolExecutionResult(
      success: true,
      summary: 'Read app state (${data.keys.join(', ')})',
      data: data,
    );
  }

  Future<AiAgentToolExecutionResult> _upsertLoanProgram(
    Map<String, dynamic> args,
  ) async {
    final id = _trimmedOrNull(args['id']);
    final name = _trimmedOrNull(args['name']);

    LoanProgram? existing;
    if (id != null) {
      existing = _loanPrograms.getById(id);
    }
    if (existing == null && name != null) {
      existing = _findProgramByName(name);
    }

    final clearMi = args['clearMiConfig'] == true;
    final hasMiInput =
        args.containsKey('upfrontMiPercent') ||
        args.containsKey('annualMiPercent') ||
        args.containsKey('fundingFeePercent') ||
        args.containsKey('miAutoCalculate') ||
        args.containsKey('miCancelationLtvThreshold');

    MortgageInsuranceConfig? buildMiConfig(MortgageInsuranceConfig? current) {
      if (clearMi) return null;
      if (!hasMiInput) return current;
      final base = current ?? const MortgageInsuranceConfig();
      return base.copyWith(
        upfrontPercent: args.containsKey('upfrontMiPercent')
            ? TypeUtils.toDouble(args['upfrontMiPercent'])
            : base.upfrontPercent,
        annualPercent: args.containsKey('annualMiPercent')
            ? TypeUtils.toDouble(args['annualMiPercent'])
            : base.annualPercent,
        fundingFeePercent: args.containsKey('fundingFeePercent')
            ? TypeUtils.toDouble(args['fundingFeePercent'])
            : base.fundingFeePercent,
        autoCalculate: args['miAutoCalculate'] as bool? ?? base.autoCalculate,
        cancelationLtvThreshold: args.containsKey('miCancelationLtvThreshold')
            ? TypeUtils.toDouble(args['miCancelationLtvThreshold'])
            : base.cancelationLtvThreshold,
      );
    }

    LoanProgram saved;
    final bool created;

    if (existing != null) {
      created = false;
      final parsedType = _parseProgramType(args['type']);
      final clearMax = args['clearMaxLoanAmount'] == true;
      final maxLoan = args.containsKey('maxLoanAmount')
          ? TypeUtils.toDouble(args['maxLoanAmount'])
          : null;
      final updated = existing.copyWith(
        name: name ?? existing.name,
        description:
            _trimmedOrNull(args['description']) ?? existing.description,
        type: parsedType ?? existing.type,
        housingRatio:
            TypeUtils.toDouble(args['housingRatio']) ?? existing.housingRatio,
        debtRatio: TypeUtils.toDouble(args['debtRatio']) ?? existing.debtRatio,
        minDownPaymentPercent:
            TypeUtils.toDouble(args['minDownPaymentPercent']) ??
            existing.minDownPaymentPercent,
        maxLoanAmount: maxLoan,
        clearMaxLoanAmount: clearMax,
        miConfig: buildMiConfig(existing.miConfig),
        clearMiConfig: clearMi,
      );
      await _loanPrograms.updateProgram(updated);
      saved = _loanPrograms.getById(existing.id) ?? updated;
    } else {
      if (name == null) {
        return const AiAgentToolExecutionResult(
          success: false,
          summary: 'Missing loan program name',
          error: 'Provide "name" when creating a new loan program.',
        );
      }
      created = true;
      saved = await _loanPrograms.addProgram(
        name: name,
        description: _trimmedOrNull(args['description']) ?? '',
        type: _parseProgramType(args['type']) ?? LoanProgramType.custom,
        housingRatio: TypeUtils.toDouble(args['housingRatio']) ?? 28.0,
        debtRatio: TypeUtils.toDouble(args['debtRatio']) ?? 36.0,
        minDownPaymentPercent:
            TypeUtils.toDouble(args['minDownPaymentPercent']) ?? 3.0,
        maxLoanAmount: TypeUtils.toDouble(args['maxLoanAmount']),
        miConfig: buildMiConfig(null),
      );
    }

    final rateSheetRate = TypeUtils.toDouble(args['rateSheetRate']);
    if (rateSheetRate != null && rateSheetRate > 0) {
      await _preferenceStore.load();
      final store = RateSheetStore(_preferenceStore);
      final current = store.load();
      final nextRates = Map<String, double>.from(current.ratesByProgramId)
        ..[saved.id] = rateSheetRate;
      await store.save(RateSheet(nextRates));
    }

    if (args['selectAfterSave'] == true) {
      _loanPrograms.selectProgram(saved);
    }
    if (args['applyToCalculator'] == true) {
      _calculator.applyLoanProgram(saved);
    }

    final verb = created ? 'Created' : 'Updated';
    final rateSuffix = (rateSheetRate != null && rateSheetRate > 0)
        ? ' (${rateSheetRate.toStringAsFixed(3)}% rate)'
        : '';
    return AiAgentToolExecutionResult(
      success: true,
      summary: '$verb loan program "${saved.name}"$rateSuffix',
      data: <String, dynamic>{
        'created': created,
        'program': saved.toJson(),
        if (rateSheetRate != null && rateSheetRate > 0)
          'rateSheetRate': rateSheetRate,
      },
      mutatedAppState: true,
      targetFeatureId: FeatureCatalog.loanProgramsId,
    );
  }

  Future<AiAgentToolExecutionResult> _deleteLoanProgram(
    Map<String, dynamic> args,
  ) async {
    final target = _resolveProgram(
      id: _trimmedOrNull(args['id']),
      name: _trimmedOrNull(args['name']),
    );
    if (target == null) {
      return const AiAgentToolExecutionResult(
        success: false,
        summary: 'Loan program not found',
        error: 'No matching loan program found by ID or name.',
      );
    }
    if (target.isBuiltIn ||
        DefaultLoanPrograms.findDefaultById(target.id) != null) {
      return AiAgentToolExecutionResult(
        success: false,
        summary: 'Cannot delete built-in program "${target.name}"',
        error:
            'Built-in loan programs cannot be deleted; use reset_loan_programs or edit it instead.',
      );
    }
    await _loanPrograms.deleteProgram(target.id);
    return AiAgentToolExecutionResult(
      success: true,
      summary: 'Deleted loan program "${target.name}"',
      data: <String, dynamic>{'deletedId': target.id, 'name': target.name},
      mutatedAppState: true,
      targetFeatureId: FeatureCatalog.loanProgramsId,
    );
  }

  AiAgentToolExecutionResult _selectLoanProgram(Map<String, dynamic> args) {
    final target = _resolveProgram(
      id: _trimmedOrNull(args['id']),
      name: _trimmedOrNull(args['name']),
    );
    if (target == null) {
      return const AiAgentToolExecutionResult(
        success: false,
        summary: 'Loan program not found',
        error: 'No matching loan program found by ID or name.',
      );
    }
    _loanPrograms.selectProgram(target);
    final applied = args['applyToCalculator'] == true;
    if (applied) {
      _calculator.applyLoanProgram(target);
    }
    return AiAgentToolExecutionResult(
      success: true,
      summary: applied
          ? 'Selected & applied "${target.name}"'
          : 'Selected loan program "${target.name}"',
      data: <String, dynamic>{
        'program': target.toJson(),
        'appliedToCalculator': applied,
      },
      mutatedAppState: true,
      targetFeatureId: FeatureCatalog.loanProgramsId,
    );
  }

  Future<AiAgentToolExecutionResult> _resetLoanPrograms(
    Map<String, dynamic> args,
  ) async {
    if (args['resetAll'] == true) {
      await _loanPrograms.resetAllBuiltInPrograms();
      return const AiAgentToolExecutionResult(
        success: true,
        summary: 'Reset all built-in loan programs to defaults',
        mutatedAppState: true,
        targetFeatureId: FeatureCatalog.loanProgramsId,
      );
    }
    final id = _trimmedOrNull(args['id']);
    if (id == null) {
      return const AiAgentToolExecutionResult(
        success: false,
        summary: 'Missing built-in program ID',
        error: 'Specify "id" or set "resetAll": true.',
      );
    }
    final reset = await _loanPrograms.resetBuiltInProgram(id);
    return AiAgentToolExecutionResult(
      success: true,
      summary: 'Reset "${reset.name}" to defaults',
      data: <String, dynamic>{'program': reset.toJson()},
      mutatedAppState: true,
      targetFeatureId: FeatureCatalog.loanProgramsId,
    );
  }

  Future<AiAgentToolExecutionResult> _updateRateSheet(
    Map<String, dynamic> args,
  ) async {
    final rawRates = args['rates'];
    if (rawRates is! List || rawRates.isEmpty) {
      return const AiAgentToolExecutionResult(
        success: false,
        summary: 'No rates provided',
        error: 'Provide at least one {programIdOrName, interestRate} entry.',
      );
    }

    await _preferenceStore.load();
    final store = RateSheetStore(_preferenceStore);
    final nextRates = args['replaceAll'] == true
        ? <String, double>{}
        : Map<String, double>.from(store.load().ratesByProgramId);

    final updatedNames = <String>[];
    final missing = <String>[];

    for (final item in rawRates) {
      if (item is! Map) continue;
      final key = _trimmedOrNull(item['programIdOrName']);
      final rate = TypeUtils.toDouble(item['interestRate']);
      if (key == null || rate == null || !rate.isFinite || rate <= 0) {
        if (key != null) missing.add(key);
        continue;
      }
      final program = _resolveProgram(id: key, name: key);
      if (program == null) {
        missing.add(key);
        continue;
      }
      nextRates[program.id] = rate;
      updatedNames.add('${program.name}: ${rate.toStringAsFixed(3)}%');
    }

    await store.save(RateSheet(nextRates));

    return AiAgentToolExecutionResult(
      success: updatedNames.isNotEmpty,
      summary: updatedNames.isNotEmpty
          ? 'Updated rate sheet (${updatedNames.length} programs)'
          : 'No matching programs found for rate sheet update',
      data: <String, dynamic>{
        'updated': updatedNames,
        'missing': missing,
        'rateSheet': nextRates,
      },
      error: updatedNames.isEmpty
          ? 'Could not match any programs: ${missing.join(', ')}'
          : null,
      mutatedAppState: updatedNames.isNotEmpty,
      targetFeatureId: FeatureCatalog.optionsId,
    );
  }

  Future<AiAgentToolExecutionResult> _upsertShareTemplate(
    Map<String, dynamic> args,
  ) async {
    final existingId = _trimmedOrNull(args['id']);
    final name = _trimmedOrNull(args['name']);
    final body = args['body'] as String?;
    final subject = args['subject'] as String?;

    if (name == null || body == null || body.trim().isEmpty) {
      return const AiAgentToolExecutionResult(
        success: false,
        summary: 'Missing template name or body',
        error: 'Both "name" and "body" are required.',
      );
    }

    String? resolvedExistingId = existingId;
    if (resolvedExistingId == null) {
      for (final t in _shareTemplates.customTemplates) {
        if (t.name.toLowerCase() == name.toLowerCase()) {
          resolvedExistingId = t.id;
          break;
        }
      }
    }

    final saved = await _shareTemplates.upsertCustomTemplate(
      existingId: resolvedExistingId,
      name: name,
      subject: subject,
      body: body,
    );

    final channels = _parseShareChannels(_stringList(args['assignToChannels']));
    for (final channel in channels) {
      await _shareTemplates.setTemplateForChannel(channel, saved);
    }

    final channelNote = channels.isEmpty
        ? ''
        : ' & assigned to ${channels.map((c) => c.name).join(', ')}';
    return AiAgentToolExecutionResult(
      success: true,
      summary: 'Saved share template "${saved.name}"$channelNote',
      data: <String, dynamic>{
        'template': saved.toJson(),
        'assignedChannels': channels.map((c) => c.name).toList(),
      },
      mutatedAppState: true,
      targetFeatureId: FeatureCatalog.calculatorId,
    );
  }

  Future<AiAgentToolExecutionResult> _deleteShareTemplate(
    Map<String, dynamic> args,
  ) async {
    final id = _trimmedOrNull(args['id']);
    final name = _trimmedOrNull(args['name']);
    final match = _shareTemplates.customTemplates.where((t) {
      if (id != null && t.id == id) return true;
      if (name != null && t.name.toLowerCase() == name.toLowerCase()) {
        return true;
      }
      return false;
    }).toList();

    if (match.isEmpty) {
      return const AiAgentToolExecutionResult(
        success: false,
        summary: 'Custom share template not found',
        error: 'Only custom share templates can be deleted.',
      );
    }

    final target = match.first;
    await _shareTemplates.deleteCustomTemplate(target.id);
    return AiAgentToolExecutionResult(
      success: true,
      summary: 'Deleted share template "${target.name}"',
      data: <String, dynamic>{'deletedId': target.id},
      mutatedAppState: true,
    );
  }

  Future<AiAgentToolExecutionResult> _assignShareTemplateChannel(
    Map<String, dynamic> args,
  ) async {
    final query = _trimmedOrNull(args['templateIdOrName']);
    final channels = _parseShareChannels(_stringList(args['channels']));
    if (query == null || channels.isEmpty) {
      return const AiAgentToolExecutionResult(
        success: false,
        summary: 'Missing template or channels',
        error: 'Provide "templateIdOrName" and at least one valid channel.',
      );
    }

    final matches = _shareTemplates.allTemplates.where(
      (t) => t.id == query || t.name.toLowerCase() == query.toLowerCase(),
    );
    if (matches.isEmpty) {
      return AiAgentToolExecutionResult(
        success: false,
        summary: 'Template "$query" not found',
        error: 'No matching share template found.',
      );
    }

    final template = matches.first;
    for (final channel in channels) {
      await _shareTemplates.setTemplateForChannel(channel, template);
    }

    return AiAgentToolExecutionResult(
      success: true,
      summary:
          'Assigned "${template.name}" to ${channels.map((c) => c.name).join(', ')}',
      data: <String, dynamic>{
        'templateId': template.id,
        'channels': channels.map((c) => c.name).toList(),
      },
      mutatedAppState: true,
    );
  }

  Future<AiAgentToolExecutionResult> _upsertAiSkill(
    Map<String, dynamic> args,
  ) async {
    final id = _trimmedOrNull(args['id']);
    final name = _trimmedOrNull(args['name']);

    AiSkill? existing;
    if (id != null) {
      existing = _aiSkills.getById(id);
    }
    if (existing == null && name != null) {
      for (final skill in _aiSkills.allSkills) {
        if (skill.name.toLowerCase() == name.toLowerCase()) {
          existing = skill;
          break;
        }
      }
    }

    final rawCategory = _trimmedOrNull(args['category']);
    final parsedCategory = rawCategory != null
        ? AiSkillCategory.fromName(rawCategory)
        : null;
    final rawThinking = _trimmedOrNull(args['thinkingLevelOverride']);
    final parsedThinking = rawThinking != null
        ? AiThinkingLevel.fromName(rawThinking)
        : null;

    if (existing != null) {
      final updated = existing.copyWith(
        name: name ?? existing.name,
        description:
            _trimmedOrNull(args['description']) ?? existing.description,
        category: parsedCategory ?? existing.category,
        systemPrompt:
            (args['systemPrompt'] as String?) ?? existing.systemPrompt,
        promptTemplate:
            (args['promptTemplate'] as String?) ?? existing.promptTemplate,
        canApplyToCalculator:
            args['canApplyToCalculator'] as bool? ??
            existing.canApplyToCalculator,
        modelIdOverride: _trimmedOrNull(args['modelIdOverride']),
        temperatureOverride: args.containsKey('temperatureOverride')
            ? TypeUtils.toDouble(args['temperatureOverride'])
            : existing.temperatureOverride,
        thinkingLevelOverride: parsedThinking ?? existing.thinkingLevelOverride,
        enableGoogleSearchOverride:
            args['enableGoogleSearchOverride'] as bool? ??
            existing.enableGoogleSearchOverride,
        isPinned: args['isPinned'] as bool? ?? existing.isPinned,
      );
      await _aiSkills.updateSkill(updated);
      return AiAgentToolExecutionResult(
        success: true,
        summary: 'Updated AI skill "${updated.name}"',
        data: <String, dynamic>{'created': false, 'skill': updated.toJson()},
        mutatedAppState: true,
        targetFeatureId: FeatureCatalog.aiStudioId,
      );
    }

    final promptTemplate = (args['promptTemplate'] as String?)?.trim() ?? '';
    if (name == null || promptTemplate.isEmpty) {
      return const AiAgentToolExecutionResult(
        success: false,
        summary: 'Missing skill name or promptTemplate',
        error:
            'Both "name" and "promptTemplate" are required when creating a new AI skill.',
      );
    }

    final created = await _aiSkills.addSkill(
      name: name,
      description: _trimmedOrNull(args['description']) ?? '',
      category: parsedCategory ?? AiSkillCategory.custom,
      systemPrompt: (args['systemPrompt'] as String?) ?? '',
      promptTemplate: promptTemplate,
      canApplyToCalculator: args['canApplyToCalculator'] as bool? ?? false,
      modelIdOverride: _trimmedOrNull(args['modelIdOverride']),
      temperatureOverride: TypeUtils.toDouble(args['temperatureOverride']),
      thinkingLevelOverride: parsedThinking,
      enableGoogleSearchOverride: args['enableGoogleSearchOverride'] as bool?,
      isPinned: args['isPinned'] as bool? ?? false,
    );

    return AiAgentToolExecutionResult(
      success: true,
      summary: 'Created AI skill "${created.name}"',
      data: <String, dynamic>{'created': true, 'skill': created.toJson()},
      mutatedAppState: true,
      targetFeatureId: FeatureCatalog.aiStudioId,
    );
  }

  Future<AiAgentToolExecutionResult> _deleteAiSkill(
    Map<String, dynamic> args,
  ) async {
    final id = _trimmedOrNull(args['id']);
    final name = _trimmedOrNull(args['name']);
    AiSkill? target;
    if (id != null) {
      target = _aiSkills.getById(id);
    }
    if (target == null && name != null) {
      for (final s in _aiSkills.allSkills) {
        if (s.name.toLowerCase() == name.toLowerCase()) {
          target = s;
          break;
        }
      }
    }
    if (target == null) {
      return const AiAgentToolExecutionResult(
        success: false,
        summary: 'AI skill not found',
        error: 'No matching AI skill found by ID or name.',
      );
    }
    if (target.isBuiltIn ||
        DefaultAiSkills.findDefaultById(target.id) != null) {
      return AiAgentToolExecutionResult(
        success: false,
        summary: 'Cannot delete built-in skill "${target.name}"',
        error: 'Built-in skills cannot be deleted; use reset_ai_skill instead.',
      );
    }
    await _aiSkills.deleteSkill(target.id);
    return AiAgentToolExecutionResult(
      success: true,
      summary: 'Deleted AI skill "${target.name}"',
      data: <String, dynamic>{'deletedId': target.id},
      mutatedAppState: true,
      targetFeatureId: FeatureCatalog.aiStudioId,
    );
  }

  Future<AiAgentToolExecutionResult> _resetAiSkill(
    Map<String, dynamic> args,
  ) async {
    final id = _trimmedOrNull(args['id']);
    if (id == null) {
      return const AiAgentToolExecutionResult(
        success: false,
        summary: 'Missing skill ID',
        error: 'Provide the built-in skill ID to reset.',
      );
    }
    await _aiSkills.resetBuiltInSkill(id);
    return AiAgentToolExecutionResult(
      success: true,
      summary: 'Reset built-in AI skill "$id"',
      data: <String, dynamic>{'id': id},
      mutatedAppState: true,
      targetFeatureId: FeatureCatalog.aiStudioId,
    );
  }

  Future<AiAgentToolExecutionResult> _upsertQualifyingRatio(
    Map<String, dynamic> args,
  ) async {
    final id = _trimmedOrNull(args['id']);
    final name = _trimmedOrNull(args['name']);
    final housing = TypeUtils.toDouble(args['housingRatio']);
    final debt = TypeUtils.toDouble(args['debtRatio']);

    if (name == null || housing == null || debt == null) {
      return const AiAgentToolExecutionResult(
        success: false,
        summary: 'Missing qualifying ratio parameters',
        error: 'Provide "name", "housingRatio", and "debtRatio".',
      );
    }

    QualifyingRatio? existingCustom;
    for (final r in _ratios.customRatios) {
      if ((id != null && r.id == id) ||
          r.name.toLowerCase() == name.toLowerCase()) {
        existingCustom = r;
        break;
      }
    }

    QualifyingRatio saved;
    if (existingCustom != null) {
      saved = existingCustom.copyWith(
        name: name,
        description:
            _trimmedOrNull(args['description']) ?? existingCustom.description,
        housingRatio: housing,
        debtRatio: debt,
      );
      await _ratios.updateRatio(saved);
    } else {
      saved = await _ratios.addRatio(
        name: name,
        description: _trimmedOrNull(args['description']),
        housingRatio: housing,
        debtRatio: debt,
      );
    }

    if (args['selectAfterSave'] == true) {
      await _ratios.selectRatio(saved);
      _calculator.setQualRatio1(saved);
    }

    return AiAgentToolExecutionResult(
      success: true,
      summary: 'Saved qualifying ratio ${saved.displayName}',
      data: <String, dynamic>{'ratio': saved.toJson()},
      mutatedAppState: true,
      targetFeatureId: FeatureCatalog.qualificationId,
    );
  }

  Future<AiAgentToolExecutionResult> _deleteQualifyingRatio(
    Map<String, dynamic> args,
  ) async {
    final id = _trimmedOrNull(args['id']);
    final name = _trimmedOrNull(args['name']);
    QualifyingRatio? match;
    for (final r in _ratios.allRatios) {
      if ((id != null && r.id == id) ||
          (name != null && r.name.toLowerCase() == name.toLowerCase())) {
        match = r;
        break;
      }
    }
    if (match == null) {
      return const AiAgentToolExecutionResult(
        success: false,
        summary: 'Qualifying ratio not found',
        error: 'No matching qualifying ratio found.',
      );
    }
    if (match.isBuiltIn) {
      return AiAgentToolExecutionResult(
        success: false,
        summary: 'Cannot delete built-in ratio "${match.name}"',
        error: 'Built-in qualifying ratios cannot be deleted.',
      );
    }
    await _ratios.deleteRatio(match.id);
    return AiAgentToolExecutionResult(
      success: true,
      summary: 'Deleted qualifying ratio "${match.name}"',
      data: <String, dynamic>{'deletedId': match.id},
      mutatedAppState: true,
      targetFeatureId: FeatureCatalog.qualificationId,
    );
  }

  Future<AiAgentToolExecutionResult> _selectQualifyingRatio(
    Map<String, dynamic> args,
  ) async {
    final id = _trimmedOrNull(args['id']);
    final name = _trimmedOrNull(args['name']);
    QualifyingRatio? match;
    for (final r in _ratios.allRatios) {
      if ((id != null && r.id == id) ||
          (name != null && r.name.toLowerCase() == name.toLowerCase())) {
        match = r;
        break;
      }
    }
    if (match == null) {
      return const AiAgentToolExecutionResult(
        success: false,
        summary: 'Qualifying ratio not found',
        error: 'No matching qualifying ratio found by ID or name.',
      );
    }
    await _ratios.selectRatio(match);
    _calculator.setQualRatio1(match);
    return AiAgentToolExecutionResult(
      success: true,
      summary: 'Selected qualifying ratio ${match.displayName}',
      data: <String, dynamic>{'ratio': match.toJson()},
      mutatedAppState: true,
      targetFeatureId: FeatureCatalog.qualificationId,
    );
  }

  Future<AiAgentToolExecutionResult> _updateMloProfile(
    Map<String, dynamic> args,
    List<AiAgentAttachment> currentAttachments,
  ) async {
    final nextName = args.containsKey('name')
        ? (args['name'] as String? ?? '').trim()
        : _mloProfile.mloName;
    final nextNmls = args.containsKey('nmls')
        ? (args['nmls'] as String? ?? '').trim()
        : _mloProfile.mloNmls;
    final nextCompany = args.containsKey('company')
        ? (args['company'] as String? ?? '').trim()
        : _mloProfile.mloCompany;
    final nextPhone = args.containsKey('phone')
        ? (args['phone'] as String? ?? '').trim()
        : _mloProfile.mloPhone;
    final nextEmail = args.containsKey('email')
        ? (args['email'] as String? ?? '').trim()
        : _mloProfile.mloEmail;

    final validationError = _validateNmlsAndEmail(
      nmls: nextNmls,
      email: nextEmail,
    );
    if (validationError != null) {
      return AiAgentToolExecutionResult(
        success: false,
        summary: validationError,
        error: validationError,
      );
    }

    await _mloProfile.saveProfile(
      name: nextName,
      nmls: nextNmls,
      company: nextCompany,
      phone: nextPhone,
      email: nextEmail,
    );

    if (args.containsKey('disclaimerText')) {
      final disclaimer = (args['disclaimerText'] as String? ?? '').trim();
      await _mloProfile.saveDisclaimer(disclaimer);
    }

    if (args.containsKey('applyUrl') || args.containsKey('logoUrl')) {
      await _mloProfile.saveBranding(
        applyUrl: args.containsKey('applyUrl')
            ? (args['applyUrl'] as String? ?? '').trim()
            : _mloProfile.applyUrl,
        logoUrl: args.containsKey('logoUrl')
            ? (args['logoUrl'] as String? ?? '').trim()
            : _mloProfile.logoUrl,
      );
    }

    final accentHex = _trimmedOrNull(args['accentColorHex']);
    if (accentHex != null) {
      final colorVal = _parseColorHex(accentHex);
      if (colorVal == null) {
        return AiAgentToolExecutionResult(
          success: false,
          summary: 'Invalid accentColorHex "$accentHex"',
          error: 'Expected hex color like #1A365D or 0xFF1A365D.',
        );
      }
      await _mloProfile.setAccentColor(colorVal);
    }

    if (args.containsKey('useAttachedImageIndexAsLogo')) {
      final idx = (args['useAttachedImageIndexAsLogo'] as num?)?.toInt();
      final imageAttachments = currentAttachments
          .where((a) => a.isImage && a.hasBytes)
          .toList();
      if (idx == null || idx < 0 || idx >= imageAttachments.length) {
        return AiAgentToolExecutionResult(
          success: false,
          summary: 'Attached logo image index out of range',
          error:
              'Requested image index $idx, but ${imageAttachments.length} image(s) are attached.',
        );
      }
      final img = imageAttachments[idx];
      if (img.bytes!.length > _maxLogoBytes) {
        return AiAgentToolExecutionResult(
          success: false,
          summary: 'Attached logo exceeds 500 KB limit',
          error:
              'Logo image "${img.name}" is ${(img.bytes!.length / 1024).toStringAsFixed(0)} KB (max 500 KB).',
        );
      }
      await _mloProfile.setLogoBytesBase64(base64Encode(img.bytes!));
    }

    double? pickDefault(String key, String clearKey, double? current) {
      if (args[clearKey] == true) return null;
      if (args.containsKey(key)) return TypeUtils.toDouble(args[key]);
      return current;
    }

    final nextRate = pickDefault(
      'defaultInterestRate',
      'clearDefaultInterestRate',
      _mloProfile.defaultInterestRate,
    );
    final nextTerm = pickDefault(
      'defaultTermYears',
      'clearDefaultTermYears',
      _mloProfile.defaultTermYears,
    );
    final nextDown = pickDefault(
      'defaultDownPaymentPct',
      'clearDefaultDownPaymentPct',
      _mloProfile.defaultDownPaymentPct,
    );
    final nextTax = pickDefault(
      'defaultPropertyTaxRate',
      'clearDefaultPropertyTaxRate',
      _mloProfile.defaultPropertyTaxRate,
    );
    final nextIns = pickDefault(
      'defaultInsuranceRate',
      'clearDefaultInsuranceRate',
      _mloProfile.defaultInsuranceRate,
    );

    await _mloProfile.saveCalculatorDefaults(
      interestRate: nextRate,
      termYears: nextTerm,
      downPaymentPct: nextDown,
      propertyTaxRate: nextTax,
      insuranceRate: nextIns,
    );
    _calculator.updateEscrowDefaults(
      propertyTaxRate: nextTax,
      insuranceRate: nextIns,
    );

    return AiAgentToolExecutionResult(
      success: true,
      summary: 'Updated MLO profile & branding',
      data: <String, dynamic>{
        'mloName': _mloProfile.mloName,
        'mloNmls': _mloProfile.mloNmls,
        'mloCompany': _mloProfile.mloCompany,
        'accentColorValue': _mloProfile.accentColorValue,
        'hasLogoImage': _mloProfile.logoBytesBase64.isNotEmpty,
      },
      mutatedAppState: true,
      targetFeatureId: 'settings',
    );
  }

  Future<AiAgentToolExecutionResult> _updateAppPreferences(
    Map<String, dynamic> args,
  ) async {
    final changes = <String>[];

    final theme = _trimmedOrNull(args['themeMode'])?.toLowerCase();
    if (theme == 'dark') {
      _theme.setThemeMode(ThemeMode.dark);
      changes.add('dark theme');
    } else if (theme == 'light') {
      _theme.setThemeMode(ThemeMode.light);
      changes.add('light theme');
    }

    final layoutName = _trimmedOrNull(args['calculatorLayout'])?.toLowerCase();
    if (layoutName == 'modern') {
      await _layout.setLayout(CalculatorLayout.modern);
      changes.add('modern layout');
    } else if (layoutName == 'classic') {
      await _layout.setLayout(CalculatorLayout.classic);
      changes.add('classic layout');
    }

    final taxIns = _trimmedOrNull(args['taxInsuranceUnit'])?.toLowerCase();
    if (taxIns == 'monthly') {
      _units.setTaxInsuranceUnit(TimeUnit.monthly);
      changes.add('monthly tax/ins');
    } else if (taxIns == 'annual') {
      _units.setTaxInsuranceUnit(TimeUnit.annual);
      changes.add('annual tax/ins');
    }

    final dpUnit = _trimmedOrNull(args['downPaymentUnit'])?.toLowerCase();
    if (dpUnit == 'dollar') {
      _units.setDownPaymentUnit(AmountUnit.dollar);
      changes.add('dollar down payment');
    } else if (dpUnit == 'percentage') {
      _units.setDownPaymentUnit(AmountUnit.percentage);
      changes.add('percent down payment');
    }

    final termUnit = _trimmedOrNull(args['termUnit'])?.toLowerCase();
    if (termUnit == 'months') {
      _units.setTermUnit(TermUnit.months);
      changes.add('months term');
    } else if (termUnit == 'years') {
      _units.setTermUnit(TermUnit.years);
      changes.add('years term');
    }

    final escrowFields = <String, EscrowField>{
      'escrowTaxPeriod': EscrowField.tax,
      'escrowInsurancePeriod': EscrowField.insurance,
      'escrowPmiPeriod': EscrowField.pmi,
      'escrowHoaPeriod': EscrowField.hoa,
    };
    var escrowUpdated = false;
    var escrow = await EscrowUnitPreferences.load();
    for (final entry in escrowFields.entries) {
      final period = EscrowPeriod.fromName(
        _trimmedOrNull(args[entry.key])?.toLowerCase(),
      );
      if (period != null) {
        escrow = escrow.withField(entry.value, period);
        escrowUpdated = true;
        changes.add('${entry.value.label} ${period.label.toLowerCase()}');
      }
    }
    if (escrowUpdated) {
      await escrow.save();
    }

    if (changes.isEmpty) {
      return const AiAgentToolExecutionResult(
        success: false,
        summary: 'No valid preferences provided',
        error: 'Specify at least one valid preference field to update.',
      );
    }

    return AiAgentToolExecutionResult(
      success: true,
      summary: 'Updated preferences: ${changes.join(', ')}',
      data: <String, dynamic>{'changes': changes},
      mutatedAppState: true,
      targetFeatureId: 'settings',
    );
  }

  Future<AiAgentToolExecutionResult> _updateAiSettings(
    Map<String, dynamic> args,
  ) async {
    if (args['resetToDefaults'] == true) {
      await _nlpSettings.resetModelConfig();
      return AiAgentToolExecutionResult(
        success: true,
        summary: 'Reset AI model settings to defaults',
        data: _nlpSettings.modelConfig.toJson(),
        mutatedAppState: true,
        targetFeatureId: 'settings',
      );
    }

    final cur = _nlpSettings.modelConfig;
    final rawThinking = _trimmedOrNull(args['thinkingLevel']);
    final nextConfig = cur.copyWith(
      modelId: _trimmedOrNull(args['modelId']) ?? cur.modelId,
      temperature: args.containsKey('temperature')
          ? TypeUtils.toDouble(args['temperature'])
          : cur.temperature,
      maxOutputTokens: args.containsKey('maxOutputTokens')
          ? (args['maxOutputTokens'] as num?)?.toInt()
          : cur.maxOutputTokens,
      thinkingLevel: rawThinking != null
          ? AiThinkingLevel.fromName(rawThinking)
          : cur.thinkingLevel,
      enableGoogleSearch:
          args['enableGoogleSearch'] as bool? ?? cur.enableGoogleSearch,
      enableStructuredJson:
          args['enableStructuredJson'] as bool? ?? cur.enableStructuredJson,
      globalSystemPrompt: args.containsKey('globalSystemPrompt')
          ? (args['globalSystemPrompt'] as String? ?? '').trim()
          : cur.globalSystemPrompt,
      enableVoiceNlp: args['enableVoiceNlp'] as bool? ?? cur.enableVoiceNlp,
      enableClientPitch:
          args['enableClientPitch'] as bool? ?? cur.enableClientPitch,
      enableDtiAdvice: args['enableDtiAdvice'] as bool? ?? cur.enableDtiAdvice,
      enablePointsAdvice:
          args['enablePointsAdvice'] as bool? ?? cur.enablePointsAdvice,
      enablePayoffMilestones:
          args['enablePayoffMilestones'] as bool? ?? cur.enablePayoffMilestones,
      enableRentVsBuyMemo:
          args['enableRentVsBuyMemo'] as bool? ?? cur.enableRentVsBuyMemo,
      enableAgUiStreaming:
          args['enableAgUiStreaming'] as bool? ?? cur.enableAgUiStreaming,
      enableA2UiSurfaces:
          args['enableA2UiSurfaces'] as bool? ?? cur.enableA2UiSurfaces,
      agUiEndpointUrl: args.containsKey('agUiEndpointUrl')
          ? (args['agUiEndpointUrl'] as String? ?? '').trim()
          : cur.agUiEndpointUrl,
    );

    await _nlpSettings.updateModelConfig(nextConfig);
    return AiAgentToolExecutionResult(
      success: true,
      summary: 'Updated AI settings (${nextConfig.modelId})',
      data: nextConfig.toJson(),
      mutatedAppState: true,
      targetFeatureId: 'settings',
    );
  }

  Future<AiAgentToolExecutionResult> _configureCalculator(
    Map<String, dynamic> args,
  ) async {
    if (args['clearFirst'] == true) {
      _calculator.clearAll();
    }

    final desiredIo = args['isInterestOnly'];
    if (desiredIo is bool && desiredIo != _calculator.isInterestOnly) {
      _calculator.toggleInterestOnly();
    }

    final price = TypeUtils.toDouble(args['price']);
    final downPayment = TypeUtils.toDouble(args['downPayment']);
    final loanAmount = TypeUtils.toDouble(args['loanAmount']);
    final interestRate = TypeUtils.toDouble(args['interestRate']);
    final termYears = TypeUtils.toDouble(args['termYears']);
    final payment = TypeUtils.toDouble(args['payment']);
    final propertyTax = TypeUtils.toDouble(args['propertyTax']);
    final homeInsurance = TypeUtils.toDouble(args['homeInsurance']);
    final mortgageInsurance = TypeUtils.toDouble(args['mortgageInsurance']);
    final monthlyExpenses = TypeUtils.toDouble(args['monthlyExpenses']);
    final annualIncome = TypeUtils.toDouble(args['annualIncome']);
    final monthlyDebt = TypeUtils.toDouble(args['monthlyDebt']);
    final action = _trimmedOrNull(args['action']) ?? 'calculate_payment';

    if (price != null) {
      _calculator.setPrice(value: price);
      if (downPayment != null) {
        _calculator.setDownPayment(value: downPayment);
      } else if (loanAmount != null) {
        _calculator.setLoanAmount(value: loanAmount);
      }
    } else {
      if (loanAmount != null) _calculator.setLoanAmount(value: loanAmount);
      if (downPayment != null) _calculator.setDownPayment(value: downPayment);
    }

    if (interestRate != null) _calculator.setInterestRate(value: interestRate);
    if (termYears != null) _calculator.setTermYears(value: termYears);
    if (payment != null && action != 'calculate_payment') {
      _calculator.setPayment(value: payment);
    }
    if (propertyTax != null) _calculator.setPropertyTax(value: propertyTax);
    if (homeInsurance != null) {
      _calculator.setHomeInsurance(value: homeInsurance);
    }
    if (mortgageInsurance != null) {
      _calculator.setMortgageInsurance(value: mortgageInsurance);
    }
    if (monthlyExpenses != null) {
      _calculator.setMonthlyExpenses(value: monthlyExpenses);
    }
    if (annualIncome != null) _calculator.setAnnualIncome(value: annualIncome);
    if (monthlyDebt != null) _calculator.setMonthlyDebt(value: monthlyDebt);

    Map<String, double>? biweeklySummary;
    switch (action) {
      case 'calculate_payment':
        _calculator.calculate();
        break;
      case 'calculate_loan_amount':
        _calculator.calculateLoanAmount();
        break;
      case 'calculate_term':
        _calculator.calculateTerm();
        break;
      case 'calculate_interest_rate':
        _calculator.calculateInterestRate();
        break;
      case 'calculate_max_qualifying_loan':
        _calculator.calculateMaxQualifyingLoan();
        break;
      case 'calculate_min_income':
        _calculator.calculateMinimumIncome();
        break;
      case 'generate_amortization':
        await _calculator.generateAmortizationSchedule();
        break;
      case 'calculate_biweekly':
        biweeklySummary = _calculator.calculateBiWeeklyConversion();
        break;
      case 'none':
        break;
    }

    final inputError = _calculator.inputError;
    return AiAgentToolExecutionResult(
      success: inputError == null,
      summary: inputError != null
          ? 'Calculator error: $inputError'
          : 'Configured calculator ($action)',
      data: <String, dynamic>{
        'loanAmount': _calculator.loanAmount,
        'price': _calculator.price,
        'downPayment': _calculator.downPayment,
        'interestRate': _calculator.interestRate,
        'termYears': _calculator.termYears,
        'payment': _calculator.payment,
        'pitiPayment': _calculator.pitiPayment,
        'cashToClose': _calculator.cashToClose,
        'isInterestOnly': _calculator.isInterestOnly,
        'amortizationEntryCount': _calculator.amortizationData.length,
        if (biweeklySummary != null) 'biweeklySummary': biweeklySummary,
      },
      error: inputError,
      mutatedAppState: true,
      targetFeatureId: FeatureCatalog.calculatorId,
    );
  }

  AiAgentToolExecutionResult _updateClosingCosts(Map<String, dynamic> args) {
    if (args['autoEstimate'] == true) {
      final loan = _calculator.loanAmount;
      final price = _calculator.price;
      if (loan == null || loan <= 0) {
        return const AiAgentToolExecutionResult(
          success: false,
          summary: 'Cannot auto-estimate closing costs without a loan amount',
          error: 'Set loanAmount (or price + down payment) first.',
        );
      }
      final includeOwnerTitle = args['includeOwnerTitle'] as bool? ?? true;
      final estimated = ClosingCosts.estimate(
        loanAmount: loan,
        price: price ?? loan,
        includeOwnerTitle: includeOwnerTitle,
      );
      _calculator.updateClosingCosts(estimated);
      return AiAgentToolExecutionResult(
        success: true,
        summary:
            'Estimated closing costs (\$${estimated.total.toStringAsFixed(0)})',
        data: <String, dynamic>{
          'closingCosts': estimated.toJson(),
          'total': estimated.total,
          'initialEscrow': estimated.initialEscrow,
          'cashToClose': _calculator.cashToClose,
        },
        mutatedAppState: true,
        targetFeatureId: FeatureCatalog.calculatorId,
      );
    }

    final cur = _calculator.closingCosts;
    double pick(String key, double current) => args.containsKey(key)
        ? (TypeUtils.toDouble(args[key]) ?? current)
        : current;

    final updated = cur.copyWith(
      originationFee: pick('originationFee', cur.originationFee),
      discountPoints: pick('discountPoints', cur.discountPoints),
      processingFee: pick('processingFee', cur.processingFee),
      underwritingFee: pick('underwritingFee', cur.underwritingFee),
      appraisalFee: pick('appraisalFee', cur.appraisalFee),
      creditReportFee: pick('creditReportFee', cur.creditReportFee),
      floodCertificationFee: pick(
        'floodCertificationFee',
        cur.floodCertificationFee,
      ),
      titleInsuranceLender: pick(
        'titleInsuranceLender',
        cur.titleInsuranceLender,
      ),
      titleInsuranceOwner: pick('titleInsuranceOwner', cur.titleInsuranceOwner),
      settlementFee: pick('settlementFee', cur.settlementFee),
      recordingFees: pick('recordingFees', cur.recordingFees),
      transferTaxes: pick('transferTaxes', cur.transferTaxes),
      prepaidInterest: pick('prepaidInterest', cur.prepaidInterest),
      prepaidHomeInsurance: pick(
        'prepaidHomeInsurance',
        cur.prepaidHomeInsurance,
      ),
      prepaidPropertyTaxes: pick(
        'prepaidPropertyTaxes',
        cur.prepaidPropertyTaxes,
      ),
      initialEscrow: pick('initialEscrow', cur.initialEscrow),
      otherFees: pick('otherFees', cur.otherFees),
    );
    _calculator.updateClosingCosts(updated);

    return AiAgentToolExecutionResult(
      success: true,
      summary: 'Updated closing costs (\$${updated.total.toStringAsFixed(0)})',
      data: <String, dynamic>{
        'closingCosts': updated.toJson(),
        'total': updated.total,
        'initialEscrow': updated.initialEscrow,
        'cashToClose': _calculator.cashToClose,
      },
      mutatedAppState: true,
      targetFeatureId: FeatureCatalog.calculatorId,
    );
  }

  AiAgentToolExecutionResult _manageCalculationHistory(
    Map<String, dynamic> args,
  ) {
    final op = _trimmedOrNull(args['operation'])?.toLowerCase() ?? 'list';
    final entryId = _trimmedOrNull(args['entryId']);
    final limit = ((args['limit'] as num?)?.toInt() ?? 15).clamp(1, 50);

    switch (op) {
      case 'list':
        final entries = _calculator.history.entries.take(limit).toList();
        return AiAgentToolExecutionResult(
          success: true,
          summary: 'Listed ${entries.length} history entries',
          data: <String, dynamic>{
            'count': _calculator.history.entries.length,
            'entries': entries.map((e) => e.toJson()).toList(),
          },
        );
      case 'restore':
        if (entryId == null) {
          return const AiAgentToolExecutionResult(
            success: false,
            summary: 'Missing entryId',
            error: 'Provide "entryId" to restore a history entry.',
          );
        }
        CalculationEntry? found;
        for (final entry in _calculator.history.entries) {
          if (entry.id == entryId) {
            found = entry;
            break;
          }
        }
        if (found == null) {
          return AiAgentToolExecutionResult(
            success: false,
            summary: 'History entry not found',
            error: 'No history entry with id "$entryId".',
          );
        }
        _calculator.applyHistoryEntry(found);
        return AiAgentToolExecutionResult(
          success: true,
          summary: 'Restored history entry "${found.title}"',
          data: found.toJson(),
          mutatedAppState: true,
          targetFeatureId: FeatureCatalog.calculatorId,
        );
      case 'delete':
        if (entryId == null) {
          return const AiAgentToolExecutionResult(
            success: false,
            summary: 'Missing entryId',
            error: 'Provide "entryId" to delete a history entry.',
          );
        }
        _calculator.removeHistoryEntry(entryId);
        return AiAgentToolExecutionResult(
          success: true,
          summary: 'Deleted history entry',
          data: <String, dynamic>{'deletedId': entryId},
          mutatedAppState: true,
          targetFeatureId: FeatureCatalog.historyId,
        );
      case 'clear':
        _calculator.clearHistory();
        return const AiAgentToolExecutionResult(
          success: true,
          summary: 'Cleared calculation history',
          mutatedAppState: true,
          targetFeatureId: FeatureCatalog.historyId,
        );
      default:
        return AiAgentToolExecutionResult(
          success: false,
          summary: 'Unknown history operation "$op"',
          error: 'Use list, restore, delete, or clear.',
        );
    }
  }

  Future<AiAgentToolExecutionResult> _updateArmPreset(
    Map<String, dynamic> args,
  ) async {
    final existing = await _armPresetStorage.load();
    final base =
        existing ??
        ArmScenario(
          loanAmount: _calculator.loanAmount ?? 400000,
          termYears: _calculator.termYears ?? 30,
          initialRate: _calculator.interestRate ?? 6.0,
          initialFixedYears: 5,
          adjustmentFrequencyYears: 1,
          rateChangePerAdjustment: 0.5,
          periodicCap: 2.0,
          lifetimeCap: 5.0,
          lifetimeFloor: 2.5,
        );

    final updated = base.copyWith(
      loanAmount: TypeUtils.toDouble(args['loanAmount']) ?? base.loanAmount,
      termYears: TypeUtils.toDouble(args['termYears']) ?? base.termYears,
      initialRate: TypeUtils.toDouble(args['initialRate']) ?? base.initialRate,
      initialFixedYears:
          TypeUtils.toDouble(args['initialFixedYears']) ??
          base.initialFixedYears,
      adjustmentFrequencyYears:
          TypeUtils.toDouble(args['adjustmentFrequencyYears']) ??
          base.adjustmentFrequencyYears,
      rateChangePerAdjustment:
          TypeUtils.toDouble(args['rateChangePerAdjustment']) ??
          base.rateChangePerAdjustment,
      periodicCap: TypeUtils.toDouble(args['periodicCap']) ?? base.periodicCap,
      lifetimeCap: TypeUtils.toDouble(args['lifetimeCap']) ?? base.lifetimeCap,
      lifetimeFloor:
          TypeUtils.toDouble(args['lifetimeFloor']) ?? base.lifetimeFloor,
    );

    await _armPresetStorage.save(updated);
    return AiAgentToolExecutionResult(
      success: true,
      summary:
          'Saved ARM preset (${updated.initialFixedYears.toStringAsFixed(0)}/${updated.adjustmentFrequencyYears.toStringAsFixed(0)} @ ${updated.initialRate.toStringAsFixed(2)}%)',
      data: updated.toJson(),
      mutatedAppState: true,
      targetFeatureId: 'arm_wizard',
    );
  }

  Future<AiAgentToolExecutionResult> _navigateToScreen(
    Map<String, dynamic> args,
  ) async {
    final screenId = _trimmedOrNull(args['screenId']);
    if (screenId == null) {
      return const AiAgentToolExecutionResult(
        success: false,
        summary: 'Missing screenId',
        error: 'Provide a screenId to open.',
      );
    }
    final activeRouter = router;
    if (activeRouter == null) {
      return AiAgentToolExecutionResult(
        success: false,
        summary: 'Navigation unavailable',
        error: 'Router is not attached in this context.',
      );
    }

    if (screenId == 'settings') {
      await activeRouter.openSettings();
    } else if (screenId == 'arm_wizard') {
      await activeRouter.openArmWizard();
    } else {
      await activeRouter.openFeatureById(screenId);
    }

    return AiAgentToolExecutionResult(
      success: true,
      summary: 'Navigated to $screenId',
      data: <String, dynamic>{'screenId': screenId},
      targetFeatureId: screenId,
    );
  }

  AiAgentToolExecutionResult _renderA2UiSurface(Map<String, dynamic> args) {
    final surfaceId = _trimmedOrNull(args['surfaceId']);
    final root = _trimmedOrNull(args['root']);
    final title = _trimmedOrNull(args['title']);
    final rawComponents = args['components'];
    final rawDataModel = args['dataModel'];

    if (surfaceId == null ||
        root == null ||
        rawComponents is! List ||
        rawComponents.isEmpty) {
      return const AiAgentToolExecutionResult(
        success: false,
        summary: 'Invalid A2UI surface definition',
        error: 'Provide non-empty "surfaceId", "root", and "components" list.',
      );
    }

    final messages = <Map<String, dynamic>>[
      <String, dynamic>{
        'surfaceUpdate': <String, dynamic>{
          'surfaceId': surfaceId,
          if (title != null) 'title': title,
          'components': rawComponents,
        },
      },
      if (rawDataModel is Map)
        <String, dynamic>{
          'dataModelUpdate': <String, dynamic>{
            'surfaceId': surfaceId,
            'path': '/',
            'value': Map<String, dynamic>.from(rawDataModel),
          },
        },
      <String, dynamic>{
        'beginRendering': <String, dynamic>{
          'surfaceId': surfaceId,
          'root': root,
          if (title != null) 'title': title,
        },
      },
    ];

    var surface = A2UiSurfaceState(surfaceId: surfaceId, title: title);
    for (final msg in messages) {
      surface = surface.applyMessage(msg);
    }
    if (!surface.components.containsKey(root)) {
      return AiAgentToolExecutionResult(
        success: false,
        summary: 'Missing A2UI root component "$root"',
        error: 'Root component "$root" was not found in components.',
      );
    }

    return AiAgentToolExecutionResult(
      success: true,
      summary: title != null
          ? 'Rendered interactive card "$title"'
          : 'Rendered interactive card ($surfaceId)',
      data: <String, dynamic>{
        'surfaceId': surfaceId,
        'componentCount': surface.components.length,
        'a2uiMessages': messages,
        'surface': surface.toJson(),
      },
    );
  }

  AiAgentToolExecutionResult _updateA2UiSurfaceData(Map<String, dynamic> args) {
    final surfaceId = _trimmedOrNull(args['surfaceId']);
    final path = _trimmedOrNull(args['path']) ?? '/';
    final updates = args['updates'];

    if (surfaceId == null || updates is! Map) {
      return const AiAgentToolExecutionResult(
        success: false,
        summary: 'Invalid A2UI data update',
        error: 'Provide "surfaceId" and "updates" object.',
      );
    }

    final msg = <String, dynamic>{
      'dataModelUpdate': <String, dynamic>{
        'surfaceId': surfaceId,
        'path': path,
        'value': Map<String, dynamic>.from(updates),
      },
    };

    return AiAgentToolExecutionResult(
      success: true,
      summary: 'Updated interactive card "$surfaceId"',
      data: <String, dynamic>{
        'surfaceId': surfaceId,
        'path': path,
        'a2uiMessages': <Map<String, dynamic>>[msg],
      },
    );
  }

  LoanProgram? _findProgramByName(String name) {
    final lower = name.trim().toLowerCase();
    for (final program in _loanPrograms.allPrograms) {
      if (program.name.toLowerCase() == lower) {
        return program;
      }
    }
    return null;
  }

  LoanProgram? _resolveProgram({String? id, String? name}) {
    if (id != null) {
      final byId = _loanPrograms.getById(id);
      if (byId != null) return byId;
    }
    if (name != null) {
      return _findProgramByName(name);
    }
    return null;
  }

  static LoanProgramType? _parseProgramType(Object? raw) {
    final value = _trimmedOrNull(raw)?.toLowerCase();
    if (value == null) return null;
    switch (value) {
      case 'conventional':
      case 'conv':
        return LoanProgramType.conventional;
      case 'fha':
        return LoanProgramType.fha;
      case 'va':
        return LoanProgramType.va;
      case 'usda':
        return LoanProgramType.usda;
      case 'jumbo':
        return LoanProgramType.jumbo;
      case 'nonqm':
      case 'non_qm':
      case 'non-qm':
        return LoanProgramType.nonQm;
      case 'custom':
        return LoanProgramType.custom;
      default:
        return null;
    }
  }

  static List<ShareChannel> _parseShareChannels(List<String> rawChannels) {
    final out = <ShareChannel>[];
    for (final raw in rawChannels) {
      final lower = raw.trim().toLowerCase();
      for (final channel in ShareChannel.values) {
        if (channel.name.toLowerCase() == lower && !out.contains(channel)) {
          out.add(channel);
          break;
        }
      }
    }
    return out;
  }

  static String? _validateNmlsAndEmail({
    required String nmls,
    required String email,
  }) {
    final n = nmls.trim();
    final e = email.trim();
    if (n.isNotEmpty && !RegExp(r'^\d{1,10}$').hasMatch(n)) {
      return 'NMLS # must be digits only';
    }
    if (e.isNotEmpty && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e)) {
      return 'Enter a valid email address';
    }
    return null;
  }

  static int? _parseColorHex(String raw) {
    var cleaned = raw.trim();
    if (cleaned.startsWith('#')) {
      cleaned = cleaned.substring(1);
    } else if (cleaned.toLowerCase().startsWith('0x')) {
      cleaned = cleaned.substring(2);
    }
    if (cleaned.length == 6) {
      cleaned = 'FF$cleaned';
    }
    if (cleaned.length != 8) return null;
    return int.tryParse(cleaned, radix: 16);
  }

  static String? _trimmedOrNull(Object? raw) {
    if (raw is! String) return null;
    final trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static List<String> _stringList(Object? raw) {
    if (raw is! List) return const <String>[];
    return raw
        .map((e) => e?.toString().trim() ?? '')
        .where((e) => e.isNotEmpty)
        .toList();
  }
}
