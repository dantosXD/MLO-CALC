import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loan_ranger/src/core/di/service_locator.dart';
import 'package:loan_ranger/src/core/math/government_fees.dart';
import 'package:loan_ranger/src/core/navigation/app_router.dart';
import 'package:loan_ranger/src/core/persistence/preference_store.dart';
import 'package:loan_ranger/src/features/arm/domain/services/arm_calculator_service.dart';
import 'package:loan_ranger/src/features/arm/domain/services/arm_preset_service.dart';
import 'package:loan_ranger/src/features/loan_programs/application/providers/loan_programs_provider.dart';
import 'package:loan_ranger/src/features/loan_programs/domain/models/loan_program.dart';
import 'package:loan_ranger/src/features/loan_programs/domain/services/program_cost_service.dart';
import 'package:loan_ranger/src/features/loan_programs/presentation/screens/loan_programs_screen.dart';
import 'package:loan_ranger/src/features/options/domain/models/member_profile.dart';
import 'package:loan_ranger/src/features/options/domain/services/options_builder.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('LoanProgramsProvider built-in editing & persistence', () {
    test(
      'editing built-in FHA, Conventional, VA, USDA, and Jumbo persists across reload and resets cleanly',
      () async {
        final store1 = PreferenceStore();
        final provider1 = LoanProgramsProvider(preferenceStore: store1);
        await provider1.load();

        final fha = provider1.getById('fha_30')!;
        provider1.selectProgram(fha);
        await provider1.updateProgram(
          fha.copyWith(
            housingRatio: 35,
            debtRatio: 48,
            minDownPaymentPercent: 5,
            maxLoanAmount: 800000,
            miConfig: const MortgageInsuranceConfig(
              upfrontPercent: 2.0,
              annualPercent: 0.85,
              autoCalculate: false,
            ),
          ),
        );

        final conv = provider1.getById('conventional_30')!;
        await provider1.updateProgram(
          conv.copyWith(
            maxLoanAmount: 950000,
            miConfig: const MortgageInsuranceConfig(
              annualPercent: 0.72,
              cancelationLtvThreshold: 78,
            ),
          ),
        );

        final va = provider1.getById('va_30')!;
        await provider1.updateProgram(
          va.copyWith(
            debtRatio: 45,
            miConfig: const MortgageInsuranceConfig(
              fundingFeePercent: 3.3,
              autoCalculate: false,
            ),
          ),
        );

        final usda = provider1.getById('usda_30')!;
        await provider1.updateProgram(
          usda.copyWith(
            miConfig: const MortgageInsuranceConfig(
              upfrontPercent: 1.25,
              annualPercent: 0.40,
            ),
          ),
        );

        final jumbo = provider1.getById('jumbo_30')!;
        await provider1.updateProgram(
          jumbo.copyWith(
            minDownPaymentPercent: 15,
            miConfig: const MortgageInsuranceConfig(annualPercent: 0.25),
          ),
        );

        expect(provider1.isBuiltInModified('fha_30'), isTrue);
        expect(provider1.isBuiltInModified('conventional_30'), isTrue);
        expect(provider1.selectedProgram?.maxLoanAmount, 800000);
        expect(provider1.selectedProgram?.miConfig?.annualPercent, 0.85);

        // Reload in a fresh provider instance backed by persisted SharedPreferences
        final store2 = PreferenceStore();
        final provider2 = LoanProgramsProvider(preferenceStore: store2);
        await provider2.load();

        final reloadedFha = provider2.getById('fha_30')!;
        expect(reloadedFha.isBuiltIn, isTrue);
        expect(reloadedFha.housingRatio, 35);
        expect(reloadedFha.debtRatio, 48);
        expect(reloadedFha.minDownPaymentPercent, 5);
        expect(reloadedFha.maxLoanAmount, 800000);
        expect(reloadedFha.miConfig?.upfrontPercent, 2.0);
        expect(reloadedFha.miConfig?.annualPercent, 0.85);
        expect(provider2.isBuiltInModified('fha_30'), isTrue);
        expect(provider2.selectedProgram?.id, 'fha_30');
        expect(provider2.selectedProgram?.miConfig?.annualPercent, 0.85);
        expect(provider2.getById('jumbo_30')?.minDownPaymentPercent, 15);
        expect(provider2.getById('va_30')?.miConfig?.fundingFeePercent, 3.3);
        expect(provider2.getById('usda_30')?.miConfig?.upfrontPercent, 1.25);

        // Built-in programs still cannot be deleted
        expect(() => provider2.deleteProgram('fha_30'), throwsException);

        // Reset restores factory 2026 defaults and updates selectedProgram
        final restored = await provider2.resetBuiltInProgram('fha_30');
        expect(restored.maxLoanAmount, LoanLimits2026.fhaFloor);
        expect(
          restored.miConfig?.annualPercent,
          DefaultLoanPrograms.defaultFhaAnnualMip,
        );
        expect(provider2.isBuiltInModified('fha_30'), isFalse);
        expect(
          provider2.selectedProgram?.maxLoanAmount,
          LoanLimits2026.fhaFloor,
        );
      },
    );
  });

  group('ProgramCostService honors edited MI & limit figures across types', () {
    const svc = ProgramCostService();

    LoanProgram byId(String id) =>
        DefaultLoanPrograms.programs.firstWhere((e) => e.id == id);

    test(
      'edited FHA figures override default schedule and null miConfig zeroes MI',
      () {
        final fha = byId('fha_30').copyWith(
          maxLoanAmount: 800000,
          miConfig: const MortgageInsuranceConfig(
            upfrontPercent: 2.0,
            annualPercent: 0.85,
            cancelationLtvThreshold: 80,
            autoCalculate: true,
          ),
        );
        final highLtv = svc.compute(
          program: fha,
          price: 500000,
          downPayment: 25000, // 95% LTV
          termYears: 30,
        );
        expect(highLtv.baseLoan, 475000);
        expect(highLtv.upfrontFee, closeTo(9500, 0.001));
        expect(highLtv.totalLoan, closeTo(484500, 0.001));
        expect(highLtv.annualMi, closeTo(484500 * 0.0085, 0.01));
        expect(highLtv.exceedsLimit, isFalse);

        final lowLtv = svc.compute(
          program: fha,
          price: 500000,
          downPayment: 125000, // 75% LTV <= 80% threshold
          termYears: 30,
        );
        expect(lowLtv.annualMi, 0);

        final noMiFha = fha.copyWith(clearMiConfig: true);
        final stripped = svc.compute(
          program: noMiFha,
          price: 500000,
          downPayment: 25000,
          termYears: 30,
        );
        expect(stripped.upfrontFee, 0);
        expect(stripped.annualMi, 0);
      },
    );

    test(
      'edited VA funding fee overrides table unless borrower is VA-exempt',
      () {
        final va = byId('va_30').copyWith(
          miConfig: const MortgageInsuranceConfig(
            fundingFeePercent: 3.3,
            autoCalculate: true,
          ),
        );
        final regular = svc.compute(
          program: va,
          price: 400000,
          downPayment: 40000,
          termYears: 30,
        );
        expect(regular.upfrontFee, closeTo(360000 * 0.033, 0.01));

        final exempt = svc.compute(
          program: va,
          price: 400000,
          downPayment: 0,
          termYears: 30,
          eligibility: const BorrowerEligibility(vaExempt: true),
        );
        expect(exempt.upfrontFee, 0);
      },
    );

    test('edited USDA, Conventional, and Jumbo with MI compute accurately', () {
      final usda = byId('usda_30').copyWith(
        miConfig: const MortgageInsuranceConfig(
          upfrontPercent: 1.5,
          annualPercent: 0.45,
        ),
      );
      final usdaCosts = svc.compute(
        program: usda,
        price: 300000,
        downPayment: 0,
        termYears: 30,
      );
      expect(usdaCosts.upfrontFee, closeTo(4500, 0.001));
      expect(usdaCosts.annualMi, closeTo(304500 * 0.0045, 0.01));

      final conv = byId('conventional_30').copyWith(
        miConfig: const MortgageInsuranceConfig(
          annualPercent: 0.6,
          cancelationLtvThreshold: 85,
        ),
      );
      final convAt82 = svc.compute(
        program: conv,
        price: 400000,
        downPayment: 72000, // 82% LTV <= 85%
        termYears: 30,
      );
      expect(convAt82.annualMi, 0);

      final jumboWithMi = byId(
        'jumbo_30',
      ).copyWith(miConfig: const MortgageInsuranceConfig(annualPercent: 0.3));
      final jumboCosts = svc.compute(
        program: jumboWithMi,
        price: 1000000,
        downPayment: 100000,
        termYears: 30,
      );
      expect(jumboCosts.annualMi, closeTo(900000 * 0.003, 0.01));
    });
  });

  group('OptionsBuilder propagates customized built-in program figures', () {
    test(
      'customized FHA min down, MI, and max loan limit affect OptionsBuilder output',
      () {
        final fhaEdited = DefaultLoanPrograms.findDefaultById('fha_30')!
            .copyWith(
              minDownPaymentPercent: 5,
              maxLoanAmount: 800000,
              miConfig: const MortgageInsuranceConfig(
                upfrontPercent: 2.0,
                annualPercent: 0.85,
              ),
            );
        final options = const OptionsBuilder().build(
          const MemberProfile(price: 600000, cashAvailable: 100000),
          const RateSheet({'fha_30': 6.25}),
          programs: [fhaEdited],
        );
        final fhaOption = options.firstWhere((o) => o.programId == 'fha_30');
        expect(fhaOption.downPayment, closeTo(30000, 0.01)); // 5% of $600k
        expect(fhaOption.loanAmount, closeTo(570000 * 1.02, 0.01));
        expect(
          fhaOption.monthlyMi,
          closeTo((570000 * 1.02) * 0.0085 / 12, 0.01),
        );
        expect(
          fhaOption.flags,
          isNot(contains('Exceeds baseline limit (check county)')),
        );
      },
    );
  });

  group('LoanProgramsScreen + LoanProgramEditor widget workflow', () {
    setUpAll(() async {
      await configureDependencies();
    });

    testWidgets(
      'editing built-in FHA 30-Year pre-populates empty Cancel LTV and saves Edited state with Reset option',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final store = PreferenceStore();
        final provider = LoanProgramsProvider(preferenceStore: store);
        await provider.load();

        final router = AppRouter(
          armCalculatorService: serviceLocator<ArmCalculatorService>(),
          armPresetStorage: serviceLocator<ArmPresetStorage>(),
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: provider),
              ChangeNotifierProvider.value(value: router),
            ],
            child: MaterialApp(
              navigatorKey: router.navigatorKey,
              home: const LoanProgramsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Scroll to FHA 30-Year card if needed and open its overflow menu
        final fhaTitle = find.text('FHA 30-Year');
        await tester.ensureVisible(fhaTitle);
        await tester.pumpAndSettle();

        final fhaCard = find.ancestor(
          of: fhaTitle,
          matching: find.byType(Card),
        );
        await tester.tap(
          find.descendant(of: fhaCard, matching: find.byIcon(Icons.more_vert)),
        );
        await tester.pumpAndSettle();

        // Edit option is available on built-in FHA 30-Year
        expect(find.text('Edit'), findsOneWidget);
        await tester.tap(find.text('Edit'));
        await tester.pumpAndSettle();

        expect(find.text('Edit Program'), findsOneWidget);

        // Cancel at LTV (%) must be empty for FHA (not injected with '80')
        final cancelField = tester.widget<TextFormField>(
          find.widgetWithText(TextFormField, 'Cancel at LTV (%)'),
        );
        expect(cancelField.controller!.text, isEmpty);

        // Update Annual MI (%) from 0.55 to 0.85 and save
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Annual MI (%)'),
          '0.85',
        );
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();

        // Back on LoanProgramsScreen: shows Edited badge and updated MI
        expect(find.text('Edited'), findsOneWidget);
        expect(provider.getById('fha_30')?.miConfig?.annualPercent, 0.85);

        // Overflow menu now exposes Reset to Default
        final updatedCard = find.ancestor(
          of: find.text('FHA 30-Year'),
          matching: find.byType(Card),
        );
        await tester.tap(
          find.descendant(
            of: updatedCard,
            matching: find.byIcon(Icons.more_vert),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Reset to Default'), findsOneWidget);

        await tester.tap(find.text('Reset to Default'));
        await tester.pumpAndSettle();

        expect(find.text('Edited'), findsNothing);
        expect(
          provider.getById('fha_30')?.miConfig?.annualPercent,
          DefaultLoanPrograms.defaultFhaAnnualMip,
        );
      },
    );
  });
}
