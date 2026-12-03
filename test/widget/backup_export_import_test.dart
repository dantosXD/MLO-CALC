import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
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
import 'package:loan_ranger/src/features/nlp/application/providers/ai_skills_provider.dart';
import 'package:loan_ranger/src/features/nlp/application/providers/nlp_settings_provider.dart';
import 'package:loan_ranger/src/features/nlp/domain/services/nlp_cache_service.dart';
import 'package:loan_ranger/src/features/nlp/domain/services/nlp_calculator_service.dart';
import 'package:loan_ranger/src/features/qualification/application/providers/qualifying_ratios_provider.dart';
import 'package:loan_ranger/src/features/settings/domain/providers/mlo_profile_provider.dart';
import 'package:loan_ranger/src/features/settings/domain/services/app_backup_service.dart';
import 'package:loan_ranger/src/features/settings/domain/services/backup_format_codec.dart';
import 'package:loan_ranger/src/features/settings/presentation/dialogs/backup_dialogs.dart';
import 'package:loan_ranger/src/features/share/application/providers/share_templates_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _WidgetBackupEnv {
  _WidgetBackupEnv() {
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

  testWidgets(
    'ExportBackupDialog switches to YAML and copies valid backup to clipboard',
    (tester) async {
      final env = _WidgetBackupEnv();
      addTearDown(env.dispose);
      await env.loadAll();
      await env.mlo.saveProfile(
        name: 'Taylor Brooks',
        nmls: '554433',
        company: 'Harbor Mortgage',
        phone: '',
        email: '',
      );

      String? copiedText;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () =>
                    ExportBackupDialog.show(context, backupService: env.backup),
                child: const Text('Open Export'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Export'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('YAML (.yaml)'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('backup_export_copy')));
      await tester.pumpAndSettle();

      expect(copiedText, isNotNull);
      final parsed = env.backup.parseEncoded(copiedText!);
      expect(parsed.format, BackupFormat.yaml);
      expect(parsed.bundle.profile?['mloName'], 'Taylor Brooks');
      expect(find.text('Copied YAML backup to clipboard'), findsOneWidget);
    },
  );

  testWidgets(
    'ImportBackupDialog previews YAML backup and restores profile, preferences, and history',
    (tester) async {
      tester.view.physicalSize = const Size(900, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final src = _WidgetBackupEnv();
      addTearDown(src.dispose);
      await src.loadAll();
      await src.mlo.saveProfile(
        name: 'Jordan Lee',
        nmls: '778899',
        company: 'Bayfront Loans',
        phone: '555-7700',
        email: 'jordan@bayfront.test',
      );
      src.theme.setThemeMode(ThemeMode.dark);
      await src.layout.setLayout(CalculatorLayout.modern);
      src.calc.setLoanAmount(value: 350000);
      src.calc.setInterestRate(value: 6.25);
      src.calc.setTermYears(value: 30);

      final yamlExport = await src.backup.exportEncoded(
        format: BackupFormat.yaml,
      );

      SharedPreferences.setMockInitialValues(<String, Object>{});
      final dst = _WidgetBackupEnv();
      addTearDown(dst.dispose);
      await dst.loadAll();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () =>
                    ImportBackupDialog.show(context, backupService: dst.backup),
                child: const Text('Open Import'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Import'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('backup_import_text')),
        yamlExport,
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Valid YAML backup'), findsOneWidget);
      expect(find.text('Jordan Lee • NMLS# 778899'), findsOneWidget);

      await tester.tap(find.byKey(const Key('backup_import_apply')));
      await tester.pumpAndSettle();

      expect(dst.mlo.mloName, 'Jordan Lee');
      expect(dst.mlo.mloNmls, '778899');
      expect(dst.theme.themeMode, ThemeMode.dark);
      expect(dst.layout.layout, CalculatorLayout.modern);
      expect(dst.calc.history.entries, isNotEmpty);
      expect(find.text('Imported 4 sections (merge)'), findsOneWidget);

      await tester.pump(const Duration(seconds: 1));
    },
  );
}
