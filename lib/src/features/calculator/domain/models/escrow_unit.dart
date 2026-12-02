import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Billing period used for entering and displaying escrow/PITI figures.
enum EscrowPeriod {
  monthly('/mo', 'Monthly'),
  annual('/yr', 'Annual');

  const EscrowPeriod(this.suffix, this.label);

  final String suffix;
  final String label;

  EscrowPeriod get toggled =>
      this == EscrowPeriod.monthly ? EscrowPeriod.annual : EscrowPeriod.monthly;

  static EscrowPeriod? fromName(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    for (final value in EscrowPeriod.values) {
      if (value.name == raw) return value;
    }
    return null;
  }
}

/// Escrow / PITI secondary chips that support Monthly vs. Annual entry.
enum EscrowField {
  tax(
    storedAnnually: true,
    defaultPeriod: EscrowPeriod.annual,
    prefKey: 'escrow_unit_tax',
    label: 'Tax',
    displayName: 'Tax',
  ),
  insurance(
    storedAnnually: true,
    defaultPeriod: EscrowPeriod.annual,
    prefKey: 'escrow_unit_ins',
    label: 'Ins',
    displayName: 'Insurance',
  ),
  pmi(
    storedAnnually: true,
    defaultPeriod: EscrowPeriod.monthly,
    prefKey: 'escrow_unit_pmi',
    label: 'PMI',
    displayName: 'PMI',
  ),
  hoa(
    storedAnnually: false,
    defaultPeriod: EscrowPeriod.monthly,
    prefKey: 'escrow_unit_hoa',
    label: 'HOA',
    displayName: 'HOA',
  );

  const EscrowField({
    required this.storedAnnually,
    required this.defaultPeriod,
    required this.prefKey,
    required this.label,
    required this.displayName,
  });

  /// Whether `LoanQuoteState` persists this field as an annual dollar amount.
  final bool storedAnnually;
  final EscrowPeriod defaultPeriod;
  final String prefKey;
  final String label;
  final String displayName;
}

/// Converts between user-entered/displayed period values and canonical state storage.
class EscrowUnitConverter {
  const EscrowUnitConverter._();

  static double toStoredValue(
    EscrowField field,
    double enteredValue,
    EscrowPeriod enteredPeriod,
  ) {
    if (field.storedAnnually) {
      return enteredPeriod == EscrowPeriod.monthly
          ? enteredValue * 12
          : enteredValue;
    }
    // HOA / monthlyExpenses is stored monthly.
    return enteredPeriod == EscrowPeriod.annual
        ? enteredValue / 12
        : enteredValue;
  }

  static double fromStoredValue(
    EscrowField field,
    double storedValue,
    EscrowPeriod displayPeriod,
  ) {
    if (field.storedAnnually) {
      return displayPeriod == EscrowPeriod.monthly
          ? storedValue / 12
          : storedValue;
    }
    return displayPeriod == EscrowPeriod.annual
        ? storedValue * 12
        : storedValue;
  }
}

/// Persisted per-field Monthly vs. Annual preferences for Modern calculator chips.
@immutable
class EscrowUnitPreferences {
  const EscrowUnitPreferences._({
    this.tax = EscrowPeriod.annual,
    this.insurance = EscrowPeriod.annual,
    this.pmi = EscrowPeriod.monthly,
    this.hoa = EscrowPeriod.monthly,
  });

  const EscrowUnitPreferences.defaults() : this._();

  const EscrowUnitPreferences.fromPeriods({
    EscrowPeriod tax = EscrowPeriod.annual,
    EscrowPeriod insurance = EscrowPeriod.annual,
    EscrowPeriod pmi = EscrowPeriod.monthly,
    EscrowPeriod hoa = EscrowPeriod.monthly,
  }) : this._(tax: tax, insurance: insurance, pmi: pmi, hoa: hoa);

  final EscrowPeriod tax;
  final EscrowPeriod insurance;
  final EscrowPeriod pmi;
  final EscrowPeriod hoa;

  EscrowPeriod periodFor(EscrowField field) {
    switch (field) {
      case EscrowField.tax:
        return tax;
      case EscrowField.insurance:
        return insurance;
      case EscrowField.pmi:
        return pmi;
      case EscrowField.hoa:
        return hoa;
    }
  }

  bool get allMonthly =>
      tax == EscrowPeriod.monthly &&
      insurance == EscrowPeriod.monthly &&
      pmi == EscrowPeriod.monthly &&
      hoa == EscrowPeriod.monthly;

  bool get allAnnual =>
      tax == EscrowPeriod.annual &&
      insurance == EscrowPeriod.annual &&
      pmi == EscrowPeriod.annual &&
      hoa == EscrowPeriod.annual;

  EscrowUnitPreferences withField(EscrowField field, EscrowPeriod period) {
    return EscrowUnitPreferences._(
      tax: field == EscrowField.tax ? period : tax,
      insurance: field == EscrowField.insurance ? period : insurance,
      pmi: field == EscrowField.pmi ? period : pmi,
      hoa: field == EscrowField.hoa ? period : hoa,
    );
  }

  EscrowUnitPreferences withAll(EscrowPeriod period) {
    return EscrowUnitPreferences._(
      tax: period,
      insurance: period,
      pmi: period,
      hoa: period,
    );
  }

  Map<String, String> toCompactJson() => <String, String>{
    't': tax == EscrowPeriod.monthly ? 'm' : 'a',
    'i': insurance == EscrowPeriod.monthly ? 'm' : 'a',
    'p': pmi == EscrowPeriod.monthly ? 'm' : 'a',
    'h': hoa == EscrowPeriod.monthly ? 'm' : 'a',
  };

  static EscrowUnitPreferences? fromCompactJson(Object? raw) {
    if (raw is! Map) return null;
    EscrowPeriod parse(Object? value, EscrowPeriod fallback) {
      if (value is String) {
        if (value == 'm' || value == 'monthly') return EscrowPeriod.monthly;
        if (value == 'a' || value == 'annual') return EscrowPeriod.annual;
      }
      return fallback;
    }

    return EscrowUnitPreferences._(
      tax: parse(raw['t'], EscrowField.tax.defaultPeriod),
      insurance: parse(raw['i'], EscrowField.insurance.defaultPeriod),
      pmi: parse(raw['p'], EscrowField.pmi.defaultPeriod),
      hoa: parse(raw['h'], EscrowField.hoa.defaultPeriod),
    );
  }

  static Future<EscrowUnitPreferences> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return EscrowUnitPreferences._(
        tax:
            EscrowPeriod.fromName(prefs.getString(EscrowField.tax.prefKey)) ??
            EscrowField.tax.defaultPeriod,
        insurance:
            EscrowPeriod.fromName(
              prefs.getString(EscrowField.insurance.prefKey),
            ) ??
            EscrowField.insurance.defaultPeriod,
        pmi:
            EscrowPeriod.fromName(prefs.getString(EscrowField.pmi.prefKey)) ??
            EscrowField.pmi.defaultPeriod,
        hoa:
            EscrowPeriod.fromName(prefs.getString(EscrowField.hoa.prefKey)) ??
            EscrowField.hoa.defaultPeriod,
      );
    } catch (_) {
      return const EscrowUnitPreferences.defaults();
    }
  }

  Future<void> save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final field in EscrowField.values) {
        await prefs.setString(field.prefKey, periodFor(field).name);
      }
    } catch (_) {
      // Ignore storage failures so calculator interaction stays instant.
    }
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is EscrowUnitPreferences &&
            other.tax == tax &&
            other.insurance == insurance &&
            other.pmi == pmi &&
            other.hoa == hoa);
  }

  @override
  int get hashCode => Object.hash(tax, insurance, pmi, hoa);
}
