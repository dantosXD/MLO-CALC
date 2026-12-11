import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loan_ranger/src/core/di/service_locator.dart';
import 'package:loan_ranger/src/core/models/calculation_history.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/calculator_provider.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/amortization_service.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/core_calculation_service.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/persistence_service.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/qualification_service.dart';
import 'package:loan_ranger/src/features/comparison/application/providers/comparison_provider.dart';
import 'package:loan_ranger/src/features/history/presentation/screens/history_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

CalculatorProvider buildCalculatorProvider() {
  return CalculatorProvider(
    coreCalculationService: serviceLocator<CoreCalculationService>(),
    amortizationService: serviceLocator<AmortizationService>(),
    qualificationService: serviceLocator<QualificationService>(),
    persistenceService: serviceLocator<CalculatorPersistenceService>(),
  );
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await configureDependencies();
  });

  testWidgets('renders the empty history state', (tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => buildCalculatorProvider()),
          ChangeNotifierProvider(create: (_) => ComparisonProvider()),
        ],
        child: const MaterialApp(home: Scaffold(body: HistoryScreen())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No history yet'), findsOneWidget);
    expect(find.text('Perform a calculation to see it here.'), findsOneWidget);
  });

  testWidgets(
    'copies individual output/input chips, formatted value, and full summary',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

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

      final calc = buildCalculatorProvider();
      calc.historyController.addQuoteEntry(
        type: CalculationEntryType.payment,
        loanAmount: 360000,
        interestRate: 6.625,
        termYears: 30,
        payment: 2305.12,
        price: 450000,
        downPayment: 20,
        propertyTax: 4800,
        notes: 'First home',
      );
      final entryId = calc.historyController.entries.single.id;

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<CalculatorProvider>.value(value: calc),
            ChangeNotifierProvider(create: (_) => ComparisonProvider()),
          ],
          child: const MaterialApp(home: Scaffold(body: HistoryScreen())),
        ),
      );
      await tester.pumpAndSettle();

      // Tap output Payment chip -> copies clean number & offers Formatted action
      await tester.tap(find.byKey(Key('history_copy_${entryId}_out_payment')));
      await tester.pumpAndSettle();
      expect(copiedText, '2305.12');
      expect(find.text('Copied Payment: 2305.12'), findsOneWidget);

      await tester.tap(find.text('Formatted'));
      await tester.pumpAndSettle();
      expect(copiedText, r'$2,305.12');

      // Tap Rate input chip -> preserves 3 decimals
      await tester.tap(
        find.byKey(Key('history_copy_${entryId}_in_interestRate')),
      );
      await tester.pumpAndSettle();
      expect(copiedText, '6.625');
      expect(find.text('Copied Rate: 6.625'), findsOneWidget);

      // Tap Loan Amount & Down Payment input chips
      await tester.tap(
        find.byKey(Key('history_copy_${entryId}_in_loanAmount')),
      );
      await tester.pumpAndSettle();
      expect(copiedText, '360000');

      await tester.tap(
        find.byKey(Key('history_copy_${entryId}_in_downPayment')),
      );
      await tester.pumpAndSettle();
      expect(copiedText, '90000');

      // Tap Copy all values icon
      await tester.tap(find.byTooltip('Copy all values'));
      await tester.pumpAndSettle();
      expect(copiedText, contains('Monthly Payment Calculation'));
      expect(copiedText, contains(r'- Payment: $2,305.12/mo'));
      expect(copiedText, contains(r'- Loan Amount: $360,000'));
      expect(copiedText, contains('Notes: First home'));

      // Unmount and dispose provider cleanly so debounce/SnackBar timers clear
      await tester.pumpWidget(const SizedBox());
      calc.dispose();
      await tester.pump(const Duration(seconds: 4));
    },
  );

  testWidgets(
    'selection mode toggles comparison selection instead of copying chips',
    (tester) async {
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

      final calc = buildCalculatorProvider();
      final comparison = ComparisonProvider();

      calc.historyController.addQuoteEntry(
        type: CalculationEntryType.payment,
        loanAmount: 300000,
        interestRate: 6.0,
        termYears: 30,
        payment: 1798.65,
      );
      calc.historyController.addQuoteEntry(
        type: CalculationEntryType.payment,
        loanAmount: 400000,
        interestRate: 6.5,
        termYears: 30,
        payment: 2528.27,
      );
      final firstId = calc.historyController.entries.first.id;

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<CalculatorProvider>.value(value: calc),
            ChangeNotifierProvider<ComparisonProvider>.value(value: comparison),
          ],
          child: const MaterialApp(home: Scaffold(body: HistoryScreen())),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Compare calculations'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(Key('history_copy_${firstId}_out_payment')));
      await tester.pump();

      expect(copiedText, isNull);
      expect(comparison.selectionCount, 1);
      expect(comparison.isSelected(firstId), isTrue);

      await tester.pumpWidget(const SizedBox());
      calc.dispose();
      comparison.dispose();
      await tester.pump(const Duration(seconds: 1));
    },
  );

  testWidgets('search filters entries by secondary input values', (
    tester,
  ) async {
    final calc = buildCalculatorProvider();
    calc.historyController.addQuoteEntry(
      type: CalculationEntryType.payment,
      loanAmount: 300000,
      interestRate: 6.0,
      termYears: 30,
      payment: 1798.65,
    );
    calc.historyController.addQuoteEntry(
      type: CalculationEntryType.payment,
      loanAmount: 360000,
      interestRate: 6.5,
      termYears: 30,
      payment: 2275.44,
      price: 450000,
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CalculatorProvider>.value(value: calc),
          ChangeNotifierProvider(create: (_) => ComparisonProvider()),
        ],
        child: const MaterialApp(home: Scaffold(body: HistoryScreen())),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '450000');
    await tester.pumpAndSettle();

    expect(
      find.textContaining(r'$360,000', findRichText: true),
      findsOneWidget,
    );
    expect(find.textContaining(r'$300,000', findRichText: true), findsNothing);

    await tester.pumpWidget(const SizedBox());
    calc.dispose();
    await tester.pump(const Duration(seconds: 1));
  });
}
