import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:loan_ranger/src/core/di/service_locator.dart';
import 'package:loan_ranger/src/core/models/qualifying_ratio.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/calculator_provider.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/layout_preference_provider.dart';
import 'package:loan_ranger/src/features/calculator/domain/models/closing_costs.dart';
import 'package:loan_ranger/src/features/calculator/domain/models/escrow_unit.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/amortization_service.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/core_calculation_service.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/persistence_service.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/qualification_service.dart';
import 'package:loan_ranger/src/features/share/domain/models/shared_calculator_link.dart';
import 'package:loan_ranger/src/features/share/domain/services/calculator_link_codec.dart';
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

  group('CalculatorLinkCodec', () {
    test('defaults base URL to CapRover deployment domain', () {
      final uri = CalculatorLinkCodec.encode(
        const SharedCalculatorPayload(
          kind: SharedCalculatorKind.buydown,
          data: {
            'loan': '400000',
            'rate': '6.5',
            'term': '30',
            'type': 'twoOne',
          },
        ),
      );

      expect(uri.scheme, 'https');
      expect(uri.host, 'mlotools.sustainablegrowthlabs.com');
      expect(uri.queryParameters['c'], 'buydown');
      expect(uri.queryParameters['s'], isNotEmpty);
    });

    test('round-trips full MainCalculatorSetupData across all fields', () {
      const customRatio = QualifyingRatio(
        id: 'custom_fha_plus',
        name: 'FHA Flex',
        housingRatio: 35,
        debtRatio: 49.5,
        isBuiltIn: false,
      );
      const escrowUnits = EscrowUnitPreferences.fromPeriods(
        tax: EscrowPeriod.monthly,
        insurance: EscrowPeriod.annual,
        pmi: EscrowPeriod.monthly,
        hoa: EscrowPeriod.annual,
      );
      const closingCosts = ClosingCosts(
        originationFee: 1500,
        appraisalFee: 650,
        titleInsuranceLender: 1200,
        initialEscrow: 2400,
      );

      const setup = MainCalculatorSetupData(
        price: 550000,
        downPayment: 20,
        loanAmount: 440000,
        interestRate: 6.375,
        termYears: 30,
        payment: 2745.03,
        propertyTax: 6600,
        homeInsurance: 1800,
        mortgageInsurance: 0,
        monthlyExpenses: 180,
        isInterestOnly: false,
        displayMode: PaymentDisplayMode.piti,
        closingCosts: closingCosts,
        presentedValue: 3595.03,
        annualIncome: 145000,
        monthlyDebt: 650,
        qualRatio1: customRatio,
        qualRatio2: QualifyingRatio(
          id: 'fha',
          name: 'FHA',
          housingRatio: 31,
          debtRatio: 43,
          isBuiltIn: true,
        ),
        layout: CalculatorLayout.modern,
        escrowUnits: escrowUnits,
        balloonYears: 7,
      );

      final uri = CalculatorLinkCodec.encode(
        SharedCalculatorPayload(
          kind: SharedCalculatorKind.analysis,
          data: setup.toCompactJson(),
        ),
      );

      final parsed = CalculatorLinkCodec.parseUri(uri);
      expect(parsed, isNotNull);
      expect(parsed!.kind, SharedCalculatorKind.analysis);

      final restored = parsed.mainSetup;
      expect(restored.price, 550000);
      expect(restored.downPayment, 20);
      expect(restored.loanAmount, 440000);
      expect(restored.interestRate, 6.375);
      expect(restored.termYears, 30);
      expect(restored.payment, 2745.03);
      expect(restored.propertyTax, 6600);
      expect(restored.homeInsurance, 1800);
      expect(restored.monthlyExpenses, 180);
      expect(restored.displayMode, PaymentDisplayMode.piti);
      expect(restored.closingCosts.originationFee, 1500);
      expect(restored.closingCosts.appraisalFee, 650);
      expect(restored.closingCosts.titleInsuranceLender, 1200);
      expect(restored.closingCosts.initialEscrow, 2400);
      expect(restored.annualIncome, 145000);
      expect(restored.monthlyDebt, 650);
      expect(restored.qualRatio1?.id, 'custom_fha_plus');
      expect(restored.qualRatio1?.housingRatio, 35);
      expect(restored.qualRatio1?.debtRatio, 49.5);
      expect(restored.qualRatio2?.id, 'fha');
      expect(restored.layout, CalculatorLayout.modern);
      expect(restored.escrowUnits, escrowUnits);
      expect(restored.balloonYears, 7);
    });

    test('round-trips all 11 SharedCalculatorKind values', () {
      for (final kind in SharedCalculatorKind.values) {
        final payload = SharedCalculatorPayload(
          kind: kind,
          data: {'sampleKey': kind.id, 'num': 42.5},
        );
        final uri = CalculatorLinkCodec.encode(payload);
        final parsed = CalculatorLinkCodec.parseUri(uri);
        expect(parsed, isNotNull, reason: 'Failed for ${kind.id}');
        expect(parsed!.kind, kind);
        expect(parsed.data['sampleKey'], kind.id);
        expect(parsed.data['num'], 42.5);
      }
    });

    test('supports fragment query fallback and kind-only links', () {
      final direct = CalculatorLinkCodec.encode(
        const SharedCalculatorPayload(
          kind: SharedCalculatorKind.refinance,
          data: {'balance': '380000', 'new_rate': '5.75'},
        ),
      );
      final s = direct.queryParameters['s']!;

      final hashRouteUri = Uri.parse(
        'https://mlotools.sustainablegrowthlabs.com/#/?c=refinance&s=$s',
      );
      final parsedHashRoute = CalculatorLinkCodec.parseUri(hashRouteUri);
      expect(parsedHashRoute?.kind, SharedCalculatorKind.refinance);
      expect(parsedHashRoute?.data['balance'], '380000');

      final hashDirectUri = Uri.parse(
        'https://mlotools.sustainablegrowthlabs.com/#c=refinance&s=$s',
      );
      final parsedHashDirect = CalculatorLinkCodec.parseUri(hashDirectUri);
      expect(parsedHashDirect?.kind, SharedCalculatorKind.refinance);

      final kindOnlyUri = Uri.parse(
        'https://mlotools.sustainablegrowthlabs.com/?c=buydown',
      );
      final parsedKindOnly = CalculatorLinkCodec.parseUri(kindOnlyUri);
      expect(parsedKindOnly?.kind, SharedCalculatorKind.buydown);
      expect(parsedKindOnly?.hasData, isFalse);
    });

    test('rejects malformed, wrong-version, and oversized payloads', () {
      expect(
        CalculatorLinkCodec.parseUri(
          Uri.parse('https://mlotools.sustainablegrowthlabs.com/?s=!!!bad!!!'),
        ),
        isNull,
      );

      final wrongVersion = base64Url
          .encode(utf8.encode(jsonEncode({'v': 99, 'c': 'buydown', 'd': {}})))
          .replaceAll('=', '');
      expect(
        CalculatorLinkCodec.parseUri(
          Uri.parse(
            'https://mlotools.sustainablegrowthlabs.com/?s=$wrongVersion',
          ),
        ),
        isNull,
      );

      final oversized = 'a' * (CalculatorLinkCodec.maxEncodedLength + 1);
      expect(
        CalculatorLinkCodec.parseUri(
          Uri.parse('https://mlotools.sustainablegrowthlabs.com/?s=$oversized'),
        ),
        isNull,
      );
    });

    test('sanitizes non-finite numbers and invalid ratios', () {
      final setup = MainCalculatorSetupData.fromCompactJson(<String, dynamic>{
        'la': double.nan,
        'r': double.infinity,
        't': 30,
        'q1': {'id': 'bad', 'name': 'Bad', 'h': -5, 'd': 0},
      });
      expect(setup.loanAmount, isNull);
      expect(setup.interestRate, isNull);
      expect(setup.termYears, 30);
      expect(setup.qualRatio1, isNull);
    });
  });

  group('CalculatorProvider.applySharedSetup', () {
    test(
      'replaces receiver state, auto-solves payment when omitted, and preserves history',
      () {
        final calc = _buildCalculatorProvider();
        addTearDown(calc.dispose);

        // Simulate existing receiver session state + history entry.
        calc.setPrice(value: 900000);
        calc.setDownPayment(value: 10);
        calc.setInterestRate(value: 8.5);
        calc.setTermYears(value: 15);
        calc.setAnnualIncome(value: 300000);
        calc.setMonthlyDebt(value: 2500);
        final priorHistoryCount = calc.history.entries.length;
        expect(priorHistoryCount, greaterThan(0));

        const sharedSetup = MainCalculatorSetupData(
          loanAmount: 400000,
          interestRate: 6.0,
          termYears: 30,
          propertyTax: 4800,
          homeInsurance: 1200,
          displayMode: PaymentDisplayMode.piti,
        );

        calc.applySharedSetup(sharedSetup);

        // Shared setup fields applied; stale receiver price/downPayment/income/debt cleared.
        expect(calc.loanAmount, 400000);
        expect(calc.interestRate, 6.0);
        expect(calc.termYears, 30);
        expect(calc.propertyTax, 4800);
        expect(calc.homeInsurance, 1200);
        expect(calc.price, isNull);
        expect(calc.downPayment, isNull);
        expect(calc.annualIncome, isNull);
        expect(calc.monthlyDebt, isNull);
        expect(calc.displayMode, PaymentDisplayMode.piti);
        // Payment auto-computed from shared loan/rate/term without polluting history.
        expect(calc.payment, closeTo(2398.20, 0.02));
        expect(calc.history.entries.length, priorHistoryCount);
      },
    );
  });
}
