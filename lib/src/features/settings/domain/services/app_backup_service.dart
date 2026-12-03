import 'package:flutter/material.dart';
import 'package:loan_ranger/src/core/models/calculation_history.dart';
import 'package:loan_ranger/src/core/models/qualifying_ratio.dart';
import 'package:loan_ranger/src/core/persistence/preference_store.dart';
import 'package:loan_ranger/src/core/theme/theme_provider.dart';
import 'package:loan_ranger/src/core/utils/type_utils.dart';
import 'package:loan_ranger/src/core/utils/unit_conversion.dart';
import 'package:loan_ranger/src/features/arm/domain/models/arm_scenario.dart';
import 'package:loan_ranger/src/features/arm/domain/services/arm_preset_service.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/calculator_provider.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/layout_preference_provider.dart';
import 'package:loan_ranger/src/features/calculator/domain/models/escrow_unit.dart';
import 'package:loan_ranger/src/features/loan_programs/application/providers/loan_programs_provider.dart';
import 'package:loan_ranger/src/features/loan_programs/domain/models/loan_program.dart';
import 'package:loan_ranger/src/features/nlp/application/providers/ai_skills_provider.dart';
import 'package:loan_ranger/src/features/nlp/application/providers/nlp_settings_provider.dart';
import 'package:loan_ranger/src/features/nlp/domain/models/ai_model_config.dart';
import 'package:loan_ranger/src/features/nlp/domain/models/ai_skill.dart';
import 'package:loan_ranger/src/features/options/application/rate_sheet_store.dart';
import 'package:loan_ranger/src/features/options/domain/models/member_profile.dart';
import 'package:loan_ranger/src/features/qualification/application/providers/qualifying_ratios_provider.dart';
import 'package:loan_ranger/src/features/settings/domain/models/app_backup_bundle.dart';
import 'package:loan_ranger/src/features/settings/domain/providers/mlo_profile_provider.dart';
import 'package:loan_ranger/src/features/settings/domain/services/backup_format_codec.dart';
import 'package:loan_ranger/src/features/share/application/providers/share_templates_provider.dart';
import 'package:loan_ranger/src/features/share/domain/models/share_template.dart';
import 'package:loan_ranger/src/features/share/domain/models/shared_calculator_link.dart';

class BackupImportResult {
  const BackupImportResult({
    required this.appliedSections,
    this.historyEntriesCount = 0,
    this.customRatiosCount = 0,
    this.customProgramsCount = 0,
    this.customTemplatesCount = 0,
    this.customSkillsCount = 0,
  });

  final Set<BackupSection> appliedSections;
  final int historyEntriesCount;
  final int customRatiosCount;
  final int customProgramsCount;
  final int customTemplatesCount;
  final int customSkillsCount;
}

/// Coordinates exporting and importing all non-secret settings, profiles,
/// configurations, and calculation history across JSON and YAML.
class AppBackupService {
  AppBackupService({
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

  Future<AppBackupBundle> exportBundle({
    Set<BackupSection> sections = const <BackupSection>{
      BackupSection.profile,
      BackupSection.preferences,
      BackupSection.configurations,
      BackupSection.history,
    },
    String appVersion = '',
  }) async {
    await _preferenceStore.load();
    final escrowUnits = await EscrowUnitPreferences.load();
    final armPreset = await _armPresetStorage.load();
    final rateSheet = RateSheetStore(_preferenceStore).load();

    Map<String, dynamic>? profileMap;
    if (sections.contains(BackupSection.profile)) {
      profileMap = <String, dynamic>{
        'mloName': _mloProfile.mloName,
        'mloNmls': _mloProfile.mloNmls,
        'mloCompany': _mloProfile.mloCompany,
        'mloPhone': _mloProfile.mloPhone,
        'mloEmail': _mloProfile.mloEmail,
        'disclaimerText': _mloProfile.disclaimerText,
        'applyUrl': _mloProfile.applyUrl,
        'logoUrl': _mloProfile.logoUrl,
        if (_mloProfile.logoBytesBase64.isNotEmpty)
          'logoBytesBase64': _mloProfile.logoBytesBase64,
        'accentColorValue': _mloProfile.accentColorValue,
        'defaultInterestRate': _mloProfile.defaultInterestRate,
        'defaultTermYears': _mloProfile.defaultTermYears,
        'defaultDownPaymentPct': _mloProfile.defaultDownPaymentPct,
        'defaultPropertyTaxRate': _mloProfile.defaultPropertyTaxRate,
        'defaultInsuranceRate': _mloProfile.defaultInsuranceRate,
      };
    }

    Map<String, dynamic>? preferencesMap;
    if (sections.contains(BackupSection.preferences)) {
      preferencesMap = <String, dynamic>{
        'themeMode': _theme.themeMode == ThemeMode.dark ? 'dark' : 'light',
        'calculatorLayout': _layout.layout == CalculatorLayout.modern
            ? 'modern'
            : 'classic',
        'escrowUnits': escrowUnits.toCompactJson(),
        'units': <String, String>{
          'taxInsurance': _units.isTaxInsuranceMonthly ? 'monthly' : 'annual',
          'downPayment': _units.isDownPaymentDollar ? 'dollar' : 'percentage',
          'term': _units.isTermMonths ? 'months' : 'years',
        },
      };
    }

    Map<String, dynamic>? configurationsMap;
    if (sections.contains(BackupSection.configurations)) {
      configurationsMap = <String, dynamic>{
        'qualifyingRatios': <String, dynamic>{
          'selectedId': _ratios.selectedRatio?.id,
          'custom': _ratios.customRatios.map((r) => r.toJson()).toList(),
        },
        'loanPrograms': <String, dynamic>{
          'selectedId': _loanPrograms.selectedProgram?.id,
          'builtInOverrides': _loanPrograms.builtInOverrides
              .map((p) => p.toJson())
              .toList(),
          'custom': _loanPrograms.customPrograms
              .map((p) => p.toJson())
              .toList(),
        },
        'shareTemplates': <String, dynamic>{
          'selectedByChannel': <String, String>{
            for (final entry in _shareTemplates.selectedTemplateIds.entries)
              entry.key.name: entry.value,
          },
          'custom': _shareTemplates.customTemplates
              .map((t) => t.toJson())
              .toList(),
        },
        // API key is intentionally never exported.
        'aiModelConfig': _nlpSettings.modelConfig.toJson(),
        'aiSkills': <String, dynamic>{
          'builtInOverrides': _aiSkills.builtInOverrides
              .map((s) => s.toJson())
              .toList(),
          'custom': _aiSkills.customSkills.map((s) => s.toJson()).toList(),
          'recentRuns': _aiSkills.recentRuns.map((r) => r.toJson()).toList(),
        },
        if (rateSheet.ratesByProgramId.isNotEmpty)
          'optionsRateSheet': rateSheet.ratesByProgramId,
        if (armPreset != null) 'armPreset': armPreset.toJson(),
      };
    }

    Map<String, dynamic>? historyMap;
    if (sections.contains(BackupSection.history)) {
      final sessionCompact = MainCalculatorSetupData.fromProviders(
        _calculator,
        layout: _layout,
        escrowUnits: escrowUnits,
      ).toCompactJson();
      historyMap = <String, dynamic>{
        'entries': _calculator.history.entries.map((e) => e.toJson()).toList(),
        if (sessionCompact.isNotEmpty) 'currentSession': sessionCompact,
      };
    }

    return AppBackupBundle(
      exportedAt: DateTime.now().toUtc(),
      appVersion: appVersion,
      profile: profileMap,
      preferences: preferencesMap,
      configurations: configurationsMap,
      history: historyMap,
    );
  }

  Future<String> exportEncoded({
    required BackupFormat format,
    Set<BackupSection> sections = const <BackupSection>{
      BackupSection.profile,
      BackupSection.preferences,
      BackupSection.configurations,
      BackupSection.history,
    },
    String appVersion = '',
  }) async {
    final bundle = await exportBundle(
      sections: sections,
      appVersion: appVersion,
    );
    return BackupFormatCodec.encode(bundle.toJson(), format);
  }

  ({BackupFormat format, AppBackupBundle bundle}) parseEncoded(String raw) {
    final decoded = BackupFormatCodec.decode(raw);
    return (
      format: decoded.format,
      bundle: AppBackupBundle.fromJson(decoded.data),
    );
  }

  Future<BackupImportResult> importBundle(
    AppBackupBundle bundle, {
    required Set<BackupSection> sections,
    BackupImportMode mode = BackupImportMode.merge,
  }) async {
    final replace = mode == BackupImportMode.replace;
    final applied = <BackupSection>{};
    var historyCount = 0;
    var ratiosCount = 0;
    var programsCount = 0;
    var templatesCount = 0;
    var skillsCount = 0;

    if (sections.contains(BackupSection.profile) && bundle.profile != null) {
      await _importProfile(bundle.profile!, replace: replace);
      applied.add(BackupSection.profile);
    }

    if (sections.contains(BackupSection.preferences) &&
        bundle.preferences != null) {
      await _importPreferences(bundle.preferences!);
      applied.add(BackupSection.preferences);
    }

    if (sections.contains(BackupSection.configurations) &&
        bundle.configurations != null) {
      final counts = await _importConfigurations(
        bundle.configurations!,
        replace: replace,
      );
      ratiosCount = counts.ratios;
      programsCount = counts.programs;
      templatesCount = counts.templates;
      skillsCount = counts.skills;
      applied.add(BackupSection.configurations);
    }

    if (sections.contains(BackupSection.history) && bundle.history != null) {
      historyCount = await _importHistory(bundle.history!, replace: replace);
      applied.add(BackupSection.history);
    }

    return BackupImportResult(
      appliedSections: applied,
      historyEntriesCount: historyCount,
      customRatiosCount: ratiosCount,
      customProgramsCount: programsCount,
      customTemplatesCount: templatesCount,
      customSkillsCount: skillsCount,
    );
  }

  Future<void> _importProfile(
    Map<String, dynamic> profile, {
    required bool replace,
  }) async {
    String pickString(String key, String current) {
      final incoming = profile[key];
      if (incoming is String) {
        if (replace || incoming.isNotEmpty) return incoming;
      }
      return replace ? '' : current;
    }

    await _mloProfile.saveProfile(
      name: pickString('mloName', _mloProfile.mloName),
      nmls: pickString('mloNmls', _mloProfile.mloNmls),
      company: pickString('mloCompany', _mloProfile.mloCompany),
      phone: pickString('mloPhone', _mloProfile.mloPhone),
      email: pickString('mloEmail', _mloProfile.mloEmail),
    );

    final disclaimer = profile['disclaimerText'];
    if (disclaimer is String && (replace || disclaimer.isNotEmpty)) {
      await _mloProfile.saveDisclaimer(disclaimer);
    }

    await _mloProfile.saveBranding(
      applyUrl: pickString('applyUrl', _mloProfile.applyUrl),
      logoUrl: pickString('logoUrl', _mloProfile.logoUrl),
    );

    final logoB64 = profile['logoBytesBase64'];
    if (logoB64 is String && (replace || logoB64.isNotEmpty)) {
      await _mloProfile.setLogoBytesBase64(logoB64);
    } else if (replace) {
      await _mloProfile.setLogoBytesBase64('');
    }

    final rawAccent = profile['accentColorValue'];
    if (rawAccent is num) {
      await _mloProfile.setAccentColor(rawAccent.toInt());
    }

    double? pickDouble(String key, double? current) {
      if (!profile.containsKey(key)) return replace ? null : current;
      final val = TypeUtils.toDouble(profile[key]);
      if (val != null && val.isFinite) return val;
      return replace ? null : current;
    }

    await _mloProfile.saveCalculatorDefaults(
      interestRate: pickDouble(
        'defaultInterestRate',
        _mloProfile.defaultInterestRate,
      ),
      termYears: pickDouble('defaultTermYears', _mloProfile.defaultTermYears),
      downPaymentPct: pickDouble(
        'defaultDownPaymentPct',
        _mloProfile.defaultDownPaymentPct,
      ),
      propertyTaxRate: pickDouble(
        'defaultPropertyTaxRate',
        _mloProfile.defaultPropertyTaxRate,
      ),
      insuranceRate: pickDouble(
        'defaultInsuranceRate',
        _mloProfile.defaultInsuranceRate,
      ),
    );
  }

  Future<void> _importPreferences(Map<String, dynamic> prefs) async {
    final rawTheme = prefs['themeMode'];
    if (rawTheme == 'dark') {
      _theme.setThemeMode(ThemeMode.dark);
    } else if (rawTheme == 'light') {
      _theme.setThemeMode(ThemeMode.light);
    }

    final rawLayout = prefs['calculatorLayout'];
    if (rawLayout == 'modern') {
      await _layout.setLayout(CalculatorLayout.modern);
    } else if (rawLayout == 'classic') {
      await _layout.setLayout(CalculatorLayout.classic);
    }

    final escrow = EscrowUnitPreferences.fromCompactJson(prefs['escrowUnits']);
    if (escrow != null) {
      await escrow.save();
    }

    final rawUnits = prefs['units'];
    if (rawUnits is Map) {
      final ti = rawUnits['taxInsurance'];
      if (ti == 'monthly') {
        _units.setTaxInsuranceUnit(TimeUnit.monthly);
      } else if (ti == 'annual') {
        _units.setTaxInsuranceUnit(TimeUnit.annual);
      }
      final dp = rawUnits['downPayment'];
      if (dp == 'dollar') {
        _units.setDownPaymentUnit(AmountUnit.dollar);
      } else if (dp == 'percentage') {
        _units.setDownPaymentUnit(AmountUnit.percentage);
      }
      final term = rawUnits['term'];
      if (term == 'months') {
        _units.setTermUnit(TermUnit.months);
      } else if (term == 'years') {
        _units.setTermUnit(TermUnit.years);
      }
    }
  }

  Future<({int ratios, int programs, int templates, int skills})>
  _importConfigurations(
    Map<String, dynamic> cfg, {
    required bool replace,
  }) async {
    var ratiosCount = 0;
    var programsCount = 0;
    var templatesCount = 0;
    var skillsCount = 0;

    final rawRatios = cfg['qualifyingRatios'];
    if (rawRatios is Map) {
      final customList = _parseList<QualifyingRatio>(
        rawRatios['custom'],
        QualifyingRatio.fromJson,
      );
      ratiosCount = customList.length;
      await _ratios.importRatios(
        customRatios: customList,
        selectedRatioId: rawRatios['selectedId'] as String?,
        replace: replace,
      );
    }

    final rawPrograms = cfg['loanPrograms'];
    if (rawPrograms is Map) {
      final overrides = _parseList<LoanProgram>(
        rawPrograms['builtInOverrides'],
        LoanProgram.fromJson,
      );
      final customList = _parseList<LoanProgram>(
        rawPrograms['custom'],
        LoanProgram.fromJson,
      );
      programsCount = customList.length;
      await _loanPrograms.importPrograms(
        builtInOverrides: overrides,
        customPrograms: customList,
        selectedProgramId: rawPrograms['selectedId'] as String?,
        replace: replace,
      );
    }

    final rawTemplates = cfg['shareTemplates'];
    if (rawTemplates is Map) {
      final customList = _parseList<ShareTemplate>(
        rawTemplates['custom'],
        ShareTemplate.fromJson,
      );
      templatesCount = customList.length;
      final selectedMap = <ShareChannel, String>{};
      final rawSelected = rawTemplates['selectedByChannel'];
      if (rawSelected is Map) {
        for (final entry in rawSelected.entries) {
          final channelName = entry.key.toString();
          final templateId = entry.value;
          if (templateId is! String) continue;
          for (final channel in ShareChannel.values) {
            if (channel.name == channelName) {
              selectedMap[channel] = templateId;
              break;
            }
          }
        }
      }
      await _shareTemplates.importTemplates(
        customTemplates: customList,
        selectedByChannel: selectedMap,
        replace: replace,
      );
    }

    final rawModel = cfg['aiModelConfig'];
    if (rawModel is Map) {
      await _nlpSettings.updateModelConfig(
        AiModelConfig.fromJson(Map<String, dynamic>.from(rawModel)),
      );
    }

    final rawSkills = cfg['aiSkills'];
    if (rawSkills is Map) {
      final overrides = _parseList<AiSkill>(
        rawSkills['builtInOverrides'],
        AiSkill.fromJson,
      );
      final customList = _parseList<AiSkill>(
        rawSkills['custom'],
        AiSkill.fromJson,
      );
      final runs = rawSkills.containsKey('recentRuns')
          ? _parseList<AiSkillRunRecord>(
              rawSkills['recentRuns'],
              AiSkillRunRecord.fromJson,
            )
          : null;
      skillsCount = customList.length;
      await _aiSkills.importSkills(
        builtInOverrides: overrides,
        customSkills: customList,
        recentRuns: runs,
        replace: replace,
      );
    }

    final rawRateSheet = cfg['optionsRateSheet'];
    if (rawRateSheet is Map) {
      final rates = <String, double>{};
      for (final entry in rawRateSheet.entries) {
        final v = TypeUtils.toDouble(entry.value);
        if (v != null && v.isFinite && v > 0) {
          rates[entry.key.toString()] = v;
        }
      }
      await _preferenceStore.load();
      await RateSheetStore(_preferenceStore).save(RateSheet(rates));
    }

    final rawArm = cfg['armPreset'];
    if (rawArm is Map) {
      await _armPresetStorage.save(
        ArmScenario.fromJson(Map<String, dynamic>.from(rawArm)),
      );
    }

    return (
      ratios: ratiosCount,
      programs: programsCount,
      templates: templatesCount,
      skills: skillsCount,
    );
  }

  Future<int> _importHistory(
    Map<String, dynamic> historyMap, {
    required bool replace,
  }) async {
    final entries = _parseList<CalculationEntry>(
      historyMap['entries'],
      CalculationEntry.fromJson,
    );
    _calculator.importHistory(entries, replace: replace);

    final rawSession = historyMap['currentSession'];
    if (rawSession is Map) {
      final hasExisting =
          _calculator.loanAmount != null || _calculator.price != null;
      if (replace || !hasExisting) {
        final setup = MainCalculatorSetupData.fromCompactJson(
          Map<String, dynamic>.from(rawSession),
        );
        _calculator.applySharedSetup(setup);
      }
    }

    return entries.length;
  }

  static List<T> _parseList<T>(
    Object? raw,
    T Function(Map<String, dynamic> json) fromJson,
  ) {
    if (raw is! List) return <T>[];
    final parsed = <T>[];
    for (final item in raw) {
      if (item is Map) {
        try {
          parsed.add(fromJson(Map<String, dynamic>.from(item)));
        } catch (_) {
          // Skip malformed entries rather than aborting the whole import.
        }
      }
    }
    return parsed;
  }
}
