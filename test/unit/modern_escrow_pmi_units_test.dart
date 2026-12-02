import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loan_ranger/src/core/di/service_locator.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/calculator_display_provider.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/calculator_provider.dart';
import 'package:loan_ranger/src/features/calculator/domain/models/escrow_unit.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/amortization_service.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/core_calculation_service.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/persistence_service.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/qualification_service.dart';
import 'package:loan_ranger/src/features/calculator/presentation/widgets/modern_calculator.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

CalculatorProvider _buildCalculatorProvider() {
  return CalculatorProvider(
    coreCalculationService: serviceLocator<CoreCalculationService>(),
    amortizationService: serviceLocator<AmortizationService>(),
    qualificationService: serviceLocator<QualificationService>(),
    persistenceService: serviceLocator<CalculatorPersistenceService>(),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await configureDependencies();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('EscrowUnitConverter & EscrowUnitPreferences', () {
    test('converts annually-stored fields (tax, insurance, pmi) cleanly', () {
      for (final field in [
        EscrowField.tax,
        EscrowField.insurance,
        EscrowField.pmi,
      ]) {
        expect(
          EscrowUnitConverter.toStoredValue(field, 400, EscrowPeriod.monthly),
          4800,
        );
        expect(
          EscrowUnitConverter.toStoredValue(field, 4800, EscrowPeriod.annual),
          4800,
        );
        expect(
          EscrowUnitConverter.fromStoredValue(
            field,
            4800,
            EscrowPeriod.monthly,
          ),
          400,
        );
        expect(
          EscrowUnitConverter.fromStoredValue(field, 4800, EscrowPeriod.annual),
          4800,
        );
      }
    });

    test('converts monthly-stored HOA field cleanly', () {
      expect(
        EscrowUnitConverter.toStoredValue(
          EscrowField.hoa,
          250,
          EscrowPeriod.monthly,
        ),
        250,
      );
      expect(
        EscrowUnitConverter.toStoredValue(
          EscrowField.hoa,
          1200,
          EscrowPeriod.annual,
        ),
        100,
      );
      expect(
        EscrowUnitConverter.fromStoredValue(
          EscrowField.hoa,
          100,
          EscrowPeriod.annual,
        ),
        1200,
      );
      expect(
        EscrowUnitConverter.fromStoredValue(
          EscrowField.hoa,
          100,
          EscrowPeriod.monthly,
        ),
        100,
      );
    });

    test('persists and reloads per-field escrow unit preferences', () async {
      const defaults = EscrowUnitPreferences.defaults();
      expect(defaults.periodFor(EscrowField.tax), EscrowPeriod.annual);
      expect(defaults.periodFor(EscrowField.insurance), EscrowPeriod.annual);
      expect(defaults.periodFor(EscrowField.pmi), EscrowPeriod.monthly);
      expect(defaults.periodFor(EscrowField.hoa), EscrowPeriod.monthly);

      final modified = defaults
          .withField(EscrowField.tax, EscrowPeriod.monthly)
          .withField(EscrowField.pmi, EscrowPeriod.annual);
      await modified.save();

      final reloaded = await EscrowUnitPreferences.load();
      expect(reloaded, modified);
      expect(reloaded.periodFor(EscrowField.tax), EscrowPeriod.monthly);
      expect(reloaded.periodFor(EscrowField.pmi), EscrowPeriod.annual);
    });
  });

  group('ModernCalculator PMI chip & Monthly/Annual toggle', () {
    late CalculatorProvider calcProvider;
    late CalculatorDisplayNotifier displayNotifier;

    setUp(() {
      calcProvider = _buildCalculatorProvider();
      displayNotifier = CalculatorDisplayNotifier();
    });

    tearDown(() {
      calcProvider.dispose();
      displayNotifier.dispose();
    });

    Widget createWidget() {
      return MultiProvider(
        providers: [
          ChangeNotifierProvider<CalculatorProvider>.value(value: calcProvider),
          ChangeNotifierProvider<CalculatorDisplayNotifier>.value(
            value: displayNotifier,
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: ModernCalculator())),
      );
    }

    testWidgets(
      'displays PMI chip with defaults and enters monthly PMI into annual storage and PITI',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        expect(find.text('PMI'), findsOneWidget);
        expect(find.text('Tax'), findsOneWidget);
        expect(find.text('Ins'), findsOneWidget);
        expect(find.text('HOA'), findsOneWidget);
        expect(find.byKey(const Key('escrow_unit_toggle_mo')), findsOneWidget);
        expect(find.byKey(const Key('escrow_unit_toggle_yr')), findsOneWidget);

        // Enter 185/mo PMI -> stored annually as 185 * 12 = 2220.
        calcProvider.setPayment(value: 2000);
        displayNotifier.setDisplayValue('185');
        await tester.pump();
        await tester.tap(find.text('PMI'));
        await tester.pumpAndSettle();

        expect(calcProvider.mortgageInsurance, closeTo(2220.0, 0.01));
        expect(calcProvider.monthlyEscrowExpenses, closeTo(185.0, 0.01));
        expect(calcProvider.pitiPayment, closeTo(2185.0, 0.01));
        expect(find.text('PMI/mo = \$185.00'), findsOneWidget);

        // Double-tap PMI clears with UNDO restoring 2220.
        await tester.tap(find.text('PMI'));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.text('PMI'));
        await tester.pumpAndSettle();

        expect(calcProvider.mortgageInsurance, isNull);
        expect(find.text('PMI cleared'), findsOneWidget);
        await tester.tap(find.text('UNDO'));
        await tester.pumpAndSettle();
        expect(calcProvider.mortgageInsurance, closeTo(2220.0, 0.01));

        await tester.pump(const Duration(seconds: 4));
      },
    );

    testWidgets(
      'global /mo and /yr toggle converts Tax & HOA entry and display cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        // Switch all 4 escrow chips to /mo.
        await tester.tap(find.byKey(const Key('escrow_unit_toggle_mo')));
        await tester.pumpAndSettle();

        // Enter 400 monthly Tax -> stores 4800 annually.
        displayNotifier.setDisplayValue('400');
        await tester.pump();
        await tester.tap(find.text('Tax'));
        await tester.pumpAndSettle();

        expect(calcProvider.propertyTax, closeTo(4800.0, 0.01));
        expect(find.text(r'$400.00'), findsOneWidget);

        // Switch all 4 escrow chips to /yr -> displays $4,800.00 without altering storage.
        await tester.tap(find.byKey(const Key('escrow_unit_toggle_yr')));
        await tester.pumpAndSettle();

        expect(calcProvider.propertyTax, closeTo(4800.0, 0.01));
        expect(find.text(r'$4,800.00'), findsOneWidget);

        // Enter 1200 annual HOA while in /yr -> stores 100 monthly.
        displayNotifier.setDisplayValue('1200');
        await tester.pump();
        await tester.tap(find.text('HOA'));
        await tester.pumpAndSettle();

        expect(calcProvider.monthlyExpenses, closeTo(100.0, 0.01));
        expect(find.text(r'$1,200.00'), findsOneWidget);

        await tester.pump(const Duration(seconds: 4));
      },
    );

    testWidgets(
      'long-pressing an escrow chip toggles only that chip between /mo and /yr',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        calcProvider.setPropertyTax(value: 6000); // default /yr -> $6,000.00
        calcProvider.setMortgageInsurance(
          value: 1800,
        ); // default /mo -> $150.00

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        expect(find.text(r'$6,000.00'), findsOneWidget);
        expect(find.text(r'$150.00'), findsOneWidget);

        await tester.longPress(find.text('Tax'));
        await tester.pumpAndSettle();

        expect(find.text('Switch to Monthly (/mo)'), findsOneWidget);
        await tester.tap(find.text('Switch to Monthly (/mo)'));
        await tester.pumpAndSettle();

        // Tax now displays monthly ($500.00), while PMI remains monthly ($150.00).
        expect(find.text(r'$500.00'), findsOneWidget);
        expect(find.text(r'$150.00'), findsOneWidget);

        await tester.pump(const Duration(seconds: 4));
      },
    );
  });
}
