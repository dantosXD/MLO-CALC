import 'package:flutter/material.dart';
import 'package:loan_ranger/src/core/models/calculation_history.dart';
import 'package:loan_ranger/src/core/scenarios/scenario_catalog.dart';
import 'package:loan_ranger/src/core/utils/decimal_utils.dart';
import 'package:loan_ranger/src/core/utils/type_utils.dart';
import 'package:loan_ranger/src/core/validators/financial_validators.dart';
import 'package:loan_ranger/src/features/calculator/application/controllers/history_controller.dart';
import 'package:loan_ranger/src/features/calculator/application/states/loan_quote_state.dart';
import 'package:loan_ranger/src/features/calculator/domain/models/calculation_result.dart';
import 'package:loan_ranger/src/features/calculator/domain/models/calculator_state.dart';
import 'package:loan_ranger/src/features/calculator/domain/models/closing_costs.dart';
import 'package:loan_ranger/src/features/calculator/domain/models/qualification_result.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/core_calculation_service.dart';
import 'package:loan_ranger/src/features/share/domain/models/shared_calculator_link.dart';

enum LoanQuoteField {
  loanAmount,
  interestRate,
  termYears,
  payment,
  price,
  downPayment,
  propertyTax,
  homeInsurance,
  mortgageInsurance,
  monthlyExpenses,
}

enum _ManualVar { loanAmount, interestRate, termYears, payment }

class LoanQuoteController with ChangeNotifier {
  LoanQuoteController({
    required CoreCalculationService coreCalculationService,
    required HistoryController historyController,
  }) : _coreCalculationService = coreCalculationService,
       _historyController = historyController;

  final CoreCalculationService _coreCalculationService;
  final HistoryController _historyController;

  LoanQuoteState _state = const LoanQuoteState();
  final Set<_ManualVar> _manualVariables = <_ManualVar>{};
  final List<_ManualVar> _manualInputOrder = <_ManualVar>[];

  LoanQuoteState get state => _state;
  String? get inputError => _state.calculationError;
  double? get presentedValue => _state.presentedValue;

  double? get loanAmount => _state.loanAmount;
  double? get interestRate => _state.interestRate;
  double? get termYears => _state.termYears;
  double? get payment => _state.payment;
  double? get price => _state.price;
  double? get downPayment => _state.downPayment;
  double? get downPaymentPercentage => _state.downPaymentPercentage;
  double? get propertyTax => _state.propertyTax;
  double? get homeInsurance => _state.homeInsurance;
  double? get mortgageInsurance => _state.mortgageInsurance;
  double? get monthlyExpenses => _state.monthlyExpenses;
  ClosingCosts get closingCosts => _state.closingCosts;
  bool get isInterestOnly => _state.isInterestOnly;
  PaymentDisplayMode get displayMode => _state.displayMode;
  bool get hasPitiComponents => _state.hasPitiComponents;
  double? get displayPayment => _state.displayPayment;
  double get cashToClose => _state.cashToClose;
  double get pitiPayment => _state.pitiPayment;
  double get interestOnlyPayment => _state.interestOnlyPayment;
  double get monthlyEscrowExpenses => _state.monthlyEscrowExpenses;

  void assignInput(LoanQuoteField field, {double? value}) {
    switch (field) {
      case LoanQuoteField.loanAmount:
        setLoanAmount(value: value);
        break;
      case LoanQuoteField.interestRate:
        setInterestRate(value: value);
        break;
      case LoanQuoteField.termYears:
        setTermYears(value: value);
        break;
      case LoanQuoteField.payment:
        setPayment(value: value);
        break;
      case LoanQuoteField.price:
        setPrice(value: value);
        break;
      case LoanQuoteField.downPayment:
        setDownPayment(value: value);
        break;
      case LoanQuoteField.propertyTax:
        setPropertyTax(value: value);
        break;
      case LoanQuoteField.homeInsurance:
        setHomeInsurance(value: value);
        break;
      case LoanQuoteField.mortgageInsurance:
        setMortgageInsurance(value: value);
        break;
      case LoanQuoteField.monthlyExpenses:
        setMonthlyExpenses(value: value);
        break;
    }
  }

  void clearField(LoanQuoteField field) {
    switch (field) {
      case LoanQuoteField.loanAmount:
        clearLoanAmount();
        break;
      case LoanQuoteField.interestRate:
        clearInterestRate();
        break;
      case LoanQuoteField.termYears:
        clearTermYears();
        break;
      case LoanQuoteField.payment:
        clearPayment();
        break;
      case LoanQuoteField.price:
        setPrice(value: null);
        break;
      case LoanQuoteField.downPayment:
        setDownPayment(value: null);
        break;
      case LoanQuoteField.propertyTax:
        setPropertyTax(value: null);
        break;
      case LoanQuoteField.homeInsurance:
        setHomeInsurance(value: null);
        break;
      case LoanQuoteField.mortgageInsurance:
        setMortgageInsurance(value: null);
        break;
      case LoanQuoteField.monthlyExpenses:
        setMonthlyExpenses(value: null);
        break;
    }
  }

  void hydrateFromSnapshot(CalculatorStateSnapshot snapshot) {
    _manualVariables.clear();
    _manualInputOrder.clear();
    final purchaseScenario = snapshot.scenarioById(
      ScenarioCatalog.purchaseQuoteId,
    );
    final metadata = purchaseScenario?.metadata ?? const <String, Object?>{};
    final rawMode = metadata['displayMode'] as String?;
    final restoredMode = PaymentDisplayMode.values.firstWhere(
      (m) => m.name == rawMode,
      orElse: () => PaymentDisplayMode.standardPI,
    );
    final restoredIo = metadata['isInterestOnly'] as bool? ?? false;
    final rawCosts = metadata['closingCosts'];
    ClosingCosts restoredCosts = const ClosingCosts();
    if (rawCosts is Map) {
      try {
        restoredCosts = ClosingCosts.fromJson(
          Map<String, dynamic>.from(rawCosts),
        );
      } catch (_) {}
    }

    _state = LoanQuoteState(
      loanAmount: snapshot.loanAmount,
      interestRate: snapshot.interestRate,
      termYears: snapshot.termYears,
      payment: snapshot.payment,
      price: snapshot.price,
      downPayment: snapshot.downPayment,
      propertyTax: snapshot.propertyTax,
      homeInsurance: snapshot.homeInsurance,
      mortgageInsurance: snapshot.mortgageInsurance,
      monthlyExpenses: snapshot.monthlyExpenses,
      closingCosts: restoredCosts,
      isInterestOnly: restoredIo,
      displayMode: restoredIo && restoredMode == PaymentDisplayMode.standardPI
          ? PaymentDisplayMode.interestOnly
          : restoredMode,
      presentedValue: purchaseScenario?.results['presentedValue'],
    );
    notifyListeners();
  }

  void hydrateFromSharedSetup(MainCalculatorSetupData setup) {
    _manualVariables.clear();
    _manualInputOrder.clear();

    final effectiveMode =
        setup.isInterestOnly &&
            setup.displayMode == PaymentDisplayMode.standardPI
        ? PaymentDisplayMode.interestOnly
        : setup.displayMode;

    var resolvedPayment = setup.payment;
    if (resolvedPayment == null &&
        setup.loanAmount != null &&
        setup.interestRate != null &&
        setup.termYears != null) {
      final result = _coreCalculationService.calculatePayment(
        loanAmount: setup.loanAmount!,
        interestRate: setup.interestRate!,
        termYears: setup.termYears!,
        interestOnly: setup.isInterestOnly,
      );
      if (result case CalcSuccess(:final value)) {
        resolvedPayment = value;
      }
    }

    final nextState = LoanQuoteState(
      loanAmount: setup.loanAmount,
      interestRate: setup.interestRate,
      termYears: setup.termYears,
      payment: resolvedPayment,
      price: setup.price,
      downPayment: setup.downPayment,
      propertyTax: setup.propertyTax,
      homeInsurance: setup.homeInsurance,
      mortgageInsurance: setup.mortgageInsurance,
      monthlyExpenses: setup.monthlyExpenses,
      closingCosts: setup.closingCosts,
      isInterestOnly: setup.isInterestOnly,
      displayMode: effectiveMode,
    );

    final presented =
        setup.presentedValue ??
        nextState.displayPayment ??
        resolvedPayment ??
        setup.loanAmount ??
        setup.price;

    _state = nextState.copyWith(presentedValue: presented);
    notifyListeners();
  }

  void restoreFromHistoryEntry(CalculationEntry entry) {
    final inputs = entry.inputs;
    final results = entry.results;
    _manualVariables.clear();
    _manualInputOrder.clear();
    final restoredPayment =
        TypeUtils.toDouble(results['payment']) ??
        TypeUtils.toDouble(results['monthlyPiPayment']) ??
        TypeUtils.toDouble(inputs['payment']);
    final restoredLoanAmount =
        TypeUtils.toDouble(inputs['loanAmount']) ??
        TypeUtils.toDouble(results['loanAmount']) ??
        TypeUtils.toDouble(results['maxLoanAmount']);
    _state = LoanQuoteState(
      loanAmount: restoredLoanAmount,
      interestRate:
          TypeUtils.toDouble(inputs['interestRate']) ??
          TypeUtils.toDouble(results['interestRate']),
      termYears:
          TypeUtils.toDouble(inputs['termYears']) ??
          TypeUtils.toDouble(results['termYears']),
      payment: restoredPayment,
      price: TypeUtils.toDouble(inputs['price']),
      downPayment: TypeUtils.toDouble(inputs['downPayment']),
      propertyTax: TypeUtils.toDouble(inputs['propertyTax']),
      homeInsurance: TypeUtils.toDouble(inputs['homeInsurance']),
      mortgageInsurance: TypeUtils.toDouble(inputs['mortgageInsurance']),
      monthlyExpenses: TypeUtils.toDouble(inputs['monthlyExpenses']),
      presentedValue:
          restoredPayment ??
          TypeUtils.toDouble(results['loanAmount']) ??
          TypeUtils.toDouble(results['maxLoanAmount']) ??
          restoredLoanAmount,
      isInterestOnly: false,
      displayMode: PaymentDisplayMode.standardPI,
    );
    notifyListeners();
  }

  void presentValue(double value) {
    _state = _state.copyWith(presentedValue: value);
    notifyListeners();
  }

  void setLoanAmount({double? value, bool syncPurchaseTriangle = true}) {
    if (!_validateValue(value, FinancialValidators.validateLoanAmount)) return;
    if (value == null) {
      _state = _state.copyWith(
        clearLoanAmount: true,
        clearCalculationError: true,
      );
      _unregisterManualInput(_ManualVar.loanAmount);
    } else {
      double? derivedDownPayment;
      double? derivedPrice;
      if (syncPurchaseTriangle) {
        if (_state.price != null) {
          if (value <= _state.price!) {
            derivedDownPayment = _deriveDownPaymentFromPriceAndLoan(
              price: _state.price!,
              loanAmount: value,
            );
          }
        } else if (_state.downPayment != null) {
          derivedPrice = _derivePriceFromLoanAndDownPayment(
            loanAmount: value,
            downPayment: _state.downPayment!,
          );
        }
      }
      _state = _state.copyWith(
        loanAmount: value,
        downPayment: derivedDownPayment,
        price: derivedPrice,
        clearCalculationError: true,
      );
      _registerManualInput(_ManualVar.loanAmount);
    }

    if (!_manualVariables.contains(_ManualVar.payment)) {
      _state = _state.copyWith(clearPayment: true);
      _unregisterManualInput(_ManualVar.payment);
    }

    final didCalculate = calculate();
    if (!didCalculate) {
      notifyListeners();
    }
  }

  void setInterestRate({double? value}) {
    if (!_validateValue(value, FinancialValidators.validateInterestRate)) {
      return;
    }
    if (value == null) {
      _state = _state.copyWith(
        clearInterestRate: true,
        clearCalculationError: true,
      );
      _unregisterManualInput(_ManualVar.interestRate);
    } else {
      _state = _state.copyWith(
        interestRate: value,
        clearCalculationError: true,
      );
      _registerManualInput(_ManualVar.interestRate);
    }

    if (!_manualVariables.contains(_ManualVar.payment)) {
      _state = _state.copyWith(clearPayment: true);
      _unregisterManualInput(_ManualVar.payment);
    }

    final didCalculate = calculate();
    if (!didCalculate) {
      notifyListeners();
    }
  }

  void setTermYears({double? value}) {
    if (!_validateValue(value, FinancialValidators.validateTermYears)) return;
    if (value == null) {
      _state = _state.copyWith(
        clearTermYears: true,
        clearCalculationError: true,
      );
      _unregisterManualInput(_ManualVar.termYears);
    } else {
      _state = _state.copyWith(termYears: value, clearCalculationError: true);
      _registerManualInput(_ManualVar.termYears);
    }

    if (!_manualVariables.contains(_ManualVar.payment)) {
      _state = _state.copyWith(clearPayment: true);
      _unregisterManualInput(_ManualVar.payment);
    }

    final didCalculate = calculate();
    if (!didCalculate) {
      notifyListeners();
    }
  }

  void setPayment({double? value}) {
    if (!_validateValue(value, FinancialValidators.validatePayment)) return;
    if (value == null) {
      _state = _state.copyWith(clearPayment: true, clearCalculationError: true);
      _unregisterManualInput(_ManualVar.payment);
    } else {
      _state = _state.copyWith(payment: value, clearCalculationError: true);
      _registerManualInput(_ManualVar.payment);
    }

    if (!_manualVariables.contains(_ManualVar.loanAmount)) {
      _state = _state.copyWith(clearLoanAmount: true);
      _unregisterManualInput(_ManualVar.loanAmount);
    }

    final didCalculate = calculate();
    if (!didCalculate) {
      notifyListeners();
    }
  }

  void setPrice({double? value}) {
    if (!_validateValue(value, FinancialValidators.validatePrice)) return;
    if (value == null) {
      _state = _state.copyWith(clearPrice: true, clearCalculationError: true);
      notifyListeners();
      return;
    }

    _state = _state.copyWith(price: value, clearCalculationError: true);
    bool didCalculate = false;
    if (_state.downPayment != null) {
      didCalculate = _calculateLoanAmountFromPrice();
    } else if (_state.loanAmount != null && _state.loanAmount! <= value) {
      final derivedDown = _deriveDownPaymentFromPriceAndLoan(
        price: value,
        loanAmount: _state.loanAmount!,
      );
      _state = _state.copyWith(
        downPayment: derivedDown,
        clearCalculationError: true,
      );
      didCalculate = calculate();
    }
    if (!didCalculate) {
      notifyListeners();
    }
  }

  void setDownPayment({double? value}) {
    if (value != null) {
      final validation = FinancialValidators.validateDownPayment(
        value,
        _state.price,
      );
      if (!validation.isValid) {
        _state = _state.copyWith(calculationError: validation.errorMessage);
        notifyListeners();
        return;
      }
    }
    if (value == null) {
      _state = _state.copyWith(
        clearDownPayment: true,
        clearCalculationError: true,
      );
      notifyListeners();
      return;
    }

    _state = _state.copyWith(downPayment: value, clearCalculationError: true);
    bool didCalculate = false;
    if (_state.price != null) {
      didCalculate = _calculateLoanAmountFromPrice();
    } else if (_state.loanAmount != null) {
      final candidatePrice = _rawDerivedPriceFromLoanAndDownPayment(
        loanAmount: _state.loanAmount!,
        downPayment: value,
      );
      if (candidatePrice != null) {
        final priceValidation = FinancialValidators.validatePrice(
          candidatePrice,
        );
        if (!priceValidation.isValid) {
          _state = _state.copyWith(
            calculationError: priceValidation.errorMessage,
          );
          notifyListeners();
          return;
        }
        _state = _state.copyWith(
          price: candidatePrice,
          clearCalculationError: true,
        );
      }
      didCalculate = calculate();
    }
    if (!didCalculate) {
      notifyListeners();
    }
  }

  void setPropertyTax({double? value}) {
    if (value != null) {
      final validation = FinancialValidators.validatePropertyTax(value);
      if (!validation.isValid) {
        _state = _state.copyWith(calculationError: validation.errorMessage);
        notifyListeners();
        return;
      }
    }
    _state = value == null
        ? _state.copyWith(clearPropertyTax: true, clearCalculationError: true)
        : _state.copyWith(propertyTax: value, clearCalculationError: true);
    notifyListeners();
  }

  void setHomeInsurance({double? value}) {
    if (value != null) {
      final validation = FinancialValidators.validateInsurance(value);
      if (!validation.isValid) {
        _state = _state.copyWith(calculationError: validation.errorMessage);
        notifyListeners();
        return;
      }
    }
    _state = value == null
        ? _state.copyWith(clearHomeInsurance: true, clearCalculationError: true)
        : _state.copyWith(homeInsurance: value, clearCalculationError: true);
    notifyListeners();
  }

  void setMortgageInsurance({double? value}) {
    if (value != null) {
      final validation = FinancialValidators.validateInsurance(value);
      if (!validation.isValid) {
        _state = _state.copyWith(calculationError: validation.errorMessage);
        notifyListeners();
        return;
      }
    }
    _state = value == null
        ? _state.copyWith(
            clearMortgageInsurance: true,
            clearCalculationError: true,
          )
        : _state.copyWith(
            mortgageInsurance: value,
            clearCalculationError: true,
          );
    notifyListeners();
  }

  void setMonthlyExpenses({double? value}) {
    if (value != null) {
      final validation = FinancialValidators.validateMonthlyExpenses(value);
      if (!validation.isValid) {
        _state = _state.copyWith(calculationError: validation.errorMessage);
        notifyListeners();
        return;
      }
    }
    _state = value == null
        ? _state.copyWith(
            clearMonthlyExpenses: true,
            clearCalculationError: true,
          )
        : _state.copyWith(monthlyExpenses: value, clearCalculationError: true);
    notifyListeners();
  }

  void updateClosingCosts(ClosingCosts costs) {
    _state = _state.copyWith(closingCosts: costs);
    notifyListeners();
  }

  void estimateClosingCosts() {
    if (_state.loanAmount == null) return;
    final hasPrice = _state.price != null && _state.price! > 0;
    _state = _state.copyWith(
      closingCosts: ClosingCosts.estimate(
        loanAmount: _state.loanAmount!,
        price: hasPrice ? _state.price! : _state.loanAmount!,
        includeOwnerTitle: hasPrice,
      ),
    );
    notifyListeners();
  }

  void toggleInterestOnly() {
    final nextIo = !_state.isInterestOnly;
    final nextMode = nextIo
        ? PaymentDisplayMode.interestOnly
        : (_state.displayMode == PaymentDisplayMode.interestOnly
              ? PaymentDisplayMode.standardPI
              : _state.displayMode);

    _state = _state.copyWith(
      isInterestOnly: nextIo,
      displayMode: nextMode,
      clearCalculationError: true,
    );

    if (_state.loanAmount != null && _state.interestRate != null) {
      if (_state.termYears != null) {
        _calculatePayment();
        return;
      }
      if (nextIo) {
        final ioPayment = DecimalUtils.roundToCents(
          _state.loanAmount! * (_state.interestRate! / 100 / 12),
        );
        _state = _state.copyWith(payment: ioPayment, presentedValue: ioPayment);
        _unregisterManualInput(_ManualVar.payment);
      }
    }
    notifyListeners();
  }

  void cycleDisplayMode({bool reverse = false}) {
    final modes = <PaymentDisplayMode>[PaymentDisplayMode.standardPI];
    if (_state.loanAmount != null && _state.interestRate != null) {
      modes.add(PaymentDisplayMode.interestOnly);
    }
    if (_state.hasPitiComponents && _state.payment != null) {
      modes.add(PaymentDisplayMode.piti);
    }
    if (modes.length <= 1) return;

    final currentIndex = modes.indexOf(_state.displayMode);
    final nextIndex = reverse
        ? (currentIndex - 1 + modes.length) % modes.length
        : (currentIndex + 1) % modes.length;
    final nextMode = modes[nextIndex];
    final wasInterestOnly = _state.isInterestOnly;
    final isInterestOnlyMode = nextMode == PaymentDisplayMode.interestOnly;

    _state = _state.copyWith(
      displayMode: nextMode,
      isInterestOnly: isInterestOnlyMode,
    );

    if (wasInterestOnly != isInterestOnlyMode &&
        _state.loanAmount != null &&
        _state.interestRate != null) {
      if (_state.termYears != null) {
        _calculatePayment();
        return;
      }
      if (isInterestOnlyMode) {
        final ioPayment = DecimalUtils.roundToCents(
          _state.loanAmount! * (_state.interestRate! / 100 / 12),
        );
        _state = _state.copyWith(payment: ioPayment, presentedValue: ioPayment);
        _unregisterManualInput(_ManualVar.payment);
        notifyListeners();
        return;
      }
    }

    final activeDisplayPayment = _state.displayPayment;
    if (activeDisplayPayment != null) {
      _state = _state.copyWith(
        presentedValue: DecimalUtils.roundToCents(activeDisplayPayment),
      );
    }
    notifyListeners();
  }

  void clearLoanAmount() {
    _state = _state.copyWith(
      clearLoanAmount: true,
      clearCalculationError: true,
    );
    _unregisterManualInput(_ManualVar.loanAmount);
    final didCalculate = calculate();
    if (!didCalculate) {
      notifyListeners();
    }
  }

  void clearInterestRate() {
    _state = _state.copyWith(
      clearInterestRate: true,
      clearCalculationError: true,
    );
    _unregisterManualInput(_ManualVar.interestRate);
    final didCalculate = calculate();
    if (!didCalculate) {
      notifyListeners();
    }
  }

  void clearTermYears() {
    _state = _state.copyWith(clearTermYears: true, clearCalculationError: true);
    _unregisterManualInput(_ManualVar.termYears);
    final didCalculate = calculate();
    if (!didCalculate) {
      notifyListeners();
    }
  }

  void clearPayment() {
    _state = _state.copyWith(clearPayment: true, clearCalculationError: true);
    _unregisterManualInput(_ManualVar.payment);
    final didCalculate = calculate();
    if (!didCalculate) {
      notifyListeners();
    }
  }

  void clearAll() {
    _manualVariables.clear();
    _manualInputOrder.clear();
    _state = const LoanQuoteState();
    notifyListeners();
  }

  bool calculate() {
    if (_manualInputOrder.length == 3) {
      final provided = _manualInputOrder.toSet();
      _ManualVar? target;
      for (final candidate in _ManualVar.values) {
        if (!provided.contains(candidate)) {
          target = candidate;
          break;
        }
      }
      if (target != null) {
        switch (target) {
          case _ManualVar.payment:
            if (_state.loanAmount != null &&
                _state.interestRate != null &&
                _state.termYears != null) {
              _calculatePayment();
              return true;
            }
            break;
          case _ManualVar.loanAmount:
            if (_state.payment != null &&
                _state.interestRate != null &&
                _state.termYears != null) {
              _calculateLoanAmount();
              return true;
            }
            break;
          case _ManualVar.interestRate:
            if (_state.loanAmount != null &&
                _state.payment != null &&
                _state.termYears != null) {
              _calculateInterestRate();
              return true;
            }
            break;
          case _ManualVar.termYears:
            if (_state.loanAmount != null &&
                _state.interestRate != null &&
                _state.payment != null) {
              _calculateTerm();
              return true;
            }
            break;
        }
      }
    }

    if (_state.loanAmount != null &&
        _state.interestRate != null &&
        _state.termYears != null &&
        _state.payment == null) {
      _calculatePayment();
      return true;
    }
    if (_state.payment != null &&
        _state.interestRate != null &&
        _state.termYears != null &&
        _state.loanAmount == null) {
      _calculateLoanAmount();
      return true;
    }
    if (_state.loanAmount != null &&
        _state.payment != null &&
        _state.termYears != null &&
        _state.interestRate == null) {
      _calculateInterestRate();
      return true;
    }
    if (_state.loanAmount != null &&
        _state.interestRate != null &&
        _state.payment != null &&
        _state.termYears == null) {
      _calculateTerm();
      return true;
    }
    return false;
  }

  void calculateInterestRate() {
    _calculateInterestRate();
  }

  void calculateTerm() {
    _calculateTerm();
  }

  void calculateLoanAmount() {
    _calculateLoanAmount();
  }

  void applyQualificationResult(QualificationResult outcome) {
    _state = _state.copyWith(
      loanAmount: outcome.loanAmount,
      payment: outcome.monthlyPiPayment,
      clearCalculationError: true,
      presentedValue: outcome.loanAmount,
    );
    _unregisterManualInput(_ManualVar.loanAmount);
    _unregisterManualInput(_ManualVar.payment);
    notifyListeners();
  }

  bool _validateValue(
    double? value,
    ValidationResult Function(double) validator,
  ) {
    if (value != null) {
      final validation = validator(value);
      if (!validation.isValid) {
        _state = _state.copyWith(calculationError: validation.errorMessage);
        notifyListeners();
        return false;
      }
    }
    return true;
  }

  void _registerManualInput(_ManualVar variable) {
    _manualVariables.add(variable);
    _manualInputOrder.remove(variable);
    _manualInputOrder.add(variable);
    if (_manualInputOrder.length > 3) {
      _manualInputOrder.removeAt(0);
    }
  }

  void _unregisterManualInput(_ManualVar variable) {
    _manualVariables.remove(variable);
    _manualInputOrder.remove(variable);
  }

  double _deriveDownPaymentFromPriceAndLoan({
    required double price,
    required double loanAmount,
  }) {
    final diff = DecimalUtils.roundToCents(price - loanAmount);
    if (diff <= 0) return 0.0;
    if (diff >= 100) return diff;
    return (diff / price) * 100;
  }

  double? _rawDerivedPriceFromLoanAndDownPayment({
    required double loanAmount,
    required double downPayment,
  }) {
    if (downPayment < 100) {
      if (downPayment < 0 || downPayment >= 100) return null;
      return DecimalUtils.roundToCents(loanAmount / (1 - downPayment / 100));
    }
    return DecimalUtils.roundToCents(loanAmount + downPayment);
  }

  double? _derivePriceFromLoanAndDownPayment({
    required double loanAmount,
    required double downPayment,
  }) {
    final derived = _rawDerivedPriceFromLoanAndDownPayment(
      loanAmount: loanAmount,
      downPayment: downPayment,
    );
    if (derived == null) return null;
    if (!FinancialValidators.validatePrice(derived).isValid) return null;
    return derived;
  }

  bool _calculateLoanAmountFromPrice() {
    if (_state.price == null || _state.downPayment == null) {
      return false;
    }

    final dpValidation = FinancialValidators.validateDownPayment(
      _state.downPayment!,
      _state.price,
    );
    if (!dpValidation.isValid) {
      _state = _state.copyWith(calculationError: dpValidation.errorMessage);
      return false;
    }

    final downPaymentAmount = _state.downPayment! < 100
        ? _state.price! * (_state.downPayment! / 100)
        : _state.downPayment!;
    final derivedLoan = _state.price! - downPaymentAmount;
    final loanValidation = FinancialValidators.validateLoanAmount(derivedLoan);
    if (!loanValidation.isValid) {
      _state = _state.copyWith(calculationError: loanValidation.errorMessage);
      return false;
    }

    _state = _state.copyWith(
      loanAmount: derivedLoan,
      clearPayment: true,
      clearCalculationError: true,
    );
    _unregisterManualInput(_ManualVar.payment);
    _registerManualInput(_ManualVar.loanAmount);
    return calculate();
  }

  void _calculatePayment() {
    if (_state.loanAmount == null ||
        _state.interestRate == null ||
        _state.termYears == null) {
      return;
    }

    final result = _coreCalculationService.calculatePayment(
      loanAmount: _state.loanAmount!,
      interestRate: _state.interestRate!,
      termYears: _state.termYears!,
      interestOnly: _state.isInterestOnly,
    );

    switch (result) {
      case CalcFailure(:final error):
        _state = _state.copyWith(calculationError: error);
        notifyListeners();
        return;
      case CalcSuccess(:final value):
        final nextState = _state.copyWith(
          payment: value,
          clearCalculationError: true,
        );
        _state = nextState.copyWith(
          presentedValue: DecimalUtils.roundToCents(
            nextState.displayPayment ?? value,
          ),
        );
        _unregisterManualInput(_ManualVar.payment);
        _historyController.addQuoteEntry(
          type: CalculationEntryType.payment,
          loanAmount: _state.loanAmount,
          interestRate: _state.interestRate,
          termYears: _state.termYears,
          payment: _state.payment,
          propertyTax: _state.propertyTax,
          homeInsurance: _state.homeInsurance,
          mortgageInsurance: _state.mortgageInsurance,
          monthlyExpenses: _state.monthlyExpenses,
          price: _state.price,
          downPayment: _state.downPayment,
        );
        notifyListeners();
    }
  }

  void _calculateLoanAmount() {
    if (_state.payment == null ||
        _state.interestRate == null ||
        _state.termYears == null) {
      return;
    }

    final result = _coreCalculationService.calculateLoanAmount(
      payment: _state.payment!,
      interestRate: _state.interestRate!,
      termYears: _state.termYears!,
    );

    switch (result) {
      case CalcFailure(:final error):
        _state = _state.copyWith(calculationError: error);
        notifyListeners();
        return;
      case CalcSuccess(:final value):
        double? derivedDownPayment;
        double? derivedPrice;
        if (_state.price != null) {
          if (value <= _state.price!) {
            derivedDownPayment = _deriveDownPaymentFromPriceAndLoan(
              price: _state.price!,
              loanAmount: value,
            );
          }
        } else if (_state.downPayment != null) {
          derivedPrice = _derivePriceFromLoanAndDownPayment(
            loanAmount: value,
            downPayment: _state.downPayment!,
          );
        }
        _state = _state.copyWith(
          loanAmount: value,
          downPayment: derivedDownPayment,
          price: derivedPrice,
          clearCalculationError: true,
          presentedValue: value,
        );
        _unregisterManualInput(_ManualVar.loanAmount);
        _historyController.addQuoteEntry(
          type: CalculationEntryType.loanAmount,
          loanAmount: _state.loanAmount,
          interestRate: _state.interestRate,
          termYears: _state.termYears,
          payment: _state.payment,
          propertyTax: _state.propertyTax,
          homeInsurance: _state.homeInsurance,
          mortgageInsurance: _state.mortgageInsurance,
          monthlyExpenses: _state.monthlyExpenses,
          price: _state.price,
          downPayment: _state.downPayment,
        );
        notifyListeners();
    }
  }

  void _calculateTerm() {
    if (_state.loanAmount == null ||
        _state.payment == null ||
        _state.interestRate == null) {
      return;
    }

    final result = _coreCalculationService.calculateTerm(
      loanAmount: _state.loanAmount!,
      payment: _state.payment!,
      interestRate: _state.interestRate!,
    );

    switch (result) {
      case CalcFailure(:final error):
        _state = _state.copyWith(calculationError: error);
        notifyListeners();
        return;
      case CalcSuccess(:final value):
        _state = _state.copyWith(
          termYears: value,
          clearCalculationError: true,
          presentedValue: value,
        );
        _unregisterManualInput(_ManualVar.termYears);
        _historyController.addQuoteEntry(
          type: CalculationEntryType.term,
          loanAmount: _state.loanAmount,
          interestRate: _state.interestRate,
          termYears: _state.termYears,
          payment: _state.payment,
          propertyTax: _state.propertyTax,
          homeInsurance: _state.homeInsurance,
          mortgageInsurance: _state.mortgageInsurance,
          monthlyExpenses: _state.monthlyExpenses,
          price: _state.price,
          downPayment: _state.downPayment,
        );
        notifyListeners();
    }
  }

  void _calculateInterestRate() {
    if (_state.loanAmount == null ||
        _state.payment == null ||
        _state.termYears == null) {
      return;
    }

    final result = _coreCalculationService.solveInterestRate(
      loanAmount: _state.loanAmount!,
      payment: _state.payment!,
      termYears: _state.termYears!,
    );

    switch (result) {
      case CalcFailure(:final error):
        _state = _state.copyWith(calculationError: error);
        notifyListeners();
        return;
      case CalcSuccess(:final value):
        _state = _state.copyWith(
          interestRate: value,
          clearCalculationError: true,
          presentedValue: value,
        );
        _unregisterManualInput(_ManualVar.interestRate);
        _historyController.addQuoteEntry(
          type: CalculationEntryType.interestRate,
          loanAmount: _state.loanAmount,
          interestRate: _state.interestRate,
          termYears: _state.termYears,
          payment: _state.payment,
          propertyTax: _state.propertyTax,
          homeInsurance: _state.homeInsurance,
          mortgageInsurance: _state.mortgageInsurance,
          monthlyExpenses: _state.monthlyExpenses,
          price: _state.price,
          downPayment: _state.downPayment,
        );
        notifyListeners();
    }
  }
}
