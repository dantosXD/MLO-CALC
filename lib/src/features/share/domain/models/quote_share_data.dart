import 'package:loan_ranger/src/core/models/calculation_history.dart';
import 'package:loan_ranger/src/core/models/loan_parameters_read_model.dart';
import 'package:loan_ranger/src/core/utils/formatters.dart';
import 'package:loan_ranger/src/features/calculator/application/states/loan_quote_state.dart';

class QuoteShareData {
  const QuoteShareData({
    required this.loanAmount,
    required this.interestRate,
    required this.termYears,
    required this.piPayment,
    required this.pitiPayment,
    required this.monthlyTax,
    required this.monthlyInsurance,
    required this.monthlyMortgageInsurance,
    required this.monthlyHoa,
    required this.cashToClose,
    required this.price,
    required this.downPayment,
    this.calculatorLink,
  });

  final double? loanAmount;
  final double? interestRate;
  final double? termYears;
  final double? piPayment;
  final double? pitiPayment;
  final double? monthlyTax;
  final double? monthlyInsurance;
  final double? monthlyMortgageInsurance;
  final double? monthlyHoa;
  final double? cashToClose;
  final double? price;
  final double? downPayment;
  final String? calculatorLink;

  static QuoteShareData fromCalculatorProvider(
    LoanParametersReadModel provider, {
    String? calculatorLink,
  }) {
    final monthlyTax = (provider.propertyTax ?? 0) / 12;
    final monthlyInsurance = (provider.homeInsurance ?? 0) / 12;
    final monthlyMortgageInsurance = (provider.mortgageInsurance ?? 0) / 12;
    final monthlyHoa = provider.monthlyExpenses ?? 0;

    return QuoteShareData(
      loanAmount: provider.loanAmount,
      interestRate: provider.interestRate,
      termYears: provider.termYears,
      piPayment: provider.payment,
      pitiPayment: provider.pitiPayment,
      monthlyTax: monthlyTax == 0 ? null : monthlyTax,
      monthlyInsurance: monthlyInsurance == 0 ? null : monthlyInsurance,
      monthlyMortgageInsurance: monthlyMortgageInsurance == 0
          ? null
          : monthlyMortgageInsurance,
      monthlyHoa: monthlyHoa == 0 ? null : monthlyHoa,
      cashToClose: provider.cashToClose > 0 ? provider.cashToClose : null,
      price: provider.price,
      downPayment: provider.downPayment,
      calculatorLink: calculatorLink,
    );
  }

  static QuoteShareData fromCalculationEntry(
    CalculationEntry entry, {
    String? calculatorLink,
  }) {
    final monthlyTax = ((entry.propertyTax ?? 0) / 12);
    final monthlyInsurance = ((entry.homeInsurance ?? 0) / 12);
    final monthlyMortgageInsurance = ((entry.mortgageInsurance ?? 0) / 12);
    final monthlyHoa = (entry.monthlyExpenses ?? 0);

    return QuoteShareData(
      loanAmount: entry.loanAmount,
      interestRate: entry.interestRate,
      termYears: entry.termYears,
      piPayment: entry.monthlyPayment,
      pitiPayment: entry.pitiPayment,
      monthlyTax: monthlyTax == 0 ? null : monthlyTax,
      monthlyInsurance: monthlyInsurance == 0 ? null : monthlyInsurance,
      monthlyMortgageInsurance: monthlyMortgageInsurance == 0
          ? null
          : monthlyMortgageInsurance,
      monthlyHoa: monthlyHoa == 0 ? null : monthlyHoa,
      cashToClose: null,
      price: entry.price,
      downPayment: entry.downPayment,
      calculatorLink: calculatorLink,
    );
  }

  Map<String, String> toTokenMap({
    String? borrowerName,
    String? scenarioName,
    Map<String, String>? mloTokens,
  }) {
    final Map<String, String> tokens = <String, String>{};

    tokens['borrower_name'] = borrowerName ?? '';
    tokens['scenario_name'] = scenarioName ?? '';

    tokens['loan_amount'] = loanAmount != null
        ? CurrencyFormatter.formatCurrency(loanAmount, showDecimals: false)
        : '';
    tokens['interest_rate'] = interestRate != null
        ? CurrencyFormatter.formatPercent(interestRate, decimals: 3)
        : '';
    tokens['term_years'] = termYears != null
        ? CurrencyFormatter.formatYears(termYears)
        : '';

    tokens['pi_payment'] = piPayment != null
        ? CurrencyFormatter.formatCurrency(piPayment)
        : '';
    tokens['piti_payment'] = pitiPayment != null
        ? CurrencyFormatter.formatCurrency(pitiPayment)
        : '';

    tokens['monthly_tax'] = monthlyTax != null
        ? CurrencyFormatter.formatCurrency(monthlyTax)
        : '';
    tokens['monthly_insurance'] = monthlyInsurance != null
        ? CurrencyFormatter.formatCurrency(monthlyInsurance)
        : '';
    tokens['monthly_mi'] = monthlyMortgageInsurance != null
        ? CurrencyFormatter.formatCurrency(monthlyMortgageInsurance)
        : '';
    tokens['monthly_hoa'] = monthlyHoa != null
        ? CurrencyFormatter.formatCurrency(monthlyHoa)
        : '';

    tokens['cash_to_close'] = cashToClose != null
        ? CurrencyFormatter.formatCurrency(cashToClose)
        : '';

    tokens['price'] = price != null
        ? CurrencyFormatter.formatCurrency(price, showDecimals: false)
        : '';
    // Stored down payment is a percent when < 100 (see LoanQuoteState).
    final resolvedDp = LoanQuoteState.resolveDownPaymentDollars(
      downPayment: downPayment,
      price: price,
      loanAmount: loanAmount,
    );
    tokens['down_payment'] = resolvedDp != null
        ? CurrencyFormatter.formatCurrency(resolvedDp, showDecimals: false)
        : downPayment != null
        ? CurrencyFormatter.formatPercent(downPayment, decimals: 2)
        : '';

    // MLO identity tokens (populated from MloProfileProvider if provided)
    tokens['mlo_name'] = mloTokens?['mlo_name'] ?? '';
    tokens['mlo_nmls'] = mloTokens?['mlo_nmls'] ?? '';
    tokens['mlo_company'] = mloTokens?['mlo_company'] ?? '';
    tokens['mlo_phone'] = mloTokens?['mlo_phone'] ?? '';
    tokens['mlo_email'] = mloTokens?['mlo_email'] ?? '';

    tokens['disclaimer'] =
        mloTokens?['disclaimer'] ??
        'Estimates only. Not a loan offer. Taxes/insurance/MI may vary.';
    tokens['calculator_link'] = calculatorLink ?? '';

    return tokens;
  }
}
