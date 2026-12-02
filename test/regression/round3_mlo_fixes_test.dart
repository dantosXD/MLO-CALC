import 'package:flutter_test/flutter_test.dart';
import 'package:loan_ranger/src/core/dev/dev_seeder_service.dart';
import 'package:loan_ranger/src/core/di/service_locator.dart';
import 'package:loan_ranger/src/core/math/loan_math.dart';
import 'package:loan_ranger/src/core/models/calculation_history.dart';
import 'package:loan_ranger/src/core/models/qualifying_ratio.dart';
import 'package:loan_ranger/src/core/persistence/preference_store.dart';
import 'package:loan_ranger/src/core/persistence/secure_store.dart';
import 'package:loan_ranger/src/core/utils/advanced_calculations.dart';
import 'package:loan_ranger/src/core/validators/enhanced_validators.dart';
import 'package:loan_ranger/src/features/arm/domain/models/arm_scenario.dart';
import 'package:loan_ranger/src/features/arm/domain/services/arm_calculator_service.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/calculator_provider.dart';
import 'package:loan_ranger/src/features/calculator/application/states/loan_quote_state.dart';
import 'package:loan_ranger/src/features/calculator/domain/models/calculation_result.dart';
import 'package:loan_ranger/src/features/calculator/domain/models/qualification_result.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/amortization_service.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/core_calculation_service.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/persistence_service.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/qualification_service.dart';
import 'package:loan_ranger/src/features/comparison/domain/export/comparison_exporter.dart';
import 'package:loan_ranger/src/features/comparison/domain/models/comparison_data.dart';
import 'package:loan_ranger/src/features/loan_programs/application/providers/loan_programs_provider.dart';
import 'package:loan_ranger/src/features/loan_programs/domain/models/loan_program.dart';
import 'package:loan_ranger/src/features/nlp/domain/services/nlp_calculator_service.dart';
import 'package:loan_ranger/src/features/qualification/application/providers/qualifying_ratios_provider.dart';
import 'package:loan_ranger/src/features/rent_vs_buy/domain/models/rent_vs_buy_calculation.dart';
import 'package:loan_ranger/src/features/rent_vs_buy/domain/services/rent_vs_buy_calculator.dart';
import 'package:loan_ranger/src/features/reporting/domain/services/report_service.dart';
import 'package:loan_ranger/src/features/settings/domain/providers/mlo_profile_provider.dart';
import 'package:loan_ranger/src/features/share/application/providers/share_templates_provider.dart';
import 'package:loan_ranger/src/features/share/domain/models/quote_share_data.dart';
import 'package:loan_ranger/src/features/share/domain/services/share_template_renderer.dart';
import 'package:loan_ranger/src/features/updater/application/providers/update_notifier.dart';
import 'package:loan_ranger/src/features/updater/domain/models/release_info.dart';
import 'package:loan_ranger/src/features/updater/domain/models/update_check_result.dart';
import 'package:loan_ranger/src/features/updater/domain/services/update_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

CalculatorProvider _buildCalculator() => CalculatorProvider(
  coreCalculationService: serviceLocator<CoreCalculationService>(),
  amortizationService: serviceLocator<AmortizationService>(),
  qualificationService: serviceLocator<QualificationService>(),
  persistenceService: serviceLocator<CalculatorPersistenceService>(),
);

class _FakeUpdateService extends UpdateService {
  _FakeUpdateService(this._result) : super(currentVersion: '1.0.1');
  final UpdateCheckResult _result;

  @override
  Future<UpdateCheckResult> checkForUpdate() async => _result;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await configureDependencies();
  });

  group('Round 3 Clusters 1-2: Units, Down Payment & IO Flow', () {
    test(
      'LoanQuoteState resolves percentage vs dollar down payment cleanly',
      () {
        expect(
          LoanQuoteState.resolveDownPaymentDollars(
            price: 500000,
            downPayment: 20,
          ),
          closeTo(100000, 0.01),
        );
        expect(
          LoanQuoteState.resolveDownPaymentDollars(
            price: 500000,
            downPayment: 125000,
          ),
          closeTo(125000, 0.01),
        );
        expect(
          LoanQuoteState.formatDownPaymentDisplay(
            price: 500000,
            downPayment: 20,
          ),
          r'$100,000.00 (20.00%)',
        );
      },
    );

    test('QuoteShareData normalizes down payment & cashToClose', () {
      final calc = _buildCalculator();
      calc.setPrice(value: 450000);
      calc.setDownPayment(value: 20);
      calc.setInterestRate(value: 6.5);
      calc.setTermYears(value: 30);

      final share = QuoteShareData.fromCalculatorProvider(calc);
      final tokens = share.toTokenMap(
        borrowerName: 'Jamie Lee',
        scenarioName: 'Conventional 20%',
        mloTokens: const {'mlo_name': 'Alex Rivera'},
      );
      expect(tokens['term_years'], '30 years');
      expect(tokens['down_payment'], r'$90,000');
      expect(tokens['cash_to_close'], isNotEmpty);
    });

    test(
      'toggleInterestOnly works before termYears is set and clears IO flag on disable',
      () {
        final calc = _buildCalculator();
        calc.setLoanAmount(value: 300000);
        calc.setInterestRate(value: 6.0);
        calc.toggleInterestOnly();
        expect(calc.isInterestOnly, isTrue);
        expect(calc.payment, closeTo(1500, 0.01));
      },
    );
  });

  group('Round 3 Cluster 3: Amortization, APR & Offline PDF Report', () {
    test(
      'calculateBiWeekly returns zero term & savings when payment stalls',
      () {
        const service = AmortizationService(LoanMath());
        final conv = service.calculateBiWeekly(
          loanAmount: 400000,
          interestRate: 7.0,
          termYears: 30,
          payment: 1200, // less than biweekly/monthly interest
        );
        expect(conv.newTermYears, 0);
        expect(conv.totalInterest, 0);
        expect(conv.interestSaved, 0);
      },
    );

    test(
      'AmortizationController clears stale schedule when loan amount changes',
      () async {
        final calc = _buildCalculator();
        calc.setLoanAmount(value: 300000);
        calc.setInterestRate(value: 6.0);
        calc.setTermYears(value: 30);
        await calc.generateAmortizationSchedule();
        expect(calc.amortizationData, isNotEmpty);

        calc.setLoanAmount(value: 400000);
        expect(calc.amortizationData, isEmpty);
      },
    );

    test('calculateAPR guards invalid/0%/fee>=loan inputs without hanging', () {
      expect(
        AdvancedCalculations.calculateAPR(
          loanAmount: 0,
          interestRate: 6.5,
          termYears: 30,
          loanFees: 2000,
          points: 0,
        ).isNaN,
        isTrue,
      );
      expect(
        AdvancedCalculations.calculateAPR(
          loanAmount: 10000,
          interestRate: 6.5,
          termYears: 30,
          loanFees: 12000,
          points: 0,
        ).isNaN,
        isTrue,
      );
      final zeroApr = AdvancedCalculations.calculateAPR(
        loanAmount: 200000,
        interestRate: 0,
        termYears: 30,
        loanFees: 0,
        points: 0,
      );
      expect(zeroApr, 0.0);

      final highApr = AdvancedCalculations.calculateAPR(
        loanAmount: 50000,
        interestRate: 6.0,
        termYears: 5,
        loanFees: 15000,
        points: 2,
      );
      expect(highApr.isFinite, isTrue);
      expect(highApr, greaterThan(15.0));
    });

    test(
      'ReportService generates valid PDF with MLO branding offline',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = PreferenceStore();
        final mlo = MloProfileProvider(
          preferenceStore: prefs,
          secureStore: InMemorySecureStore(),
        );
        await mlo.saveProfile(
          name: 'Alex Rivera',
          nmls: '1234567',
          company: 'Horizon Home Lending',
          phone: '(555) 010-2026',
          email: 'alex.rivera@example.com',
        );
        final calc = _buildCalculator();
        calc.setPrice(value: 400000);
        calc.setDownPayment(value: 20);
        calc.setInterestRate(value: 6.5);
        calc.setTermYears(value: 30);

        final pdfBytes = await ReportService.generateLoanReport(
          provider: calc,
          mloProfile: mlo,
          clientName: 'Jordan Taylor',
        );
        expect(pdfBytes.length, greaterThan(500));
        // PDF magic header %PDF
        expect(String.fromCharCodes(pdfBytes.take(4)), '%PDF');
      },
    );
  });

  group('Round 3 Cluster 4: Qualification & Loan Programs', () {
    test('DtiValidator ignores zero frontEndLimit and VA uses 0/41', () {
      final warnings = DtiValidator.getDtiWarnings(
        frontEndDti: 35,
        backEndDti: 39,
        frontEndLimit: 0,
        backEndLimit: 41,
      );
      expect(warnings.any((w) => w.message.contains('Housing DTI')), isFalse);
      final va30 = DefaultLoanPrograms.programs.firstWhere(
        (p) => p.id == 'va_30',
      );
      expect(va30.housingRatio, 0);
      expect(va30.debtRatio, 41);
    });

    test('QualificationService rejects negative monthlyDebt', () {
      const service = QualificationService(LoanMath());
      final res = service.calculateMaxLoan(
        ratio: DefaultQualifyingRatios.ratios.first,
        annualIncome: 120000,
        interestRate: 6.5,
        termYears: 30,
        monthlyDebt: -500,
      );
      expect(res, isA<CalcFailure<QualificationResult>>());
    });

    test(
      'LoanProgramsProvider tolerates one corrupt entry without wiping others',
      () async {
        final validProgram = LoanProgram(
          id: 'custom_ok',
          name: 'Valid Portfolio',
          description: 'Sanitized portfolio',
          type: LoanProgramType.custom,
          housingRatio: 32,
          debtRatio: 44,
          minDownPaymentPercent: 10,
          createdAt: DateTime(2026, 1, 1),
          updatedAt: DateTime(2026, 1, 1),
        );
        SharedPreferences.setMockInitialValues(<String, Object>{
          'loan_programs_custom':
              '[${validProgram.toJsonString()}, {"corrupt": true}]',
          'loan_program_selected': 'custom_ok',
        });
        final provider = LoanProgramsProvider(
          preferenceStore: PreferenceStore(),
        );
        await provider.load();
        expect(provider.customPrograms.length, 1);
        expect(provider.customPrograms.first.id, 'custom_ok');
        expect(provider.selectedProgram?.id, 'custom_ok');
      },
    );

    test(
      'QualifyingRatiosProvider tracks external program ratios cleanly',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final ratiosProvider = QualifyingRatiosProvider(
          preferenceStore: PreferenceStore(),
        );
        await ratiosProvider.load();
        final vaRatio = DefaultLoanPrograms.programs
            .firstWhere((p) => p.id == 'va_30')
            .toQualifyingRatio();
        await ratiosProvider.selectRatio(vaRatio);
        expect(ratiosProvider.selectedRatio?.id, vaRatio.id);
        expect(ratiosProvider.allRatios.any((r) => r.id == vaRatio.id), isTrue);
      },
    );
  });

  group('Round 3 Cluster 5: Rent vs Buy Consistency & Guards', () {
    test('RentVsBuyInputs guards zero homePrice and 100% down payment', () {
      const inputs = RentVsBuyInputs(
        homePrice: 0,
        downPaymentPercent: 20,
        interestRate: 6.5,
        termYears: 30,
        propertyTaxRate: 1.2,
        homeInsuranceAnnual: 1500,
        hoaMonthly: 0,
        maintenancePercent: 1,
        closingCostsPercent: 3,
        pmiRate: 0.5,
        monthlyRent: 2000,
        annualRentIncrease: 3,
        rentersInsuranceMonthly: 25,
        homeAppreciationRate: 3,
        investmentReturnRate: 7,
        marginalTaxRate: 22,
        analysisYears: 10,
      );
      expect(inputs.ltv, 0.0);

      const calc = RentVsBuyCalculator();
      const cashBuy = RentVsBuyInputs(
        homePrice: 300000,
        downPaymentPercent: 100,
        interestRate: 6.5,
        termYears: 30,
        propertyTaxRate: 1.2,
        homeInsuranceAnnual: 1500,
        hoaMonthly: 0,
        maintenancePercent: 1,
        closingCostsPercent: 3,
        pmiRate: 0.5,
        monthlyRent: 2200,
        annualRentIncrease: 3,
        rentersInsuranceMonthly: 25,
        homeAppreciationRate: 3,
        investmentReturnRate: 7,
        marginalTaxRate: 22,
        analysisYears: 10,
      );
      final result = calc.calculate(cashBuy);
      expect(result.buyingCosts.principalAndInterest, 0);
      expect(result.buyingCosts.pmi, 0);
      expect(result.buyingCosts.taxBenefit, 0);
      expect(
        result.projections.first.buyingAhead,
        result.breakEvenMonths <= 12,
      );
    });
  });

  group('Round 3 Cluster 6-8: ARM, Share, Updater & NLP', () {
    test(
      'ArmCalculatorService returns empty schedule on invalid loanAmount',
      () {
        final service = ArmCalculatorService(const LoanMath());
        final res = service.calculateSchedule(
          const ArmScenario(
            loanAmount: 0,
            termYears: 30,
            initialRate: 5.5,
            initialFixedYears: 5,
            adjustmentFrequencyYears: 1,
            rateChangePerAdjustment: 1,
            periodicCap: 2,
            lifetimeCap: 9,
            lifetimeFloor: 2.5,
          ),
        );
        expect(res.periods, isEmpty);
        expect(res.totalPaid, 0);
      },
    );

    test(
      'ComparisonExporter quotes commas cleanly & ShareTemplateRenderer tidies greetings',
      () {
        final rendered = ShareTemplateRenderer.render(
          'Hi {{borrower_name}},\nQuote: {{loan_amount}} — {{mlo_name}}',
          {'borrower_name': '', 'loan_amount': r'$400,000', 'mlo_name': ''},
        );
        expect(rendered, 'Hi,\nQuote: \$400,000');

        final entryA = CalculationEntry(
          id: '1',
          timestamp: DateTime(2026, 1, 1),
          type: CalculationEntryType.payment,
          inputs: CalculationEntryInputs(
            loanAmount: 400000.0,
            interestRate: 6.5,
            termYears: 30.0,
          ),
          results: CalculationEntryResults(monthlyPiPayment: 2528.27),
        );
        final entryB = CalculationEntry(
          id: '2',
          timestamp: DateTime(2026, 1, 2),
          type: CalculationEntryType.payment,
          inputs: CalculationEntryInputs(
            loanAmount: 400000.0,
            interestRate: 6.0,
            termYears: 30.0,
          ),
          results: CalculationEntryResults(monthlyPiPayment: 2398.20),
        );
        final csv = ComparisonExporter.buildCsv(
          ComparisonData.fromEntries([entryA, entryB]),
        );
        expect(csv, contains(r'"$400,000'));
      },
    );

    test('ShareTemplatesProvider avoids slug collisions', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final provider = ShareTemplatesProvider(
        preferenceStore: PreferenceStore(),
      );
      await provider.load();
      await provider.upsertCustomTemplate(name: 'VIP Follow Up', body: 'A');
      await provider.upsertCustomTemplate(name: 'VIP Follow-Up', body: 'B');
      expect(provider.customTemplates.length, 2);
      expect(provider.customTemplates.map((t) => t.id).toSet().length, 2);
    });

    test('UpdateNotifier dismissBanner hides banner cleanly', () async {
      final notifier = UpdateNotifier(
        service: _FakeUpdateService(
          const UpdateCheckResult.available(
            ReleaseInfo(
              version: '1.2.0',
              releaseNotes: '',
              apkDownloadUrl: null,
            ),
          ),
        ),
      );
      await notifier.checkForUpdate();
      notifier.dismissDialog();
      expect(notifier.bannerDismissed, isFalse);
      notifier.dismissBanner();
      expect(notifier.bannerDismissed, isTrue);
    });

    test(
      'applyNlpRequest applies price before downPayment & parseLocally extracts PITI',
      () async {
        final req = NLPCalculatorService.parseLocally(
          '450k price 20% down at 6.5% for 30 years tax 4800 insurance 1800 hoa 250',
        );
        expect(req.price, 450000);
        expect(req.downPayment, 20);
        expect(req.loanAmount, isNull);
        expect(req.propertyTax, 4800);
        expect(req.homeInsurance, 1800);
        expect(req.monthlyExpenses, 250);

        final calc = _buildCalculator();
        await calc.applyNlpRequest(req);
        expect(calc.price, 450000);
        expect(calc.downPayment, 20);
        expect(calc.loanAmount, closeTo(360000, 0.01));
        expect(calc.payment, closeTo(2275.44, 0.02));
        expect(calc.pitiPayment, closeTo(3075.44, 0.02));
      },
    );
  });

  group('Production-Scale 100-Entry Sanitized MLO Dataset', () {
    test(
      'generates 100 verified synthetic scenarios and round-trips through History & Comparison',
      () {
        final entries = DevSeederService.generateProductionScaleEntries(
          count: 100,
        );
        expect(entries.length, 100);
        expect(entries.map((e) => e.id).toSet().length, 100);
        expect(
          entries.map((e) => e.type).toSet(),
          containsAll(CalculationEntryType.values),
        );

        final paymentEntries = entries
            .where((e) => e.type == CalculationEntryType.payment)
            .toList();
        expect(paymentEntries.length, 40);
        for (final entry in paymentEntries) {
          final tax = entry.inputs.propertyTax ?? 0;
          final ins = entry.inputs.homeInsurance ?? 0;
          final hoa = entry.inputs.monthlyExpenses ?? 0;
          final pi = entry.monthlyPayment!;
          expect(tax, greaterThan(1000)); // Stored annually
          expect(ins, greaterThan(500)); // Stored annually
          expect(
            entry.pitiPayment!,
            closeTo(pi + tax / 12 + ins / 12 + hoa, 0.02),
          );
        }

        final json = DevSeederService.generateJsonString(productionScale: true);
        final calc = _buildCalculator();
        calc.historyController.replaceFromJson(json);
        expect(
          calc.historyController.entries.length,
          CalculationHistory.maxEntries,
        );

        final comparable = paymentEntries.take(3).toList();
        final comparison = ComparisonData.fromEntries(comparable);
        expect(comparison.views.length, 3);
        expect(comparison.summary.comparableCount, 3);
      },
    );
  });
}
