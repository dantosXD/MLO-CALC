import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:loan_ranger/src/core/utils/formatters.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/calculator_provider.dart';
import 'package:loan_ranger/src/features/calculator/domain/models/closing_costs.dart';
import 'package:provider/provider.dart';

class ClosingCostsSheet extends StatefulWidget {
  const ClosingCostsSheet({super.key});

  @override
  State<ClosingCostsSheet> createState() => _ClosingCostsSheetState();
}

class _ClosingCostsSheetState extends State<ClosingCostsSheet> {
  Timer? _debounce;

  // Controllers
  final _originationController = TextEditingController();
  final _pointsController = TextEditingController();
  final _processingController = TextEditingController();
  final _underwritingController = TextEditingController();
  final _appraisalController = TextEditingController();
  final _creditReportController = TextEditingController();
  final _floodCertController = TextEditingController();
  final _titleLenderController = TextEditingController();
  final _titleOwnerController = TextEditingController();
  final _settlementController = TextEditingController();
  final _recordingController = TextEditingController();
  final _transferTaxController = TextEditingController();
  final _prepaidInterestController = TextEditingController();
  final _prepaidInsuranceController = TextEditingController();
  final _prepaidTaxController = TextEditingController();
  final _initialEscrowController = TextEditingController();
  final _otherFeesController = TextEditingController();

  late final CalculatorProvider _provider;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _provider = context.read<CalculatorProvider>();
      _loadValues();
      _initialized = true;
    }
  }

  void _loadValues() {
    final costs = _provider.closingCosts;
    _originationController.text = costs.originationFee.toStringAsFixed(2);
    _pointsController.text = costs.discountPoints.toStringAsFixed(2);
    _processingController.text = costs.processingFee.toStringAsFixed(2);
    _underwritingController.text = costs.underwritingFee.toStringAsFixed(2);
    _appraisalController.text = costs.appraisalFee.toStringAsFixed(2);
    _creditReportController.text = costs.creditReportFee.toStringAsFixed(2);
    _floodCertController.text = costs.floodCertificationFee.toStringAsFixed(2);
    _titleLenderController.text = costs.titleInsuranceLender.toStringAsFixed(2);
    _titleOwnerController.text = costs.titleInsuranceOwner.toStringAsFixed(2);
    _settlementController.text = costs.settlementFee.toStringAsFixed(2);
    _recordingController.text = costs.recordingFees.toStringAsFixed(2);
    _transferTaxController.text = costs.transferTaxes.toStringAsFixed(2);
    _prepaidInterestController.text = costs.prepaidInterest.toStringAsFixed(2);
    _prepaidInsuranceController.text = costs.prepaidHomeInsurance
        .toStringAsFixed(2);
    _prepaidTaxController.text = costs.prepaidPropertyTaxes.toStringAsFixed(2);
    _initialEscrowController.text = costs.initialEscrow.toStringAsFixed(2);
    _otherFeesController.text = costs.otherFees.toStringAsFixed(2);
  }

  double _parseNonNegative(TextEditingController controller) {
    final parsed = CurrencyFormatter.parseCurrency(controller.text) ?? 0.0;
    return math.max(0.0, parsed);
  }

  void _updateCosts() {
    final newCosts = ClosingCosts(
      originationFee: _parseNonNegative(_originationController),
      discountPoints: _parseNonNegative(_pointsController),
      processingFee: _parseNonNegative(_processingController),
      underwritingFee: _parseNonNegative(_underwritingController),
      appraisalFee: _parseNonNegative(_appraisalController),
      creditReportFee: _parseNonNegative(_creditReportController),
      floodCertificationFee: _parseNonNegative(_floodCertController),
      titleInsuranceLender: _parseNonNegative(_titleLenderController),
      titleInsuranceOwner: _parseNonNegative(_titleOwnerController),
      settlementFee: _parseNonNegative(_settlementController),
      recordingFees: _parseNonNegative(_recordingController),
      transferTaxes: _parseNonNegative(_transferTaxController),
      prepaidInterest: _parseNonNegative(_prepaidInterestController),
      prepaidHomeInsurance: _parseNonNegative(_prepaidInsuranceController),
      prepaidPropertyTaxes: _parseNonNegative(_prepaidTaxController),
      initialEscrow: _parseNonNegative(_initialEscrowController),
      otherFees: _parseNonNegative(_otherFeesController),
    );
    _provider.updateClosingCosts(newCosts);
  }

  @override
  void dispose() {
    if (_debounce?.isActive ?? false) {
      _debounce!.cancel();
      if (_initialized) {
        _updateCosts();
      }
    } else {
      _debounce?.cancel();
    }
    _originationController.dispose();
    _pointsController.dispose();
    _processingController.dispose();
    _underwritingController.dispose();
    _appraisalController.dispose();
    _creditReportController.dispose();
    _floodCertController.dispose();
    _titleLenderController.dispose();
    _titleOwnerController.dispose();
    _settlementController.dispose();
    _recordingController.dispose();
    _transferTaxController.dispose();
    _prepaidInterestController.dispose();
    _prepaidInsuranceController.dispose();
    _prepaidTaxController.dispose();
    _initialEscrowController.dispose();
    _otherFeesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.9,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              // Handle
              Center(
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 12),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              // Header
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final estimateButton = TextButton.icon(
                      onPressed: () {
                        if (_provider.loanAmount == null ||
                            _provider.loanAmount! <= 0) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Set a loan amount or purchase price before estimating closing costs.',
                              ),
                            ),
                          );
                          return;
                        }
                        _provider.estimateClosingCosts();
                        _loadValues();
                      },
                      icon: const Icon(Icons.auto_fix_high),
                      label: const Text('Estimate'),
                    );

                    if (constraints.maxWidth < 420) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Closing Costs Breakdown',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: estimateButton,
                          ),
                        ],
                      );
                    }

                    return Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Closing Costs Breakdown',
                            style: Theme.of(context).textTheme.headlineSmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 12),
                        estimateButton,
                      ],
                    );
                  },
                ),
              ),

              const Divider(),

              // Form
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(20),
                  children: [
                    _buildSectionTitle(context, 'A. Origination Charges'),
                    _buildInput('Origination Fee', _originationController),
                    _buildInput('Discount Points (\$)', _pointsController),
                    _buildInput('Processing Fee', _processingController),
                    _buildInput('Underwriting Fee', _underwritingController),
                    _buildSubtotal(LeSection.a),

                    const SizedBox(height: 16),
                    _buildSectionTitle(
                      context,
                      'B. Services You Cannot Shop For',
                    ),
                    _buildInput('Appraisal', _appraisalController),
                    _buildInput('Credit Report', _creditReportController),
                    _buildInput('Flood Certification', _floodCertController),
                    _buildSubtotal(LeSection.b),

                    const SizedBox(height: 16),
                    _buildSectionTitle(context, 'C. Services You Can Shop For'),
                    _buildInput(
                      'Lender Title Insurance',
                      _titleLenderController,
                    ),
                    _buildInput(
                      'Settlement/Closing Fee',
                      _settlementController,
                    ),
                    _buildSubtotal(LeSection.c),

                    const SizedBox(height: 16),
                    _buildSectionTitle(
                      context,
                      'E. Taxes and Other Government Fees',
                    ),
                    _buildInput('Recording Fees', _recordingController),
                    _buildInput('Transfer Taxes', _transferTaxController),
                    _buildSubtotal(LeSection.e),

                    const SizedBox(height: 16),
                    _buildSectionTitle(context, 'F. Prepaids'),
                    _buildInput('Prepaid Interest', _prepaidInterestController),
                    _buildInput(
                      'Prepaid Home Insurance',
                      _prepaidInsuranceController,
                    ),
                    _buildInput(
                      'Prepaid Property Taxes',
                      _prepaidTaxController,
                    ),
                    _buildSubtotal(LeSection.f),

                    const SizedBox(height: 16),
                    _buildSectionTitle(
                      context,
                      'G. Initial Escrow Payment at Closing',
                    ),
                    _buildInput('Initial Escrow', _initialEscrowController),
                    _buildSubtotal(LeSection.g),

                    const SizedBox(height: 16),
                    _buildSectionTitle(context, 'H. Other'),
                    _buildInput('Owner Title Insurance', _titleOwnerController),
                    _buildInput('Other Fees', _otherFeesController),
                    _buildSubtotal(LeSection.h),

                    const SizedBox(height: 40),
                  ],
                ),
              ),

              // Footer Summary
              Selector<CalculatorProvider, (double, double)>(
                selector: (_, p) => (p.closingCosts.total, p.cashToClose),
                builder: (context, totals, child) {
                  final (closingCosts, cashToClose) = totals;

                  return Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                      border: Border(top: BorderSide(color: Colors.grey[300]!)),
                    ),
                    child: Column(
                      children: [
                        _buildSummaryRow(
                          context,
                          'Total Closing Costs',
                          closingCosts,
                        ),
                        const SizedBox(height: 8),
                        _buildAprRow(context),
                        const SizedBox(height: 8),
                        _buildSummaryRow(
                          context,
                          'Estimated Cash to Close',
                          cashToClose,
                          isTotal: true,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSubtotal(LeSection section) {
    return Selector<CalculatorProvider, double>(
      selector: (_, p) => p.closingCosts.bySection[section]!,
      builder: (context, v, _) => Align(
        alignment: Alignment.centerRight,
        child: Text(
          'Subtotal ${CurrencyFormatter.formatCurrency(v)}',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
    );
  }

  Widget _buildAprRow(BuildContext context) {
    return Selector<CalculatorProvider, double?>(
      selector: (_, p) {
        final l = p.loanAmount, r = p.interestRate, t = p.termYears;
        if (l == null || r == null || t == null || l <= 0 || r <= 0 || t <= 0) {
          return null;
        }
        final apr = p.closingCosts.apr(
          loanAmount: l,
          interestRate: r,
          termYears: t,
        );
        return apr.isFinite && apr > 0 ? apr : null;
      },
      builder: (context, apr, _) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('APR', style: Theme.of(context).textTheme.bodyLarge),
          Text(
            apr == null ? '—' : '${apr.toStringAsFixed(3)}%',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildInput(String label, TextEditingController controller) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: label,
          prefixText: '\$ ',
          border: const OutlineInputBorder(),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 12,
          ),
        ),
        onChanged: (_) {
          _debounce?.cancel();
          _debounce = Timer(const Duration(milliseconds: 400), _updateCosts);
        },
      ),
    );
  }

  Widget _buildSummaryRow(
    BuildContext context,
    String label,
    double value, {
    bool isTotal = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: isTotal
              ? Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)
              : Theme.of(context).textTheme.bodyLarge,
        ),
        Text(
          CurrencyFormatter.formatCurrency(value),
          style: isTotal
              ? Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.primary,
                )
              : Theme.of(context).textTheme.bodyLarge,
        ),
      ],
    );
  }
}
