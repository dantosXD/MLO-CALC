import 'package:flutter/material.dart';
import 'package:loan_ranger/src/core/models/calculation_history.dart';

class HistoryController with ChangeNotifier {
  final CalculationHistory _history = CalculationHistory();

  CalculationHistory get history => _history;
  List<CalculationEntry> get entries => _history.entries;

  void addQuoteEntry({
    required Object? type,
    double? loanAmount,
    double? interestRate,
    double? termYears,
    double? payment,
    double? propertyTax,
    double? homeInsurance,
    double? mortgageInsurance,
    double? monthlyExpenses,
    double? price,
    double? downPayment,
    String? notes,
  }) {
    _history.addEntry(
      CalculationEntry.fromLoanCalculation(
        type: type,
        loanAmount: loanAmount,
        interestRate: interestRate,
        termYears: termYears,
        payment: payment,
        propertyTax: propertyTax,
        homeInsurance: homeInsurance,
        mortgageInsurance: mortgageInsurance,
        monthlyExpenses: monthlyExpenses,
        price: price,
        downPayment: downPayment,
        notes: notes,
      ),
    );
    notifyListeners();
  }

  void addQualificationEntry({
    required double annualIncome,
    required double monthlyDebt,
    required double interestRate,
    required double termYears,
    required double maxLoanAmount,
    double? monthlyPiPayment,
    String? notes,
  }) {
    _history.addEntry(
      CalculationEntry.fromQualification(
        annualIncome: annualIncome,
        monthlyDebt: monthlyDebt,
        interestRate: interestRate,
        termYears: termYears,
        maxLoanAmount: maxLoanAmount,
        monthlyPiPayment: monthlyPiPayment,
        notes: notes,
      ),
    );
    notifyListeners();
  }

  void remove(String id) {
    _history.removeEntry(id);
    notifyListeners();
  }

  void clear() {
    _history.clearAll();
    notifyListeners();
  }

  void replaceFromJson(String? historyJson) {
    if (historyJson == null || historyJson.isEmpty) {
      _history.clearAll();
    } else {
      _history.fromJsonString(historyJson);
    }
    notifyListeners();
  }

  void importEntries(List<CalculationEntry> entries, {bool replace = false}) {
    if (replace) {
      _history.clearAll();
      final sorted = List<CalculationEntry>.from(entries)
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
      for (final entry
          in sorted.take(CalculationHistory.maxEntries).toList().reversed) {
        _history.addEntry(entry);
      }
      notifyListeners();
      return;
    }

    final byId = <String, CalculationEntry>{
      for (final existing in _history.entries) existing.id: existing,
    };
    for (final incoming in entries) {
      byId[incoming.id] = incoming;
    }
    final merged = byId.values.toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    _history.clearAll();
    for (final entry
        in merged.take(CalculationHistory.maxEntries).toList().reversed) {
      _history.addEntry(entry);
    }
    notifyListeners();
  }

  String toJsonString() => _history.toJsonString();
}
