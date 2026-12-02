import 'dart:math' as math;

import 'package:loan_ranger/src/core/utils/formatters.dart';
import 'package:loan_ranger/src/features/calculator/domain/models/closing_costs.dart';

enum PaymentDisplayMode { standardPI, interestOnly, piti }

class LoanQuoteState {
  const LoanQuoteState({
    this.loanAmount,
    this.interestRate,
    this.termYears,
    this.payment,
    this.price,
    this.downPayment,
    this.propertyTax,
    this.homeInsurance,
    this.mortgageInsurance,
    this.monthlyExpenses,
    this.closingCosts = const ClosingCosts(),
    this.calculationError,
    this.isInterestOnly = false,
    this.displayMode = PaymentDisplayMode.standardPI,
    this.presentedValue,
  });

  final double? loanAmount;
  final double? interestRate;
  final double? termYears;
  final double? payment;
  final double? price;
  final double? downPayment;
  final double? propertyTax;
  final double? homeInsurance;
  final double? mortgageInsurance;
  final double? monthlyExpenses;
  final ClosingCosts closingCosts;
  final String? calculationError;
  final bool isInterestOnly;
  final PaymentDisplayMode displayMode;
  final double? presentedValue;

  LoanQuoteState copyWith({
    double? loanAmount,
    bool clearLoanAmount = false,
    double? interestRate,
    bool clearInterestRate = false,
    double? termYears,
    bool clearTermYears = false,
    double? payment,
    bool clearPayment = false,
    double? price,
    bool clearPrice = false,
    double? downPayment,
    bool clearDownPayment = false,
    double? propertyTax,
    bool clearPropertyTax = false,
    double? homeInsurance,
    bool clearHomeInsurance = false,
    double? mortgageInsurance,
    bool clearMortgageInsurance = false,
    double? monthlyExpenses,
    bool clearMonthlyExpenses = false,
    ClosingCosts? closingCosts,
    String? calculationError,
    bool clearCalculationError = false,
    bool? isInterestOnly,
    PaymentDisplayMode? displayMode,
    double? presentedValue,
    bool clearPresentedValue = false,
  }) {
    return LoanQuoteState(
      loanAmount: clearLoanAmount ? null : (loanAmount ?? this.loanAmount),
      interestRate: clearInterestRate
          ? null
          : (interestRate ?? this.interestRate),
      termYears: clearTermYears ? null : (termYears ?? this.termYears),
      payment: clearPayment ? null : (payment ?? this.payment),
      price: clearPrice ? null : (price ?? this.price),
      downPayment: clearDownPayment ? null : (downPayment ?? this.downPayment),
      propertyTax: clearPropertyTax ? null : (propertyTax ?? this.propertyTax),
      homeInsurance: clearHomeInsurance
          ? null
          : (homeInsurance ?? this.homeInsurance),
      mortgageInsurance: clearMortgageInsurance
          ? null
          : (mortgageInsurance ?? this.mortgageInsurance),
      monthlyExpenses: clearMonthlyExpenses
          ? null
          : (monthlyExpenses ?? this.monthlyExpenses),
      closingCosts: closingCosts ?? this.closingCosts,
      calculationError: clearCalculationError
          ? null
          : (calculationError ?? this.calculationError),
      isInterestOnly: isInterestOnly ?? this.isInterestOnly,
      displayMode: displayMode ?? this.displayMode,
      presentedValue: clearPresentedValue
          ? null
          : (presentedValue ?? this.presentedValue),
    );
  }

  double? get downPaymentPercentage {
    if (price == null || price == 0 || downPayment == null) return null;
    if (downPayment! < 100) return downPayment;
    return (downPayment! / price!) * 100;
  }

  bool get hasPitiComponents =>
      propertyTax != null ||
      homeInsurance != null ||
      mortgageInsurance != null ||
      monthlyExpenses != null;

  /// Resolves the dollar amount of a down payment from [downPayment]
  /// (`< 100` treated as percent of [price], `>= 100` treated as flat dollars),
  /// or falls back to `price - loanAmount` when both are available.
  static double? resolveDownPaymentDollars({
    double? downPayment,
    double? price,
    double? loanAmount,
  }) {
    if (downPayment != null) {
      if (downPayment < 100) {
        return price != null ? price * (downPayment / 100) : null;
      }
      return downPayment;
    }
    if (price != null && loanAmount != null && price > loanAmount) {
      return price - loanAmount;
    }
    return null;
  }

  /// Formats a down payment for UI/reports/NLP without treating a `< 100`
  /// percentage as literal dollars.
  static String formatDownPaymentDisplay({
    double? downPayment,
    double? price,
    double? loanAmount,
    bool showDecimals = true,
  }) {
    if (downPayment != null) {
      if (downPayment < 100) {
        final pct = CurrencyFormatter.formatPercent(downPayment, decimals: 2);
        if (price != null && price > 0) {
          final dollars = CurrencyFormatter.formatCurrency(
            price * (downPayment / 100),
            showDecimals: showDecimals,
          );
          return '$dollars ($pct)';
        }
        return pct;
      }
      return CurrencyFormatter.formatCurrency(
        downPayment,
        showDecimals: showDecimals,
      );
    }
    final inferred = resolveDownPaymentDollars(
      price: price,
      loanAmount: loanAmount,
    );
    if (inferred != null) {
      return CurrencyFormatter.formatCurrency(
        inferred,
        showDecimals: showDecimals,
      );
    }
    return CurrencyFormatter.formatCurrency(0, showDecimals: showDecimals);
  }

  double get cashToClose {
    var total = closingCosts.total + closingCosts.initialEscrow;
    final dpDollars = resolveDownPaymentDollars(
      downPayment: downPayment,
      price: price,
      loanAmount: loanAmount,
    );
    if (dpDollars != null) {
      total += math.max(0.0, dpDollars);
    }
    return total;
  }

  double get pitiPayment {
    if (payment == null) return 0;
    return payment! +
        ((propertyTax ?? 0) / 12) +
        ((homeInsurance ?? 0) / 12) +
        ((mortgageInsurance ?? 0) / 12) +
        (monthlyExpenses ?? 0);
  }

  double get interestOnlyPayment {
    if (loanAmount == null || interestRate == null) return 0;
    final monthlyRate = interestRate! / 100 / 12;
    return loanAmount! * monthlyRate;
  }

  double get monthlyEscrowExpenses {
    return ((propertyTax ?? 0) / 12) +
        ((homeInsurance ?? 0) / 12) +
        ((mortgageInsurance ?? 0) / 12) +
        (monthlyExpenses ?? 0);
  }

  double? get displayPayment {
    if (payment == null) return null;
    return switch (displayMode) {
      PaymentDisplayMode.standardPI ||
      PaymentDisplayMode.interestOnly => payment,
      PaymentDisplayMode.piti => pitiPayment,
    };
  }
}
