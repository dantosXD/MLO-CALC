import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loan_ranger/src/core/di/service_locator.dart';
import 'package:loan_ranger/src/core/persistence/preference_store.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/calculator_display_provider.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/calculator_provider.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/layout_preference_provider.dart';
import 'package:loan_ranger/src/features/calculator/application/states/loan_quote_state.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/amortization_service.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/core_calculation_service.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/persistence_service.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/qualification_service.dart';
import 'package:loan_ranger/src/features/calculator/presentation/screens/calculator_screen.dart';
import 'package:loan_ranger/src/features/calculator/presentation/widgets/modern_calculator.dart';
import 'package:loan_ranger/src/features/loan_programs/domain/models/loan_program.dart';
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
  setUpAll(() async {
    await configureDependencies();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Purchase triangle auto-fill (CalculatorProvider)', () {
    late CalculatorProvider provider;

    setUp(() {
      provider = _buildCalculatorProvider();
    });

    tearDown(() {
      provider.dispose();
    });

    test('Price (500k) + L/A (400k) auto-fills down payment 100k (20%)', () {
      provider.setPrice(value: 500000);
      provider.setLoanAmount(value: 400000);

      expect(provider.downPayment, closeTo(100000, 0.01));
      expect(provider.downPaymentPercentage, closeTo(20.0, 0.01));
    });

    test('L/A (400k) + Price (500k) auto-fills down payment 100k (20%)', () {
      provider.setLoanAmount(value: 400000);
      provider.setPrice(value: 500000);

      expect(provider.downPayment, closeTo(100000, 0.01));
      expect(provider.downPaymentPercentage, closeTo(20.0, 0.01));
    });

    test(
      'Price (500k) + DnPmt (20%) derives L/A 400k; updating L/A to 350k updates DnPmt to 150k (30%)',
      () {
        provider.setPrice(value: 500000);
        provider.setDownPayment(value: 20);
        expect(provider.loanAmount, closeTo(400000, 0.01));

        provider.setLoanAmount(value: 350000);
        expect(provider.downPayment, closeTo(150000, 0.01));
        expect(provider.downPaymentPercentage, closeTo(30.0, 0.01));
      },
    );

    test('Price (500k) + L/A (500k) auto-fills 0% down payment', () {
      provider.setPrice(value: 500000);
      provider.setLoanAmount(value: 500000);

      expect(provider.downPayment, 0.0);
      expect(provider.downPaymentPercentage, 0.0);
    });

    test(
      'Small dollar difference < \$100 stores percentage rather than misparsed dollars',
      () {
        provider.setPrice(value: 400000);
        provider.setLoanAmount(value: 399950);

        expect(provider.downPayment, closeTo(0.0125, 1e-6));
        final resolvedDollars = LoanQuoteState.resolveDownPaymentDollars(
          downPayment: provider.downPayment,
          price: provider.price,
          loanAmount: provider.loanAmount,
        );
        expect(resolvedDollars, closeTo(50.0, 0.01));
      },
    );

    test('L/A > Price does not create a negative down payment', () {
      provider.setPrice(value: 300000);
      provider.setLoanAmount(value: 400000);

      expect(provider.downPayment, isNull);
    });

    test('L/A (400k) + flat DnPmt (100k) auto-fills Price 500k', () {
      provider.setLoanAmount(value: 400000);
      provider.setDownPayment(value: 100000);

      expect(provider.price, closeTo(500000, 0.01));
      expect(provider.downPaymentPercentage, closeTo(20.0, 0.01));
    });

    test('L/A (400k) + percent DnPmt (20%) auto-fills Price 500k', () {
      provider.setLoanAmount(value: 400000);
      provider.setDownPayment(value: 20);

      expect(provider.price, closeTo(500000, 0.01));
      expect(provider.downPaymentPercentage, closeTo(20.0, 0.01));
    });

    test('Percent DnPmt (20%) + L/A (400k) auto-fills Price 500k', () {
      provider.setDownPayment(value: 20);
      provider.setLoanAmount(value: 400000);

      expect(provider.price, closeTo(500000, 0.01));
      expect(provider.downPaymentPercentage, closeTo(20.0, 0.01));
    });

    test('TVM-solved L/A with Price set auto-fills Down Payment', () {
      provider.setPrice(value: 500000);
      provider.setInterestRate(value: 6.5);
      provider.setTermYears(value: 30);
      provider.setPayment(value: 2528.27);

      expect(provider.loanAmount, isNotNull);
      expect(provider.loanAmount!, closeTo(400000, 5));
      expect(provider.downPayment, isNotNull);
      expect(provider.downPayment!, closeTo(100000, 5));
      expect(provider.downPaymentPercentage, closeTo(20.0, 0.05));
    });

    test('TVM-solved L/A with Down Payment % set auto-fills Price', () {
      provider.setDownPayment(value: 20);
      provider.setInterestRate(value: 6.5);
      provider.setTermYears(value: 30);
      provider.setPayment(value: 2528.27);

      expect(provider.loanAmount, isNotNull);
      expect(provider.loanAmount!, closeTo(400000, 5));
      expect(provider.price, isNotNull);
      expect(provider.price!, closeTo(500000, 10));
    });

    test(
      'Explicit clearPrice and clearDownPayment stay null and do not re-fill',
      () {
        provider.setPrice(value: 500000);
        provider.setLoanAmount(value: 400000);
        expect(provider.downPayment, closeTo(100000, 0.01));

        provider.clearDownPayment();
        expect(provider.downPayment, isNull);

        provider.setDownPayment(value: 100000);
        provider.clearPrice();
        expect(provider.price, isNull);
      },
    );

    test(
      'applyLoanProgram keeps original Price and Down Payment on financed UFMIP',
      () {
        provider.setPrice(value: 400000);
        provider.setDownPayment(value: 14000);
        provider.setTermYears(value: 30);
        provider.setInterestRate(value: 6.5);
        provider.applyLoanProgram(
          DefaultLoanPrograms.programs.firstWhere((e) => e.id == 'fha_30'),
        );

        expect(provider.loanAmount, closeTo(392755, 0.01));
        expect(provider.price, 400000);
        expect(provider.downPayment, 14000);
      },
    );
  });

  group('ModernCalculator chip auto-fill UI', () {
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

    Widget buildModern() {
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

    testWidgets('Setting Price then L/A updates DnPmt chip automatically', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(buildModern());
      await tester.pumpAndSettle();

      displayNotifier.setDisplayValue('500000');
      await tester.pump();
      await tester.tap(find.text('Price'));
      await tester.pump(const Duration(milliseconds: 500));

      displayNotifier.setDisplayValue('400000');
      await tester.pump();
      await tester.tap(find.text('L/A'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(calcProvider.downPayment, closeTo(100000, 0.01));
      expect(find.text('\$100K'), findsOneWidget);
      expect(find.text('20.00%'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets(
      'Setting L/A then DnPmt % updates Price and DnPmt dollar chips',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(buildModern());
        await tester.pumpAndSettle();

        displayNotifier.setDisplayValue('400000');
        await tester.pump();
        await tester.tap(find.text('L/A'));
        await tester.pump(const Duration(milliseconds: 500));

        displayNotifier.setDisplayValue('20');
        await tester.pump();
        await tester.tap(find.text('DnPmt'));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();

        expect(calcProvider.price, closeTo(500000, 0.01));
        expect(find.text('\$500K'), findsOneWidget);
        expect(find.text('\$100K'), findsOneWidget);
        expect(find.text('20.00%'), findsOneWidget);
        await tester.pump(const Duration(seconds: 2));
      },
    );
  });

  group('Classic CalculatorScreen + AnimatedDisplay chip auto-fill UI', () {
    late CalculatorProvider calcProvider;
    late CalculatorDisplayNotifier displayNotifier;
    late LayoutPreferenceProvider layoutPref;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'calculator_layout': 'classic',
      });
      final store = PreferenceStore();
      await store.load();
      layoutPref = LayoutPreferenceProvider(preferenceStore: store);
      await layoutPref.load();
      calcProvider = _buildCalculatorProvider();
      displayNotifier = CalculatorDisplayNotifier();
    });

    tearDown(() {
      calcProvider.dispose();
      displayNotifier.dispose();
      layoutPref.dispose();
    });

    Widget buildClassic() {
      return MultiProvider(
        providers: [
          ChangeNotifierProvider<CalculatorProvider>.value(value: calcProvider),
          ChangeNotifierProvider<CalculatorDisplayNotifier>.value(
            value: displayNotifier,
          ),
          ChangeNotifierProvider<LayoutPreferenceProvider>.value(
            value: layoutPref,
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: CalculatorScreen())),
      );
    }

    testWidgets(
      'Price + L/A shows auto-filled DnPmt in AnimatedDisplay without overflow at 360x640',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(buildClassic());
        await tester.pumpAndSettle();

        displayNotifier.setDisplayValue('500000');
        await tester.pump();
        await tester.tap(find.bySemanticsLabel('Price').first);
        await tester.pump(const Duration(milliseconds: 500));

        displayNotifier.setDisplayValue('400000');
        await tester.pump();
        await tester.tap(find.bySemanticsLabel('L/A').first);
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();

        // Populate all escrow/MI fields too to verify no RenderFlex overflow at 360px
        calcProvider.setPropertyTax(value: 6000);
        calcProvider.setHomeInsurance(value: 1500);
        calcProvider.setMortgageInsurance(value: 1200);
        calcProvider.setMonthlyExpenses(value: 250);
        await tester.pumpAndSettle();

        final displayFinder = find.byKey(const ValueKey('display'));
        expect(displayFinder, findsOneWidget);
        expect(
          find.descendant(of: displayFinder, matching: find.text('\$500K')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: displayFinder,
            matching: find.text('\$100K (20%)'),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(seconds: 2));
      },
    );
  });
}
