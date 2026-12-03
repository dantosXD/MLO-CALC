import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loan_ranger/src/core/di/service_locator.dart';
import 'package:loan_ranger/src/core/models/calculation_history.dart';
import 'package:loan_ranger/src/core/persistence/preference_store.dart';
import 'package:loan_ranger/src/core/persistence/secure_store.dart';
import 'package:loan_ranger/src/core/services/connectivity_service.dart';
import 'package:loan_ranger/src/core/theme/theme_provider.dart';
import 'package:loan_ranger/src/core/utils/unit_conversion.dart';
import 'package:loan_ranger/src/features/arm/domain/models/arm_scenario.dart';
import 'package:loan_ranger/src/features/arm/domain/services/arm_preset_service.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/calculator_provider.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/layout_preference_provider.dart';
import 'package:loan_ranger/src/features/calculator/domain/models/escrow_unit.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/amortization_service.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/core_calculation_service.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/persistence_service.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/qualification_service.dart';
import 'package:loan_ranger/src/features/loan_programs/application/providers/loan_programs_provider.dart';
import 'package:loan_ranger/src/features/loan_programs/domain/models/loan_program.dart';
import 'package:loan_ranger/src/features/nlp/application/providers/ai_skills_provider.dart';
import 'package:loan_ranger/src/features/nlp/application/providers/nlp_settings_provider.dart';
import 'package:loan_ranger/src/features/nlp/domain/models/ai_model_config.dart';
import 'package:loan_ranger/src/features/nlp/domain/services/nlp_cache_service.dart';
import 'package:loan_ranger/src/features/nlp/domain/services/nlp_calculator_service.dart';
import 'package:loan_ranger/src/features/options/application/rate_sheet_store.dart';
import 'package:loan_ranger/src/features/options/domain/models/member_profile.dart';
import 'package:loan_ranger/src/features/qualification/application/providers/qualifying_ratios_provider.dart';
import 'package:loan_ranger/src/features/settings/domain/models/app_backup_bundle.dart';
import 'package:loan_ranger/src/features/settings/domain/providers/mlo_profile_provider.dart';
import 'package:loan_ranger/src/features/settings/domain/services/app_backup_service.dart';
import 'package:loan_ranger/src/features/settings/domain/services/backup_format_codec.dart';
import 'package:loan_ranger/src/features/share/application/providers/share_templates_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestHarness {
  _TestHarness() {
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
    nlpCalc = NLPCalculatorService();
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

  Future<void> loadAll() async {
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
    ]);
  }

  void dispose() {
    mlo.dispose();
    theme.dispose();
    layout.dispose();
    units.dispose();
    ratios.dispose();
    programs.dispose();
    templates.dispose();
    connectivity.dispose();
    nlp.dispose();
    skills.dispose();
    calc.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await configureDependencies();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('BackupFormatCodec', () {
    test(
      'round-trips complex nested maps, lists, quotes, leading zeros, and booleans in JSON and YAML',
      () {
        final sample = <String, dynamic>{
          'app': 'mlo_calc',
          'schemaVersion': 1,
          'profile': <String, dynamic>{
            'mloName': 'Jane "Loan Pro" Doe',
            'mloNmls': '012345',
            'boolString': 'true',
            'nullString': 'null',
            'multiline': 'Line 1: hello # world\nLine 2: second',
            'rate': 6.375,
            'emptyMap': <String, dynamic>{},
            'emptyList': <dynamic>[],
          },
          'items': <dynamic>[
            <String, dynamic>{
              'id': 'item-1',
              'active': true,
              'tags': <String>['fha', 'va-2026', 'note: special'],
            },
            <String, dynamic>{
              'id': 'item-2',
              'active': false,
              'count': 42,
              'optional': null,
            },
          ],
        };

        for (final format in BackupFormat.values) {
          final encoded = BackupFormatCodec.encode(sample, format);
          final decoded = BackupFormatCodec.decode(encoded);
          expect(decoded.format, format);
          expect(decoded.data['app'], 'mlo_calc');
          expect(decoded.data['schemaVersion'], 1);

          final p = decoded.data['profile'] as Map<String, dynamic>;
          expect(p['mloName'], 'Jane "Loan Pro" Doe');
          expect(p['mloNmls'], '012345');
          expect(p['boolString'], 'true');
          expect(p['nullString'], 'null');
          expect(p['multiline'], 'Line 1: hello # world\nLine 2: second');
          expect(p['rate'], 6.375);
          expect(p['emptyMap'], isEmpty);
          expect(p['emptyList'], isEmpty);

          final items = decoded.data['items'] as List<dynamic>;
          expect(items.length, 2);
          expect((items[0] as Map)['tags'], [
            'fha',
            'va-2026',
            'note: special',
          ]);
          expect((items[1] as Map)['active'], isFalse);
          expect((items[1] as Map)['count'], 42);
          expect((items[1] as Map)['optional'], isNull);
        }
      },
    );

    test(
      'parses YAML comments, document markers, and throws FormatException on invalid text',
      () {
        const yaml = '''
---
# Comment line
app: mlo_calc
schemaVersion: 1
profile:
  mloName: Alice # inline comment
''';
        final decoded = BackupFormatCodec.decode(yaml);
        expect(decoded.format, BackupFormat.yaml);
        expect((decoded.data['profile'] as Map)['mloName'], 'Alice');

        expect(() => BackupFormatCodec.decode('   '), throwsFormatException);
        expect(
          () => BackupFormatCodec.decode('not a map'),
          throwsFormatException,
        );
      },
    );
  });

  group('AppBackupService', () {
    test(
      'exports and imports full profile, preferences, configurations, and history in YAML without leaking API key',
      () async {
        final src = _TestHarness();
        addTearDown(src.dispose);
        await src.loadAll();

        // Seed source state.
        await src.mlo.saveProfile(
          name: 'Alex Morgan',
          nmls: '098765',
          company: 'Summit Lending',
          phone: '555-0199',
          email: 'alex@summit.test',
        );
        await src.mlo.saveDisclaimer('State NMLS notice.');
        await src.mlo.saveBranding(
          applyUrl: 'https://summit.test/apply',
          logoUrl: 'https://summit.test/logo.png',
        );
        await src.mlo.setAccentColor(0xFF1E3A8A);
        await src.mlo.saveCalculatorDefaults(
          interestRate: 6.25,
          termYears: 30,
          downPaymentPct: 15,
          propertyTaxRate: 1.25,
          insuranceRate: 0.45,
        );

        src.theme.setThemeMode(ThemeMode.dark);
        await src.layout.setLayout(CalculatorLayout.modern);
        src.units.setTaxInsuranceUnit(TimeUnit.monthly);
        await const EscrowUnitPreferences.fromPeriods(
          tax: EscrowPeriod.monthly,
          insurance: EscrowPeriod.annual,
          pmi: EscrowPeriod.monthly,
          hoa: EscrowPeriod.annual,
        ).save();

        final customRatio = await src.ratios.addRatio(
          name: 'Jumbo Flex',
          housingRatio: 33,
          debtRatio: 45,
        );
        await src.ratios.selectRatio(customRatio);

        final customProgram = await src.programs.addProgram(
          name: 'Custom 5/1',
          description: 'Custom program',
          type: DefaultLoanPrograms.programs.first.type,
          housingRatio: 30,
          debtRatio: 43,
          minDownPaymentPercent: 10,
        );
        src.programs.selectProgram(customProgram);

        final customTpl = await src.templates.upsertCustomTemplate(
          name: 'VIP Quote',
          subject: 'Your Quote',
          body: 'Rate {{interest_rate}}',
        );
        await src.templates.setTemplateForChannel(
          ShareChannel.email,
          customTpl,
        );

        await src.nlp.setApiKey('SECRET_GEMINI_KEY_DO_NOT_EXPORT');
        await src.nlp.updateModelConfig(
          const AiModelConfig(modelId: 'gemini-2.5-pro', temperature: 0.3),
        );
        await src.skills.addSkill(
          name: 'Rate Drop Pitch',
          promptTemplate: 'Draft a pitch for {{loan_amount}}',
        );
        await RateSheetStore(
          src.prefs,
        ).save(const RateSheet({'fha_30': 6.125}));
        await src.armStorage.save(
          const ArmScenario(
            loanAmount: 500000,
            termYears: 30,
            initialRate: 5.5,
            initialFixedYears: 5,
            adjustmentFrequencyYears: 1,
            rateChangePerAdjustment: 1,
            periodicCap: 2,
            lifetimeCap: 10,
            lifetimeFloor: 2.5,
          ),
        );

        src.calc.setPrice(value: 500000);
        src.calc.setDownPayment(value: 20);
        src.calc.setInterestRate(value: 6.5);
        src.calc.setTermYears(value: 30);
        expect(src.calc.history.entries, isNotEmpty);

        final yamlBackup = await src.backup.exportEncoded(
          format: BackupFormat.yaml,
          appVersion: '1.0.71',
        );
        expect(yamlBackup, isNot(contains('SECRET_GEMINI_KEY_DO_NOT_EXPORT')));

        // Reset mock storage for fresh destination app instance.
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final dst = _TestHarness();
        addTearDown(dst.dispose);
        await dst.loadAll();
        await dst.nlp.setApiKey('RECEIVER_EXISTING_KEY');

        final parsed = dst.backup.parseEncoded(yamlBackup);
        expect(parsed.format, BackupFormat.yaml);

        final result = await dst.backup.importBundle(
          parsed.bundle,
          sections: parsed.bundle.availableSections,
          mode: BackupImportMode.merge,
        );
        expect(result.appliedSections, BackupSection.values.toSet());

        // Verify profile restored.
        expect(dst.mlo.mloName, 'Alex Morgan');
        expect(dst.mlo.mloNmls, '098765');
        expect(dst.mlo.mloCompany, 'Summit Lending');
        expect(dst.mlo.disclaimerText, 'State NMLS notice.');
        expect(dst.mlo.accentColorValue, 0xFF1E3A8A);
        expect(dst.mlo.defaultInterestRate, 6.25);

        // Verify preferences restored.
        expect(dst.theme.themeMode, ThemeMode.dark);
        expect(dst.layout.layout, CalculatorLayout.modern);
        expect(dst.units.isTaxInsuranceMonthly, isTrue);
        final restoredEscrow = await EscrowUnitPreferences.load();
        expect(restoredEscrow.tax, EscrowPeriod.monthly);
        expect(restoredEscrow.hoa, EscrowPeriod.annual);

        // Verify configurations restored and receiver API key preserved.
        expect(
          dst.ratios.customRatios.any((r) => r.name == 'Jumbo Flex'),
          isTrue,
        );
        expect(dst.ratios.selectedRatio?.name, 'Jumbo Flex');
        expect(
          dst.programs.customPrograms.any((p) => p.name == 'Custom 5/1'),
          isTrue,
        );
        expect(dst.programs.selectedProgram?.name, 'Custom 5/1');
        expect(
          dst.templates.customTemplates.any((t) => t.name == 'VIP Quote'),
          isTrue,
        );
        expect(
          dst.templates.templateForChannel(ShareChannel.email).name,
          'VIP Quote',
        );
        expect(dst.nlp.modelConfig.modelId, 'gemini-2.5-pro');
        expect(dst.nlp.modelConfig.temperature, 0.3);
        expect(dst.nlp.apiKey, 'RECEIVER_EXISTING_KEY');
        expect(
          dst.skills.customSkills.any((s) => s.name == 'Rate Drop Pitch'),
          isTrue,
        );
        expect(
          RateSheetStore(dst.prefs).load().ratesByProgramId['fha_30'],
          6.125,
        );
        final restoredArm = await dst.armStorage.load();
        expect(restoredArm?.loanAmount, 500000);

        // Verify history & active calculator session restored.
        expect(dst.calc.history.entries, isNotEmpty);
        expect(dst.calc.loanAmount, 400000);
        expect(dst.calc.interestRate, 6.5);
      },
    );

    test(
      'merge keeps existing history while replace overwrites selected sections',
      () async {
        final h = _TestHarness();
        addTearDown(h.dispose);
        await h.loadAll();

        h.calc.importHistory([
          CalculationEntry.fromLoanCalculation(
            type: CalculationEntryType.payment,
            loanAmount: 300000,
            interestRate: 6.0,
            termYears: 30,
            payment: 1798.65,
          ),
        ]);
        final existingId = h.calc.history.entries.first.id;

        final incomingBundle = AppBackupBundle(
          exportedAt: DateTime.now().toUtc(),
          history: <String, dynamic>{
            'entries': <Map<String, dynamic>>[
              CalculationEntry.fromLoanCalculation(
                type: CalculationEntryType.payment,
                loanAmount: 450000,
                interestRate: 6.5,
                termYears: 30,
                payment: 2844.31,
              ).toJson(),
            ],
          },
        );

        // Merge mode keeps existingId + adds incoming entry.
        await h.backup.importBundle(
          incomingBundle,
          sections: {BackupSection.history},
          mode: BackupImportMode.merge,
        );
        expect(h.calc.history.entries.length, 2);
        expect(h.calc.history.entries.any((e) => e.id == existingId), isTrue);

        // Replace mode overwrites existing entries.
        await h.backup.importBundle(
          incomingBundle,
          sections: {BackupSection.history},
          mode: BackupImportMode.replace,
        );
        expect(h.calc.history.entries.length, 1);
        expect(h.calc.history.entries.first.loanAmount, 450000);
      },
    );
  });
}
