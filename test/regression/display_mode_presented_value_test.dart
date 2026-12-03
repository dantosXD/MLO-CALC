import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loan_ranger/src/core/di/service_locator.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/calculator_display_provider.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/calculator_provider.dart';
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

  group('Payment display mode updates presentedValue and display amount', () {
    test(
      'cycling P&I -> I/O -> PITI -> P&I and reverse updates presentedValue at every step',
      () {
        final calc = _buildCalculatorProvider();
        addTearDown(calc.dispose);

        calc.setLoanAmount(value: 400000);
        calc.setInterestRate(value: 6.0);
        calc.setTermYears(value: 30);
        calc.setPropertyTax(value: 4800); // $400/mo
        calc.setHomeInsurance(value: 1200); // $100/mo

        // Starts on P&I ($2,398.20)
        expect(calc.displayMode, PaymentDisplayMode.standardPI);
        final pi = calc.payment!;
        expect(pi, closeTo(2398.20, 0.01));
        expect(calc.loanQuoteController.presentedValue, closeTo(2398.20, 0.01));

        // Forward: P&I -> I/O ($2,000.00)
        calc.cycleDisplayMode();
        expect(calc.displayMode, PaymentDisplayMode.interestOnly);
        expect(calc.loanQuoteController.presentedValue, closeTo(2000.00, 0.01));

        // Forward: I/O -> PITI ($2,398.20 + $500.00 = $2,898.20)
        calc.cycleDisplayMode();
        expect(calc.displayMode, PaymentDisplayMode.piti);
        expect(calc.pitiPayment, closeTo(2898.20, 0.01));
        expect(calc.loanQuoteController.presentedValue, closeTo(2898.20, 0.01));

        // Forward: PITI -> P&I ($2,398.20)
        calc.cycleDisplayMode();
        expect(calc.displayMode, PaymentDisplayMode.standardPI);
        expect(calc.loanQuoteController.presentedValue, closeTo(2398.20, 0.01));

        // Reverse: P&I -> PITI ($2,898.20)
        calc.cycleDisplayMode(reverse: true);
        expect(calc.displayMode, PaymentDisplayMode.piti);
        expect(calc.loanQuoteController.presentedValue, closeTo(2898.20, 0.01));

        // Reverse: PITI -> I/O ($2,000.00)
        calc.cycleDisplayMode(reverse: true);
        expect(calc.displayMode, PaymentDisplayMode.interestOnly);
        expect(calc.loanQuoteController.presentedValue, closeTo(2000.00, 0.01));

        // Reverse: I/O -> P&I ($2,398.20)
        calc.cycleDisplayMode(reverse: true);
        expect(calc.displayMode, PaymentDisplayMode.standardPI);
        expect(calc.loanQuoteController.presentedValue, closeTo(2398.20, 0.01));
      },
    );

    testWidgets(
      'tapping and swiping display mode in ModernCalculator updates displayValue for P&I, I/O, and PITI',
      (tester) async {
        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final calc = _buildCalculatorProvider();
        final display = CalculatorDisplayNotifier();
        addTearDown(calc.dispose);
        addTearDown(display.dispose);

        calc.setLoanAmount(value: 400000);
        calc.setInterestRate(value: 6.0);
        calc.setTermYears(value: 30);
        calc.setPropertyTax(value: 4800);
        calc.setHomeInsurance(value: 1200);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<CalculatorProvider>.value(value: calc),
              ChangeNotifierProvider<CalculatorDisplayNotifier>.value(
                value: display,
              ),
            ],
            child: const MaterialApp(home: Scaffold(body: ModernCalculator())),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('MONTHLY P&I'), findsOneWidget);
        expect(double.parse(display.displayValue), closeTo(2398.20, 0.01));

        // Tap badge: MONTHLY P&I -> INTEREST ONLY
        await tester.tap(find.text('MONTHLY P&I'));
        await tester.pumpAndSettle();
        expect(find.text('INTEREST ONLY'), findsOneWidget);
        expect(double.parse(display.displayValue), closeTo(2000.00, 0.01));

        // Tap badge: INTEREST ONLY -> MONTHLY PITI
        await tester.tap(find.text('INTEREST ONLY'));
        await tester.pumpAndSettle();
        expect(find.text('MONTHLY PITI'), findsOneWidget);
        expect(double.parse(display.displayValue), closeTo(2898.20, 0.01));

        // Tap badge: MONTHLY PITI -> MONTHLY P&I
        await tester.tap(find.text('MONTHLY PITI'));
        await tester.pumpAndSettle();
        expect(find.text('MONTHLY P&I'), findsOneWidget);
        expect(double.parse(display.displayValue), closeTo(2398.20, 0.01));

        // Reverse swipe down: MONTHLY P&I -> MONTHLY PITI
        await tester.fling(
          find.text('MONTHLY P&I'),
          const Offset(0, 300),
          1000,
        );
        await tester.pumpAndSettle();
        expect(find.text('MONTHLY PITI'), findsOneWidget);
        expect(double.parse(display.displayValue), closeTo(2898.20, 0.01));

        await tester.pump(const Duration(seconds: 1));
      },
    );
  });
}
