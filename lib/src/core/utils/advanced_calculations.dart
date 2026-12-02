/// Advanced mortgage calculation utilities
///
/// Provides specialized calculations for ARM loans, APR, future value,
/// odd days interest, after-tax payments, and other advanced features.
library;

import 'dart:math';

import 'decimal_utils.dart';

/// ARM (Adjustable Rate Mortgage) calculation results
class ARMCalculation {
  final List<ARMPeriod> periods;
  final double totalInterest;
  final double totalPaid;

  ARMCalculation({
    required this.periods,
    required this.totalInterest,
    required this.totalPaid,
  });
}

/// Single period in an ARM schedule
class ARMPeriod {
  final int startMonth;
  final int endMonth;
  final double interestRate;
  final double monthlyPayment;
  final double remainingBalance;

  ARMPeriod({
    required this.startMonth,
    required this.endMonth,
    required this.interestRate,
    required this.monthlyPayment,
    required this.remainingBalance,
  });
}

class AdvancedCalculations {
  // Private constructor
  AdvancedCalculations._();
  // Calculation constants
  static const int maxNewtonIterations = 100; // Max iterations for APR solving
  static const double convergenceTolerance = 0.0001; // Convergence threshold

  /// Calculate ARM (Adjustable Rate Mortgage) schedule
  ///
  /// Parameters:
  /// - loanAmount: Initial loan principal
  /// - initialRate: Starting interest rate (percentage)
  /// - initialTermYears: Total loan term in years
  /// - rateChangePercent: How much rate changes each adjustment period (can be negative)
  /// - adjustmentPeriodYears: How often the rate adjusts (e.g., 1 for annual)
  /// - lifetimeCap: Maximum interest rate allowed (null for no cap)
  ///
  /// Returns ARMCalculation with period-by-period breakdown
  static ARMCalculation calculateARM({
    required double loanAmount,
    required double initialRate,
    required double initialTermYears,
    required double rateChangePercent,
    required double adjustmentPeriodYears,
    double? lifetimeCap,
  }) {
    final List<ARMPeriod> periods = [];
    double currentBalance = loanAmount;
    double currentRate = initialRate;
    double totalInterest = 0;
    double totalPaid = 0;

    final int totalMonths = (initialTermYears * 12).round();
    final int adjustmentMonths = (adjustmentPeriodYears * 12).round();
    int currentMonth = 0;

    while (currentMonth < totalMonths && currentBalance > 0) {
      // Calculate payment for current period
      final int remainingMonths = totalMonths - currentMonth;
      final double monthlyRate = currentRate / 100 / 12;

      double payment;
      if (monthlyRate <= 0) {
        payment = DecimalUtils.roundToCents(currentBalance / remainingMonths);
      } else {
        payment = DecimalUtils.roundToCents(
          currentBalance *
              (monthlyRate * pow(1 + monthlyRate, remainingMonths)) /
              (pow(1 + monthlyRate, remainingMonths) - 1),
        );
      }

      // Determine how many months this rate applies
      final int periodEndMonth = min(
        currentMonth + adjustmentMonths,
        totalMonths,
      );
      final int monthsInPeriod = periodEndMonth - currentMonth;

      // Amortize for this period
      for (int i = 0; i < monthsInPeriod && currentBalance > 0; i++) {
        final double interestPaid = DecimalUtils.roundToCents(
          currentBalance * monthlyRate,
        );
        final double principalPaid = DecimalUtils.roundToCents(
          payment - interestPaid,
        );

        currentBalance = DecimalUtils.ensureNonNegative(
          DecimalUtils.roundToCents(currentBalance - principalPaid),
        );
        totalInterest = DecimalUtils.roundToCents(totalInterest + interestPaid);
        totalPaid = DecimalUtils.roundToCents(totalPaid + payment);
      }

      periods.add(
        ARMPeriod(
          startMonth: currentMonth + 1,
          endMonth: periodEndMonth,
          interestRate: currentRate,
          monthlyPayment: DecimalUtils.roundToCents(payment),
          remainingBalance: currentBalance > 0
              ? DecimalUtils.roundToCents(currentBalance)
              : 0,
        ),
      );

      currentMonth = periodEndMonth;

      // Adjust rate for next period
      currentRate += rateChangePercent;

      // Apply lifetime cap if specified
      if (lifetimeCap != null && currentRate > lifetimeCap) {
        currentRate = lifetimeCap;
      }

      // Prevent negative rates
      if (currentRate < 0) currentRate = 0;
    }

    return ARMCalculation(
      periods: periods,
      totalInterest: DecimalUtils.roundToCents(totalInterest),
      totalPaid: DecimalUtils.roundToCents(totalPaid),
    );
  }

  /// Calculate APR (Annual Percentage Rate)
  ///
  /// Includes loan fees and points in the effective interest rate calculation
  ///
  /// Parameters:
  /// - loanAmount: Loan principal
  /// - interestRate: Nominal interest rate (percentage)
  /// - termYears: Loan term in years
  /// - loanFees: Upfront fees and closing costs
  /// - points: Discount points (1 point = 1% of loan amount)
  ///
  /// Returns APR as a percentage (rounded to 3 decimal places)
  static double calculateAPR({
    required double loanAmount,
    required double interestRate,
    required double termYears,
    required double loanFees,
    required double points,
  }) {
    if (loanAmount <= 0 ||
        interestRate < 0 ||
        termYears <= 0 ||
        loanFees < 0 ||
        points < 0) {
      return double.nan;
    }

    final int numPayments = (termYears * 12).round();
    if (numPayments <= 0) {
      return double.nan;
    }

    final double pointsAmount = loanAmount * (points / 100);
    final double totalFees = loanFees + pointsAmount;
    final double netLoanAmount = loanAmount - totalFees;
    if (netLoanAmount <= 0) {
      return double.nan;
    }

    if (totalFees == 0) {
      return DecimalUtils.roundToDecimal(interestRate, 3);
    }

    final double monthlyRate = interestRate / 100 / 12;
    final double monthlyPayment = monthlyRate == 0
        ? loanAmount / numPayments
        : loanAmount *
              (monthlyRate * pow(1 + monthlyRate, numPayments)) /
              (pow(1 + monthlyRate, numPayments) - 1);

    if (monthlyPayment * numPayments <= netLoanAmount) {
      return 0.0;
    }

    double pvDifference(double aprPercent) {
      final double r = aprPercent / 100 / 12;
      final double pv = r <= 0
          ? monthlyPayment * numPayments
          : monthlyPayment * (1 - pow(1 + r, -numPayments)) / r;
      return pv - netLoanAmount;
    }

    double low = 0.0;
    double high = max(interestRate * 2, 20.0);
    while (pvDifference(high) > 0 && high < 200.0) {
      high *= 2;
    }

    double apr = interestRate > 0 ? interestRate : 5.0;
    if (apr <= low || apr >= high) {
      apr = (low + high) / 2;
    }

    const double tolerance = convergenceTolerance;
    const int maxIterations = maxNewtonIterations;
    double bestApr = apr;
    double bestError = double.infinity;

    for (int i = 0; i < maxIterations; i++) {
      final double difference = pvDifference(apr);
      if (difference.abs() < bestError) {
        bestError = difference.abs();
        bestApr = apr;
      }
      if (difference.abs() < tolerance || (high - low) < 1e-6) {
        break;
      }

      if (difference > 0) {
        low = apr;
      } else {
        high = apr;
      }

      final double testRate = apr / 100 / 12;
      double? nextApr;
      if (testRate > 0) {
        final double pvPrime =
            monthlyPayment *
            (numPayments * pow(1 + testRate, -numPayments - 1) / testRate -
                (1 - pow(1 + testRate, -numPayments)) / (testRate * testRate));
        if (pvPrime.abs() >= 1e-10) {
          final double delta = (difference / pvPrime) * 100 * 12;
          if (!delta.isNaN && !delta.isInfinite && delta.abs() <= 25) {
            final double candidate = apr - delta;
            if (candidate > low && candidate < high) {
              nextApr = candidate;
            }
          }
        }
      }

      apr = nextApr ?? (low + high) / 2;
    }

    if (bestError > tolerance && bestError < double.infinity) {
      apr = bestApr;
    }

    return DecimalUtils.roundToDecimal(apr, 3);
  }

  /// Calculate future value of property
  ///
  /// Parameters:
  /// - currentValue: Current property value
  /// - appreciationRate: Annual appreciation rate (percentage)
  /// - years: Number of years to project
  ///
  /// Returns projected future value (rounded to cents)
  static double calculateFutureValue({
    required double currentValue,
    required double appreciationRate,
    required double years,
  }) {
    final double rate = appreciationRate / 100;
    return DecimalUtils.roundToCents(currentValue * pow(1 + rate, years));
  }

  /// Calculate equity after specified period
  ///
  /// Parameters:
  /// - initialValue: Initial property value
  /// - loanAmount: Initial loan amount
  /// - appreciationRate: Annual appreciation rate (percentage)
  /// - interestRate: Loan interest rate (percentage)
  /// - years: Number of years
  ///
  /// Returns projected equity (value - remaining balance)
  static double calculateFutureEquity({
    required double initialValue,
    required double loanAmount,
    required double appreciationRate,
    required double interestRate,
    required double termYears,
    required double years,
  }) {
    // Calculate future property value
    final double futureValue = calculateFutureValue(
      currentValue: initialValue,
      appreciationRate: appreciationRate,
      years: years,
    );

    // Calculate remaining loan balance
    final double monthlyRate = interestRate / 100 / 12;
    final int totalMonths = (termYears * 12).round();

    final double monthlyPayment = monthlyRate <= 0
        ? DecimalUtils.roundToCents(loanAmount / totalMonths)
        : DecimalUtils.roundToCents(
            loanAmount *
                (monthlyRate * pow(1 + monthlyRate, totalMonths)) /
                (pow(1 + monthlyRate, totalMonths) - 1),
          );

    double balance = DecimalUtils.roundToCents(loanAmount);
    final int monthsElapsed = (years * 12).round();

    for (int i = 0; i < monthsElapsed && i < totalMonths; i++) {
      final double interest = DecimalUtils.roundToCents(balance * monthlyRate);
      final double principal = DecimalUtils.roundToCents(
        monthlyPayment - interest,
      );
      balance = DecimalUtils.ensureNonNegative(
        DecimalUtils.roundToCents(balance - principal),
      );
    }

    final double remainingBalance = balance > 0
        ? DecimalUtils.roundToCents(balance)
        : 0;

    return DecimalUtils.roundToCents(futureValue - remainingBalance);
  }

  /// Calculate odd days interest
  ///
  /// This is the prepaid interest from closing date to first payment
  ///
  /// Parameters:
  /// - loanAmount: Loan principal
  /// - interestRate: Annual interest rate (percentage)
  /// - daysUntilFirstPayment: Days between closing and first payment
  ///
  /// Returns prepaid interest amount (rounded to cents)
  static double calculateOddDaysInterest({
    required double loanAmount,
    required double interestRate,
    required int daysUntilFirstPayment,
  }) {
    final double dailyRate = (interestRate / 100) / 365;
    return DecimalUtils.roundToCents(
      loanAmount * dailyRate * daysUntilFirstPayment,
    );
  }

  /// Calculate after-tax monthly payment
  ///
  /// Estimates effective payment after mortgage interest tax deduction
  ///
  /// Parameters:
  /// - monthlyPayment: Gross monthly P&I payment
  /// - interestRate: Annual interest rate (percentage)
  /// - loanBalance: Current loan balance
  /// - taxBracket: Marginal tax rate (percentage, e.g., 24 for 24%)
  ///
  /// Returns estimated after-tax monthly payment (rounded to cents)
  static double calculateAfterTaxPayment({
    required double monthlyPayment,
    required double interestRate,
    required double loanBalance,
    required double taxBracket,
  }) {
    // Calculate interest portion of payment
    final double monthlyRate = interestRate / 100 / 12;
    final double interestPortion = loanBalance * monthlyRate;

    // Tax savings from deducting interest
    final double taxSavings = interestPortion * (taxBracket / 100);

    // Effective payment after tax benefit
    return DecimalUtils.roundToCents(monthlyPayment - taxSavings);
  }

  /// Calculate break-even point for buying points
  ///
  /// Parameters:
  /// - loanAmount: Loan principal
  /// - originalRate: Interest rate without points (percentage)
  /// - discountedRate: Interest rate with points (percentage)
  /// - termYears: Loan term in years
  /// - pointsCost: Cost of purchasing points
  ///
  /// Returns number of months to break even
  static double calculatePointsBreakEven({
    required double loanAmount,
    required double originalRate,
    required double discountedRate,
    required double termYears,
    required double pointsCost,
  }) {
    final int numPayments = (termYears * 12).round();

    // Calculate payment at original rate
    final double origMonthlyRate = originalRate / 100 / 12;
    final double originalPayment =
        loanAmount *
        (origMonthlyRate * pow(1 + origMonthlyRate, numPayments)) /
        (pow(1 + origMonthlyRate, numPayments) - 1);

    // Calculate payment at discounted rate
    final double discMonthlyRate = discountedRate / 100 / 12;
    final double discountedPayment =
        loanAmount *
        (discMonthlyRate * pow(1 + discMonthlyRate, numPayments)) /
        (pow(1 + discMonthlyRate, numPayments) - 1);

    // Monthly savings
    final double monthlySavings = originalPayment - discountedPayment;

    if (monthlySavings <= 0) return double.infinity;

    // Months to recover points cost
    return pointsCost / monthlySavings;
  }

  /// Calculate refinance break-even analysis
  ///
  /// Returns months to break even on refinancing costs
  static double calculateRefinanceBreakEven({
    required double currentBalance,
    required double currentRate,
    required double currentRemainingTermYears,
    required double newRate,
    required double newTermYears,
    required double refinanceCosts,
  }) {
    // Current payment
    final int currentMonths = (currentRemainingTermYears * 12).round();
    final double currentMonthlyRate = currentRate / 100 / 12;
    final double currentPayment =
        currentBalance *
        (currentMonthlyRate * pow(1 + currentMonthlyRate, currentMonths)) /
        (pow(1 + currentMonthlyRate, currentMonths) - 1);

    // New payment
    final int newMonths = (newTermYears * 12).round();
    final double newMonthlyRate = newRate / 100 / 12;
    final double newPayment =
        currentBalance *
        (newMonthlyRate * pow(1 + newMonthlyRate, newMonths)) /
        (pow(1 + newMonthlyRate, newMonths) - 1);

    // Monthly savings
    final double monthlySavings = currentPayment - newPayment;

    if (monthlySavings <= 0) return double.infinity;

    return refinanceCosts / monthlySavings;
  }
}
