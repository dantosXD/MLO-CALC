import 'package:loan_ranger/src/core/models/qualifying_ratio.dart';
import 'package:loan_ranger/src/core/navigation/feature_catalog.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/calculator_provider.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/layout_preference_provider.dart';
import 'package:loan_ranger/src/features/calculator/domain/models/closing_costs.dart';
import 'package:loan_ranger/src/features/calculator/domain/models/escrow_unit.dart';

/// Identifies every shareable calculator in MLO-Calc.
enum SharedCalculatorKind {
  calculator('calculator', 'Mortgage Calculator', FeatureCatalog.calculatorId),
  amortization(
    'amortization',
    'Amortization Schedule',
    FeatureCatalog.amortizationId,
  ),
  qualification(
    'qualification',
    'Qualification Calculator',
    FeatureCatalog.qualificationId,
  ),
  analysis('analysis', 'Loan Analysis', FeatureCatalog.analysisId),
  buydown('buydown', 'Temporary Buydown', FeatureCatalog.buydownId),
  refinance('refinance', 'Refinance Analyzer', FeatureCatalog.refinanceId),
  rentVsBuy('rent_vs_buy', 'Rent vs Buy', FeatureCatalog.rentVsBuyId),
  secondLien('second_lien', 'Second Lien', FeatureCatalog.secondLienId),
  income('income', 'Income Calculator', FeatureCatalog.incomeId),
  options('options', 'Options Builder', FeatureCatalog.optionsId),
  arm('arm', 'ARM Wizard', 'arm');

  const SharedCalculatorKind(this.id, this.displayName, this.featureId);

  final String id;
  final String displayName;
  final String featureId;

  bool get isPrimaryTab => switch (this) {
    SharedCalculatorKind.calculator ||
    SharedCalculatorKind.amortization ||
    SharedCalculatorKind.qualification ||
    SharedCalculatorKind.analysis => true,
    _ => false,
  };

  static SharedCalculatorKind? fromId(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final kind in SharedCalculatorKind.values) {
      if (kind.id == id) return kind;
    }
    return null;
  }

  static SharedCalculatorKind? fromFeatureId(String? featureId) {
    if (featureId == null || featureId.isEmpty) return null;
    for (final kind in SharedCalculatorKind.values) {
      if (kind.featureId == featureId) return kind;
    }
    return null;
  }
}

/// Complete stateless setup for the main Calculator, Amortization,
/// Qualification, and Analysis tabs.
class MainCalculatorSetupData {
  const MainCalculatorSetupData({
    this.price,
    this.downPayment,
    this.loanAmount,
    this.interestRate,
    this.termYears,
    this.payment,
    this.propertyTax,
    this.homeInsurance,
    this.mortgageInsurance,
    this.monthlyExpenses,
    this.isInterestOnly = false,
    this.displayMode = PaymentDisplayMode.standardPI,
    this.closingCosts = const ClosingCosts(),
    this.presentedValue,
    this.annualIncome,
    this.monthlyDebt,
    this.qualRatio1,
    this.qualRatio2,
    this.layout,
    this.escrowUnits,
    this.balloonYears,
  });

  final double? price;
  final double? downPayment;
  final double? loanAmount;
  final double? interestRate;
  final double? termYears;
  final double? payment;
  final double? propertyTax;
  final double? homeInsurance;
  final double? mortgageInsurance;
  final double? monthlyExpenses;
  final bool isInterestOnly;
  final PaymentDisplayMode displayMode;
  final ClosingCosts closingCosts;
  final double? presentedValue;
  final double? annualIncome;
  final double? monthlyDebt;
  final QualifyingRatio? qualRatio1;
  final QualifyingRatio? qualRatio2;
  final CalculatorLayout? layout;
  final EscrowUnitPreferences? escrowUnits;
  final double? balloonYears;

  factory MainCalculatorSetupData.fromProviders(
    CalculatorProvider calc, {
    LayoutPreferenceProvider? layout,
    EscrowUnitPreferences? escrowUnits,
    double? balloonYears,
  }) {
    return MainCalculatorSetupData(
      price: calc.price,
      downPayment: calc.downPayment,
      loanAmount: calc.loanAmount,
      interestRate: calc.interestRate,
      termYears: calc.termYears,
      payment: calc.payment,
      propertyTax: calc.propertyTax,
      homeInsurance: calc.homeInsurance,
      mortgageInsurance: calc.mortgageInsurance,
      monthlyExpenses: calc.monthlyExpenses,
      isInterestOnly: calc.isInterestOnly,
      displayMode: calc.displayMode,
      closingCosts: calc.closingCosts,
      presentedValue: calc.loanQuoteController.presentedValue,
      annualIncome: calc.annualIncome,
      monthlyDebt: calc.monthlyDebt,
      qualRatio1: calc.qualRatio1,
      qualRatio2: calc.qualRatio2,
      layout: layout?.layout,
      escrowUnits: escrowUnits,
      balloonYears: balloonYears,
    );
  }

  Map<String, dynamic> toCompactJson() {
    final map = <String, dynamic>{};

    void putNum(String key, double? value) {
      if (value != null && value.isFinite) {
        map[key] = value;
      }
    }

    putNum('p', price);
    putNum('dp', downPayment);
    putNum('la', loanAmount);
    putNum('r', interestRate);
    putNum('t', termYears);
    putNum('pmt', payment);
    putNum('tx', propertyTax);
    putNum('ins', homeInsurance);
    putNum('mi', mortgageInsurance);
    putNum('hoa', monthlyExpenses);
    putNum('pv', presentedValue);
    putNum('inc', annualIncome);
    putNum('debt', monthlyDebt);
    putNum('by', balloonYears);

    if (isInterestOnly) {
      map['io'] = true;
    }
    if (displayMode != PaymentDisplayMode.standardPI) {
      map['dm'] = displayMode.name;
    }

    final ccJson = <String, dynamic>{};
    for (final entry in closingCosts.toJson().entries) {
      final value = entry.value;
      if (value is num && value.isFinite && value != 0) {
        ccJson[entry.key] = value.toDouble();
      }
    }
    if (ccJson.isNotEmpty) {
      map['cc'] = ccJson;
    }

    if (qualRatio1 != null) {
      map['q1'] = _encodeRatio(qualRatio1!);
    }
    if (qualRatio2 != null) {
      map['q2'] = _encodeRatio(qualRatio2!);
    }
    if (layout != null) {
      map['ly'] = layout == CalculatorLayout.modern ? 'modern' : 'classic';
    }
    if (escrowUnits != null) {
      map['eu'] = escrowUnits!.toCompactJson();
    }

    return map;
  }

  factory MainCalculatorSetupData.fromCompactJson(Map<String, dynamic> json) {
    double? finite(Object? raw) {
      if (raw is num) {
        final v = raw.toDouble();
        return v.isFinite ? v : null;
      }
      if (raw is String) {
        final v = double.tryParse(raw.trim());
        return (v != null && v.isFinite) ? v : null;
      }
      return null;
    }

    PaymentDisplayMode parseDisplayMode(Object? raw) {
      if (raw is String) {
        for (final mode in PaymentDisplayMode.values) {
          if (mode.name == raw) return mode;
        }
      }
      return PaymentDisplayMode.standardPI;
    }

    CalculatorLayout? parseLayout(Object? raw) {
      if (raw == 'modern') return CalculatorLayout.modern;
      if (raw == 'classic') return CalculatorLayout.classic;
      return null;
    }

    ClosingCosts parseClosingCosts(Object? raw) {
      if (raw is Map) {
        try {
          return ClosingCosts.fromJson(Map<String, dynamic>.from(raw));
        } catch (_) {}
      }
      return const ClosingCosts();
    }

    final balloonRaw = finite(json['by']);
    final balloon = (balloonRaw != null && balloonRaw > 0) ? balloonRaw : null;

    return MainCalculatorSetupData(
      price: finite(json['p']),
      downPayment: finite(json['dp']),
      loanAmount: finite(json['la']),
      interestRate: finite(json['r']),
      termYears: finite(json['t']),
      payment: finite(json['pmt']),
      propertyTax: finite(json['tx']),
      homeInsurance: finite(json['ins']),
      mortgageInsurance: finite(json['mi']),
      monthlyExpenses: finite(json['hoa']),
      isInterestOnly: json['io'] == true,
      displayMode: parseDisplayMode(json['dm']),
      closingCosts: parseClosingCosts(json['cc']),
      presentedValue: finite(json['pv']),
      annualIncome: finite(json['inc']),
      monthlyDebt: finite(json['debt']),
      qualRatio1: _decodeRatio(json['q1']),
      qualRatio2: _decodeRatio(json['q2']),
      layout: parseLayout(json['ly']),
      escrowUnits: EscrowUnitPreferences.fromCompactJson(json['eu']),
      balloonYears: balloon,
    );
  }

  static Map<String, dynamic> _encodeRatio(QualifyingRatio ratio) => {
    'id': _clampString(ratio.id),
    'name': _clampString(ratio.name),
    'h': ratio.housingRatio,
    'd': ratio.debtRatio,
    if (ratio.isBuiltIn) 'b': true,
  };

  static QualifyingRatio? _decodeRatio(Object? raw) {
    if (raw is! Map) return null;
    final idRaw = raw['id'];
    final nameRaw = raw['name'];
    final hRaw = raw['h'];
    final dRaw = raw['d'];
    if (idRaw is! String ||
        nameRaw is! String ||
        hRaw is! num ||
        dRaw is! num) {
      return null;
    }
    final h = hRaw.toDouble();
    final d = dRaw.toDouble();
    if (!h.isFinite || !d.isFinite || h < 0 || d <= 0 || h > 100 || d > 100) {
      return null;
    }
    final id = _clampString(idRaw);
    final name = _clampString(nameRaw);
    if (id.isEmpty || name.isEmpty) return null;

    return QualifyingRatio(
      id: id,
      name: name,
      housingRatio: h,
      debtRatio: d,
      isBuiltIn: raw['b'] == true,
    );
  }

  static String _clampString(String value, {int maxLength = 120}) {
    final trimmed = value.trim();
    if (trimmed.length <= maxLength) return trimmed;
    return trimmed.substring(0, maxLength);
  }
}

class SharedCalculatorPayload {
  const SharedCalculatorPayload({
    required this.kind,
    this.data = const <String, dynamic>{},
  });

  final SharedCalculatorKind kind;
  final Map<String, dynamic> data;

  bool get hasData => data.isNotEmpty;

  MainCalculatorSetupData get mainSetup =>
      MainCalculatorSetupData.fromCompactJson(data);
}
