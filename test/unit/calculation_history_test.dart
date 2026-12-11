import 'package:flutter_test/flutter_test.dart';
import 'package:loan_ranger/src/core/models/calculation_history.dart';

void main() {
  group('CalculationEntry ID uniqueness', () {
    test('fromLoanCalculation generates unique IDs on rapid calls', () {
      const iterations = 100;
      final ids = <String>{};

      for (var i = 0; i < iterations; i++) {
        final entry = CalculationEntry.fromLoanCalculation(
          type: CalculationEntryType.payment,
          loanAmount: 400000.0,
          interestRate: 7.0,
          termYears: 30.0,
          payment: 2661.21,
        );
        ids.add(entry.id);
      }

      expect(
        ids.length,
        equals(iterations),
        reason:
            'All $iterations rapid fromLoanCalculation calls must produce unique IDs',
      );
    });

    test('fromQualification generates unique IDs on rapid calls', () {
      const iterations = 100;
      final ids = <String>{};

      for (var i = 0; i < iterations; i++) {
        final entry = CalculationEntry.fromQualification(
          annualIncome: 120000.0,
          monthlyDebt: 500.0,
          interestRate: 7.0,
          termYears: 30.0,
          maxLoanAmount: 400000.0,
        );
        ids.add(entry.id);
      }

      expect(
        ids.length,
        equals(iterations),
        reason:
            'All $iterations rapid fromQualification calls must produce unique IDs',
      );
    });

    test('IDs from different factory constructors are all unique', () {
      final ids = <String>{};

      for (var i = 0; i < 50; i++) {
        ids.add(
          CalculationEntry.fromLoanCalculation(
            type: CalculationEntryType.payment,
            loanAmount: 400000.0,
            interestRate: 7.0,
            termYears: 30.0,
            payment: 2661.21,
          ).id,
        );
        ids.add(
          CalculationEntry.fromQualification(
            annualIncome: 120000.0,
            monthlyDebt: 500.0,
            interestRate: 7.0,
            termYears: 30.0,
            maxLoanAmount: 400000.0,
          ).id,
        );
      }

      expect(
        ids.length,
        equals(100),
        reason: '100 mixed factory calls must all produce unique IDs',
      );
    });
  });

  group('CalculationEntry copy fields', () {
    test(
      'payment entry exposes payment + Total PITI outputs and all inputs',
      () {
        final entry = CalculationEntry.fromLoanCalculation(
          type: CalculationEntryType.payment,
          loanAmount: 360000,
          interestRate: 6.625,
          termYears: 30,
          payment: 2305.12,
          price: 450000,
          downPayment: 20,
          propertyTax: 4800,
          homeInsurance: 1500,
          mortgageInsurance: 0,
          monthlyExpenses: 150,
          notes: 'Buyer option A',
        );

        final outputs = entry.outputFields;
        expect(outputs.map((f) => f.key), ['payment', 'piti']);
        expect(outputs[0].copyValue, '2305.12');
        expect(outputs[0].formattedCopyValue, r'$2,305.12');
        expect(outputs[0].displayValue, r'$2,305.12/mo');
        expect(outputs[1].label, 'Total PITI');
        expect(outputs[1].copyValue, '2980.12');

        final inputs = entry.inputFields;
        expect(inputs.map((f) => f.key), [
          'loanAmount',
          'interestRate',
          'termYears',
          'price',
          'downPayment',
          'propertyTax',
          'homeInsurance',
          'monthlyExpenses',
        ]);
        expect(inputs[0].copyValue, '360000');
        expect(inputs[1].copyValue, '6.625');
        expect(inputs[1].displayValue, '6.625%');
        expect(inputs[2].copyValue, '30');
        expect(inputs[3].copyValue, '450000');
        expect(inputs[4].displayValue, r'$90,000 (20%)');
        expect(inputs[4].copyValue, '90000');
        expect(inputs[5].displayValue, r'$4,800/yr');
        expect(inputs[5].copyValue, '4800');
        expect(inputs[7].displayValue, r'$150/mo');

        final summary = entry.toCopySummary();
        expect(summary, contains('Monthly Payment Calculation'));
        expect(summary, contains(r'- Payment: $2,305.12/mo'));
        expect(summary, contains(r'- Loan Amount: $360,000'));
        expect(summary, contains('Notes: Buyer option A'));
      },
    );

    test(
      'solved loanAmount, term, and interestRate entries do not duplicate output in inputs',
      () {
        final loanEntry = CalculationEntry.fromLoanCalculation(
          type: CalculationEntryType.loanAmount,
          loanAmount: 400000,
          interestRate: 6.5,
          termYears: 30,
          payment: 2528.27,
        );
        expect(loanEntry.outputFields.map((f) => f.key), ['loanAmount']);
        expect(loanEntry.inputFields.map((f) => f.key), [
          'payment',
          'interestRate',
          'termYears',
        ]);

        final termEntry = CalculationEntry.fromLoanCalculation(
          type: CalculationEntryType.term,
          loanAmount: 300000,
          interestRate: 6.0,
          termYears: 15.5,
          payment: 2540,
        );
        expect(termEntry.outputFields.single.key, 'termYears');
        expect(termEntry.outputFields.single.copyValue, '15.5');
        expect(termEntry.inputFields.map((f) => f.key), [
          'loanAmount',
          'payment',
          'interestRate',
        ]);

        final rateEntry = CalculationEntry.fromLoanCalculation(
          type: CalculationEntryType.interestRate,
          loanAmount: 360000,
          interestRate: 6.375,
          termYears: 30,
          payment: 2245.93,
        );
        expect(rateEntry.outputFields.single.key, 'interestRate');
        expect(rateEntry.outputFields.single.copyValue, '6.375');
        expect(rateEntry.inputFields.map((f) => f.key), [
          'loanAmount',
          'payment',
          'termYears',
        ]);
      },
    );

    test(
      'qualification entry exposes max loan, P&I, income, debt, rate, and term',
      () {
        final entry = CalculationEntry.fromQualification(
          annualIncome: 120000,
          monthlyDebt: 500,
          interestRate: 6.75,
          termYears: 30,
          maxLoanAmount: 412500,
          monthlyPiPayment: 2675.47,
        );

        expect(entry.outputFields.map((f) => f.key), [
          'maxLoanAmount',
          'monthlyPiPayment',
        ]);
        expect(entry.outputFields[0].copyValue, '412500');
        expect(entry.outputFields[1].copyValue, '2675.47');
        expect(entry.inputFields.map((f) => f.key), [
          'annualIncome',
          'monthlyDebt',
          'interestRate',
          'termYears',
        ]);
        expect(entry.inputFields[0].copyValue, '120000');
        expect(entry.inputFields[1].copyValue, '500');
        expect(entry.inputFields[2].copyValue, '6.75');
        expect(entry.inputFields[3].copyValue, '30');
      },
    );
  });
}
