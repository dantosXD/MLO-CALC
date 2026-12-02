import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loan_ranger/main.dart';
import 'package:loan_ranger/src/core/bootstrap/app_bootstrap_gate.dart';
import 'package:loan_ranger/src/core/di/service_locator.dart';
import 'package:loan_ranger/src/core/navigation/app_router.dart';
import 'package:loan_ranger/src/features/buydown/presentation/screens/buydown_screen.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/calculator_provider.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/layout_preference_provider.dart';
import 'package:loan_ranger/src/features/calculator/domain/models/escrow_unit.dart';
import 'package:loan_ranger/src/features/second_lien/presentation/screens/second_lien_screen.dart';
import 'package:loan_ranger/src/features/share/domain/models/shared_calculator_link.dart';
import 'package:loan_ranger/src/features/share/domain/services/calculator_link_codec.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await serviceLocator.reset();
    await configureDependencies();
    final router = serviceLocator<AppRouter>();
    router.selectPrimaryFeature('calculator');
    router.consumePendingSharedPayload();
    router.consumePendingAnalysisBalloonYears();
  });

  Widget createAppWithInitialUri(Uri uri) {
    return MultiProvider(
      providers: buildAppProviders(),
      child: Consumer<AppRouter>(
        builder: (context, router, _) {
          return MaterialApp(
            navigatorKey: router.navigatorKey,
            home: AppBootstrapGate(
              initialUri: uri,
              runInTests: true,
              child: const MainNavigator(),
            ),
          );
        },
      ),
    );
  }

  Future<void> pumpBootstrappedApp(WidgetTester tester, Uri uri) async {
    await tester.pumpWidget(createAppWithInitialUri(uri));
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      if (find.byType(MainNavigator).evaluate().isNotEmpty) {
        break;
      }
    }
    expect(find.byType(MainNavigator), findsOneWidget);
    // Allow post-frame callbacks, pushed secondary routes, and snackbars to finish animating.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets(
    'launches shared main calculator link with exact setup, layout, escrow units, and ignores receiver defaults',
    (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      // Receiver has MLO defaults configured; shared link intentionally omits price/downPayment.
      SharedPreferences.setMockInitialValues(<String, Object>{
        'calculator_layout': 'classic',
        'mlo_default_rate': 8.25,
        'mlo_default_term': 15.0,
        'mlo_default_down_pct': 25.0,
      });

      const sharedSetup = MainCalculatorSetupData(
        loanAmount: 425000,
        interestRate: 6.125,
        termYears: 30,
        propertyTax: 4800,
        homeInsurance: 1500,
        mortgageInsurance: 1800,
        displayMode: PaymentDisplayMode.piti,
        layout: CalculatorLayout.modern,
        escrowUnits: EscrowUnitPreferences.fromPeriods(
          tax: EscrowPeriod.monthly,
          insurance: EscrowPeriod.annual,
          pmi: EscrowPeriod.monthly,
          hoa: EscrowPeriod.monthly,
        ),
      );

      final uri = CalculatorLinkCodec.encode(
        SharedCalculatorPayload(
          kind: SharedCalculatorKind.calculator,
          data: sharedSetup.toCompactJson(),
        ),
      );

      await pumpBootstrappedApp(tester, uri);

      final navContext = tester.element(find.byType(MainNavigator));
      final calc = navContext.read<CalculatorProvider>();
      final layout = navContext.read<LayoutPreferenceProvider>();

      expect(calc.loanAmount, 425000);
      expect(calc.interestRate, 6.125);
      expect(calc.termYears, 30);
      expect(calc.price, isNull);
      expect(calc.downPayment, isNull);
      expect(layout.layout, CalculatorLayout.modern);

      // Monthly tax ($4,800 / 12 = $400) & monthly PMI ($1,800 / 12 = $150) rendered in Modern UI.
      expect(find.text(r'$400.00'), findsOneWidget);
      expect(find.text(r'$150.00'), findsOneWidget);
      expect(
        find.text('Loaded shared Mortgage Calculator setup'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'launches shared buydown link directly to BuydownScreen with values',
    (tester) async {
      tester.view.physicalSize = const Size(900, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final uri = CalculatorLinkCodec.encode(
        const SharedCalculatorPayload(
          kind: SharedCalculatorKind.buydown,
          data: {'loan': '400000', 'rate': '7', 'term': '30', 'type': 'twoOne'},
        ),
      );

      await pumpBootstrappedApp(tester, uri);

      expect(find.byType(BuydownScreen), findsOneWidget);
      expect(
        find.textContaining('Seller/builder credit needed: \$9,3'),
        findsOneWidget,
      );
    },
  );

  testWidgets('launches shared second_lien link directly onto HELOC tab', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final uri = CalculatorLinkCodec.encode(
      const SharedCalculatorPayload(
        kind: SharedCalculatorKind.secondLien,
        data: {
          'tab': 1,
          'hl_value': '600000',
          'hl_first': '350000',
          'hl_cltv': '85',
          'hl_draw': '100000',
          'hl_rate': '8',
          'hl_repay': '20',
        },
      ),
    );

    await pumpBootstrappedApp(tester, uri);

    expect(find.byType(SecondLienScreen), findsOneWidget);
    expect(find.text('Max line: \$160,000.00'), findsOneWidget);
  });

  testWidgets(
    'tapping link icon on BuydownScreen copies valid decodable link',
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

      await tester.pumpWidget(const MaterialApp(home: BuydownScreen()));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('buydown_loan')), '500000');
      await tester.enterText(find.byKey(const Key('buydown_rate')), '6.5');
      await tester.enterText(find.byKey(const Key('buydown_term')), '30');
      await tester.tap(find.text('3-2-1'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('share_calculator_link_button')));
      await tester.pumpAndSettle();

      expect(copiedText, isNotNull);
      final parsed = CalculatorLinkCodec.parseUri(Uri.parse(copiedText!));
      expect(parsed, isNotNull);
      expect(parsed!.kind, SharedCalculatorKind.buydown);
      expect(parsed.data['loan'], '500000');
      expect(parsed.data['rate'], '6.5');
      expect(parsed.data['term'], '30');
      expect(parsed.data['type'], 'threeTwoOne');
      expect(find.text('Temporary Buydown link copied'), findsOneWidget);
    },
  );
}
