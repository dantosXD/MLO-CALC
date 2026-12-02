import 'dart:convert';

import 'package:loan_ranger/src/core/math/loan_math.dart';
import 'package:loan_ranger/src/core/models/calculation_history.dart';
import 'package:loan_ranger/src/core/models/qualifying_ratio.dart';
import 'package:loan_ranger/src/core/utils/decimal_utils.dart';
import 'package:loan_ranger/src/features/calculator/domain/models/calculation_result.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/core_calculation_service.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/qualification_service.dart';
import 'package:uuid/uuid.dart';

const _uuid = Uuid();
const _loanMath = LoanMath();
final _coreCalc = CoreCalculationService(_loanMath);
const _qualService = QualificationService(_loanMath);

/// Generates realistic, mathematically exact calculation history entries for
/// development and production-scale QA testing.
/// Only surfaced in UI in debug builds (see SettingsScreen._DevSection).
class DevSeederService {
  DevSeederService._();

  /// Returns 25 pre-built entries spread across 90 days of history.
  static List<CalculationEntry> generateEntries() {
    final now = DateTime.now();

    DateTime daysAgo(int days) => now.subtract(Duration(days: days));

    CalculationEntry payment({
      required int daysBack,
      required double loanAmount,
      required double rate,
      required double term,
      double? price,
      double? downPayment,
      double? annualTax,
      double? annualInsurance,
      String? notes,
    }) {
      final pmt = DecimalUtils.roundToCents(
        _loanMath.calculatePayment(
          loanAmount: loanAmount,
          interestRate: rate,
          termYears: term,
        ),
      );
      return CalculationEntry(
        id: _uuid.v4(),
        timestamp: daysAgo(daysBack),
        type: CalculationEntryType.payment,
        inputs: CalculationEntryInputs(
          loanAmount: loanAmount,
          interestRate: rate,
          termYears: term,
          price: price,
          downPayment: downPayment,
          propertyTax: annualTax,
          homeInsurance: annualInsurance,
        ),
        results: CalculationEntryResults(payment: pmt),
        notes: notes,
      );
    }

    CalculationEntry loanAmt({
      required int daysBack,
      required double pmt,
      required double rate,
      required double term,
    }) {
      final loan = DecimalUtils.roundToCents(
        _loanMath.calculateLoanAmount(
          payment: pmt,
          interestRate: rate,
          termYears: term,
        ),
      );
      return CalculationEntry(
        id: _uuid.v4(),
        timestamp: daysAgo(daysBack),
        type: CalculationEntryType.loanAmount,
        inputs: CalculationEntryInputs(
          payment: pmt,
          interestRate: rate,
          termYears: term,
        ),
        results: CalculationEntryResults(loanAmount: loan),
      );
    }

    CalculationEntry termCalc({
      required int daysBack,
      required double loan,
      required double rate,
      required double pmt,
    }) {
      final solvedTerm = DecimalUtils.roundToDecimal(
        _loanMath.calculateTerm(
          loanAmount: loan,
          payment: pmt,
          interestRate: rate,
        ),
        2,
      );
      return CalculationEntry(
        id: _uuid.v4(),
        timestamp: daysAgo(daysBack),
        type: CalculationEntryType.term,
        inputs: CalculationEntryInputs(
          loanAmount: loan,
          interestRate: rate,
          payment: pmt,
        ),
        results: CalculationEntryResults(termYears: solvedTerm),
      );
    }

    CalculationEntry rateCalc({
      required int daysBack,
      required double loan,
      required double pmt,
      required double term,
    }) {
      final res = _coreCalc.solveInterestRate(
        loanAmount: loan,
        payment: pmt,
        termYears: term,
      );
      final solvedRate = switch (res) {
        CalcSuccess(:final value) => value,
        CalcFailure() => 6.5,
      };
      return CalculationEntry(
        id: _uuid.v4(),
        timestamp: daysAgo(daysBack),
        type: CalculationEntryType.interestRate,
        inputs: CalculationEntryInputs(
          loanAmount: loan,
          payment: pmt,
          termYears: term,
        ),
        results: CalculationEntryResults(interestRate: solvedRate),
      );
    }

    CalculationEntry qual({
      required int daysBack,
      required double income,
      required double debt,
      required double rate,
      required double term,
      QualifyingRatio? ratio,
      String? notes,
    }) {
      final qRatio = ratio ?? DefaultQualifyingRatios.ratios.first;
      final res = _qualService.calculateMaxLoan(
        ratio: qRatio,
        annualIncome: income,
        interestRate: rate,
        termYears: term,
        monthlyDebt: debt,
      );
      final (maxLoan, piPayment) = switch (res) {
        CalcSuccess(:final value) => (
          DecimalUtils.roundToCents(value.loanAmount),
          DecimalUtils.roundToCents(value.monthlyPiPayment),
        ),
        CalcFailure() => (0.0, 0.0),
      };
      return CalculationEntry(
        id: _uuid.v4(),
        timestamp: daysAgo(daysBack),
        type: CalculationEntryType.qualification,
        inputs: CalculationEntryInputs(
          annualIncome: income,
          monthlyDebt: debt,
          interestRate: rate,
          termYears: term,
        ),
        results: CalculationEntryResults(
          maxLoanAmount: maxLoan,
          monthlyPiPayment: piPayment,
        ),
        notes: notes,
      );
    }

    return [
      // ── Payment calculations (10, annual propertyTax & homeInsurance) ────
      payment(
        daysBack: 2,
        loanAmount: 380000,
        rate: 6.875,
        term: 30,
        price: 400000,
        downPayment: 20000,
        annualTax: 4800,
        annualInsurance: 2004,
        notes: 'Starter home — Riverside',
      ),
      payment(
        daysBack: 5,
        loanAmount: 560000,
        rate: 6.5,
        term: 30,
        price: 625000,
        downPayment: 65000,
        annualTax: 7500,
        annualInsurance: 3120,
        notes: 'Move-up buyer',
      ),
      payment(
        daysBack: 9,
        loanAmount: 240000,
        rate: 7.125,
        term: 30,
        price: 300000,
        downPayment: 60000,
        annualTax: 3720,
        annualInsurance: 1500,
      ),
      payment(
        daysBack: 14,
        loanAmount: 195000,
        rate: 7.0,
        term: 15,
        price: 220000,
        downPayment: 25000,
        annualTax: 2748,
        annualInsurance: 1104,
        notes: '15-yr accelerated payoff',
      ),
      payment(
        daysBack: 19,
        loanAmount: 730000,
        rate: 6.25,
        term: 30,
        price: 810000,
        downPayment: 80000,
        annualTax: 10128,
        annualInsurance: 4056,
        notes: 'Jumbo — downtown condo',
      ),
      payment(
        daysBack: 25,
        loanAmount: 148500,
        rate: 6.75,
        term: 30,
        price: 165000,
        downPayment: 16500,
        annualTax: 2064,
        annualInsurance: 828,
      ),
      payment(
        daysBack: 33,
        loanAmount: 425000,
        rate: 7.375,
        term: 30,
        price: 475000,
        downPayment: 50000,
        annualTax: 5880,
        annualInsurance: 2376,
        notes: 'VA-eligible, using conventional',
      ),
      payment(
        daysBack: 42,
        loanAmount: 310000,
        rate: 5.875,
        term: 20,
        price: 350000,
        downPayment: 40000,
        annualTax: 4380,
        annualInsurance: 1752,
        notes: '20-yr — lower total interest',
      ),
      payment(
        daysBack: 55,
        loanAmount: 198000,
        rate: 6.625,
        term: 30,
        price: 220000,
        downPayment: 22000,
        annualTax: 2748,
        annualInsurance: 1104,
      ),
      payment(
        daysBack: 70,
        loanAmount: 850000,
        rate: 6.0,
        term: 30,
        price: 950000,
        downPayment: 100000,
        annualTax: 11856,
        annualInsurance: 4752,
        notes: 'High-value — second review',
      ),

      // ── Loan amount calculations (5) ───────────────────────────────────
      loanAmt(daysBack: 3, pmt: 2200, rate: 7.0, term: 30),
      loanAmt(daysBack: 11, pmt: 3500, rate: 6.5, term: 30),
      loanAmt(daysBack: 28, pmt: 1800, rate: 7.25, term: 30),
      loanAmt(daysBack: 46, pmt: 2800, rate: 6.875, term: 30),
      loanAmt(daysBack: 63, pmt: 1400, rate: 7.0, term: 30),

      // ── Term calculations (3) ──────────────────────────────────────────
      termCalc(daysBack: 7, loan: 280000, rate: 6.75, pmt: 1934.56),
      termCalc(daysBack: 36, loan: 175000, rate: 7.125, pmt: 1369.92),
      termCalc(daysBack: 58, loan: 430000, rate: 6.5, pmt: 2717.89),

      // ── Interest rate calculations (3) ─────────────────────────────────
      rateCalc(daysBack: 13, loan: 320000, pmt: 2100, term: 30),
      rateCalc(daysBack: 38, loan: 215000, pmt: 1650, term: 30),
      rateCalc(daysBack: 72, loan: 495000, pmt: 3200, term: 30),

      // ── Qualification analyses (4) ─────────────────────────────────────
      qual(
        daysBack: 4,
        income: 95000,
        debt: 450,
        rate: 6.875,
        term: 30,
        ratio: DefaultQualifyingRatios.ratios[1], // FHA 31/43
        notes: 'FHA 3.5% down — first-time buyer',
      ),
      qual(
        daysBack: 22,
        income: 135000,
        debt: 900,
        rate: 6.5,
        term: 30,
        notes: 'Dual income, student loans',
      ),
      qual(
        daysBack: 48,
        income: 72000,
        debt: 200,
        rate: 7.25,
        term: 30,
        ratio: DefaultQualifyingRatios.ratios[2], // VA 0/41
        notes: 'VA pre-qual — zero front-end cap',
      ),
      qual(
        daysBack: 80,
        income: 210000,
        debt: 1500,
        rate: 6.25,
        term: 30,
        ratio: DefaultQualifyingRatios.ratios[4], // Jumbo 28/43
        notes: 'Jumbo pre-qual',
      ),
    ];
  }

  /// Generates a production-scale sanitized dataset of [count] realistic
  /// mortgage entries (default 100, matching [CalculationHistory.maxEntries])
  /// spread across 180 days with all 5 calculation types and annual escrows.
  static List<CalculationEntry> generateProductionScaleEntries({
    int count = 100,
  }) {
    final base = generateEntries();
    if (count <= base.length) {
      return base.take(count).toList();
    }

    final result = List<CalculationEntry>.from(base);
    final now = DateTime.now();
    final rates = [5.625, 5.875, 6.125, 6.375, 6.5, 6.75, 6.875, 7.125, 7.25];
    final terms = [15.0, 20.0, 30.0];

    for (var i = result.length; i < count; i++) {
      final daysBack = 85 + (i - base.length);
      final rate = rates[i % rates.length];
      final term = terms[i % terms.length];
      final price = 225000.0 + ((i % 15) * 45000.0);
      final downPct = (i % 4 == 0)
          ? 5.0
          : (i % 4 == 1)
          ? 10.0
          : (i % 4 == 2)
          ? 20.0
          : 25.0;
      final loanAmount = DecimalUtils.roundToCents(price * (1 - downPct / 100));
      final pmt = DecimalUtils.roundToCents(
        _loanMath.calculatePayment(
          loanAmount: loanAmount,
          interestRate: rate,
          termYears: term,
        ),
      );

      final slot = i % 5;
      if (slot == 0 || slot == 1) {
        result.add(
          CalculationEntry(
            id: _uuid.v4(),
            timestamp: now.subtract(Duration(days: daysBack, hours: i % 12)),
            type: CalculationEntryType.payment,
            inputs: CalculationEntryInputs(
              loanAmount: loanAmount,
              interestRate: rate,
              termYears: term,
              price: price,
              downPayment: downPct,
              propertyTax: DecimalUtils.roundToCents(price * 0.012),
              homeInsurance: DecimalUtils.roundToCents(price * 0.0045),
              monthlyExpenses: (i % 3 == 0) ? 175.0 : null,
            ),
            results: CalculationEntryResults(payment: pmt),
            notes: 'Pipeline scenario #${i + 1} (${downPct.toInt()}% down)',
          ),
        );
      } else if (slot == 2) {
        final solvedLoan = DecimalUtils.roundToCents(
          _loanMath.calculateLoanAmount(
            payment: pmt,
            interestRate: rate,
            termYears: term,
          ),
        );
        result.add(
          CalculationEntry(
            id: _uuid.v4(),
            timestamp: now.subtract(Duration(days: daysBack)),
            type: CalculationEntryType.loanAmount,
            inputs: CalculationEntryInputs(
              payment: pmt,
              interestRate: rate,
              termYears: term,
            ),
            results: CalculationEntryResults(loanAmount: solvedLoan),
            notes: 'Target payment quote #${i + 1}',
          ),
        );
      } else if (slot == 3) {
        final solvedRate = switch (_coreCalc.solveInterestRate(
          loanAmount: loanAmount,
          payment: pmt,
          termYears: term,
        )) {
          CalcSuccess(:final value) => value,
          CalcFailure() => rate,
        };
        result.add(
          CalculationEntry(
            id: _uuid.v4(),
            timestamp: now.subtract(Duration(days: daysBack)),
            type: CalculationEntryType.interestRate,
            inputs: CalculationEntryInputs(
              loanAmount: loanAmount,
              payment: pmt,
              termYears: term,
            ),
            results: CalculationEntryResults(interestRate: solvedRate),
            notes: 'Rate check #${i + 1}',
          ),
        );
      } else {
        final income = 85000.0 + ((i % 10) * 18000.0);
        final debt = 350.0 + ((i % 6) * 150.0);
        final ratio = DefaultQualifyingRatios
            .ratios[i % DefaultQualifyingRatios.ratios.length];
        final qRes = _qualService.calculateMaxLoan(
          ratio: ratio,
          annualIncome: income,
          interestRate: rate,
          termYears: term,
          monthlyDebt: debt,
        );
        final (maxLoan, maxPi) = switch (qRes) {
          CalcSuccess(:final value) => (
            DecimalUtils.roundToCents(value.loanAmount),
            DecimalUtils.roundToCents(value.monthlyPiPayment),
          ),
          CalcFailure() => (loanAmount, pmt),
        };
        result.add(
          CalculationEntry(
            id: _uuid.v4(),
            timestamp: now.subtract(Duration(days: daysBack)),
            type: CalculationEntryType.qualification,
            inputs: CalculationEntryInputs(
              annualIncome: income,
              monthlyDebt: debt,
              interestRate: rate,
              termYears: term,
            ),
            results: CalculationEntryResults(
              maxLoanAmount: maxLoan,
              monthlyPiPayment: maxPi,
            ),
            notes: '${ratio.name} pre-qual #${i + 1}',
          ),
        );
      }
    }
    return result;
  }

  /// Serialises the seed entries to a JSON string accepted by
  /// HistoryController.replaceFromJson.
  static String generateJsonString({bool productionScale = false}) {
    final entries = productionScale
        ? generateProductionScaleEntries()
        : generateEntries();
    return jsonEncode(entries.map((e) => e.toJson()).toList());
  }
}
