import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:loan_ranger/src/core/utils/formatters.dart';
import 'package:loan_ranger/src/features/share/domain/models/shared_calculator_link.dart';
import 'package:loan_ranger/src/features/share/presentation/widgets/share_calculator_link_action.dart';
import 'package:provider/provider.dart';

import '../../application/providers/arm_wizard_provider.dart';
import '../../domain/models/arm_scenario.dart';
import '../../domain/services/arm_calculator_service.dart';
import '../../domain/services/arm_preset_service.dart';

final NumberFormat _currency = NumberFormat.simpleCurrency();

class ArmWizardScreen extends StatefulWidget {
  const ArmWizardScreen({
    super.key,
    required this.calculator,
    required this.presetStorage,
    this.initialLinkData,
  });

  final ArmCalculatorService calculator;
  final ArmPresetStorage presetStorage;
  final Map<String, dynamic>? initialLinkData;

  @override
  State<ArmWizardScreen> createState() => _ArmWizardScreenState();
}

class _ArmWizardScreenState extends State<ArmWizardScreen> {
  late final ArmWizardProvider _provider;

  @override
  void initState() {
    super.initState();
    _provider = ArmWizardProvider(
      calculator: widget.calculator,
      presetStorage: widget.presetStorage,
    );
    final link = widget.initialLinkData;
    if (link != null && link.isNotEmpty) {
      _provider.updateScenario(ArmScenario.fromJson(link));
      unawaited(_provider.calculate());
    } else {
      unawaited(_provider.loadPreset());
    }
  }

  @override
  void dispose() {
    _provider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _provider,
      child: const _ArmWizardView(),
    );
  }
}

class _ArmWizardView extends StatefulWidget {
  const _ArmWizardView();

  @override
  State<_ArmWizardView> createState() => _ArmWizardViewState();
}

class _ArmWizardViewState extends State<_ArmWizardView> {
  int _currentStep = 0;

  String? _validateStep(int step, ArmScenario s) {
    switch (step) {
      case 0:
        if (s.loanAmount <= 0) return 'Loan amount must be greater than \$0.';
        if (s.termYears <= 0 || s.termYears > 50) {
          return 'Term must be between 1 and 50 years.';
        }
        if (s.initialRate < 0 || s.initialRate > 100) {
          return 'Initial rate must be between 0% and 100%.';
        }
        return null;
      case 1:
        if (s.initialFixedYears <= 0 || s.initialFixedYears > s.termYears) {
          return 'Initial fixed period must be between 1 and ${s.termYears.toStringAsFixed(0)} years.';
        }
        if (s.adjustmentFrequencyYears <= 0) {
          return 'Adjustment frequency must be greater than 0 years.';
        }
        return null;
      case 2:
        if (s.periodicCap < 0 || s.lifetimeCap < 0 || s.lifetimeFloor < 0) {
          return 'Caps and floor cannot be negative.';
        }
        if (s.lifetimeCap > 0 && s.lifetimeFloor > s.lifetimeCap) {
          return 'Lifetime floor cannot exceed lifetime cap.';
        }
        return null;
      default:
        return null;
    }
  }

  String? _validateScenario(ArmScenario s) {
    for (var i = 0; i < 3; i++) {
      final err = _validateStep(i, s);
      if (err != null) return err;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('ARM Wizard'),
        actions: [
          ShareCalculatorLinkIconButton(
            onPressed: () {
              final s = context.read<ArmWizardProvider>().scenario;
              copyAndShareCalculatorLink(
                context,
                payload: SharedCalculatorPayload(
                  kind: SharedCalculatorKind.arm,
                  data: s.toJson(),
                ),
                summaryItems: [
                  'Loan ${formatMoneyOrDash(s.loanAmount)}',
                  'Initial ${s.initialRate.toStringAsFixed(3)}%',
                  '${s.initialFixedYears.toStringAsFixed(0)}/${s.adjustmentFrequencyYears.toStringAsFixed(0)} ARM',
                ],
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.save_outlined),
            tooltip: 'Save preset',
            onPressed: () {
              context.read<ArmWizardProvider>().savePreset();
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('ARM preset saved')));
            },
          ),
        ],
      ),
      body: Consumer<ArmWizardProvider>(
        builder: (context, provider, _) {
          final scenario = provider.scenario;
          final steps = _buildSteps(context, scenario);

          return ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final availableHeight =
                      MediaQuery.sizeOf(context).height -
                      kToolbarHeight -
                      MediaQuery.paddingOf(context).top -
                      MediaQuery.paddingOf(context).bottom;
                  final stepperHeight = (availableHeight * 0.80).clamp(
                    400.0,
                    640.0,
                  );
                  return SizedBox(
                    height: stepperHeight,
                    child: Stepper(
                      currentStep: _currentStep,
                      onStepTapped: (step) {
                        if (step <= _currentStep) {
                          setState(() => _currentStep = step);
                          return;
                        }
                        final err = _validateStep(_currentStep, scenario);
                        if (err != null) {
                          ScaffoldMessenger.of(
                            context,
                          ).showSnackBar(SnackBar(content: Text(err)));
                          return;
                        }
                        setState(() => _currentStep = step);
                      },
                      onStepContinue: () async {
                        final err = _validateStep(_currentStep, scenario);
                        if (err != null) {
                          ScaffoldMessenger.of(
                            context,
                          ).showSnackBar(SnackBar(content: Text(err)));
                          return;
                        }
                        if (_currentStep < steps.length - 1) {
                          setState(() {
                            _currentStep++;
                          });
                        } else {
                          await provider.calculate();
                        }
                      },
                      onStepCancel: () {
                        if (_currentStep > 0) {
                          setState(() {
                            _currentStep--;
                          });
                        }
                      },
                      controlsBuilder: (_, details) {
                        return Row(
                          children: [
                            ElevatedButton(
                              onPressed: details.onStepContinue,
                              child: Text(
                                _currentStep == steps.length - 1
                                    ? 'Done'
                                    : 'Next',
                              ),
                            ),
                            const SizedBox(width: 12),
                            if (_currentStep > 0)
                              TextButton(
                                onPressed: details.onStepCancel,
                                child: const Text('Back'),
                              ),
                          ],
                        );
                      },
                      steps: steps,
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  icon: provider.isLoading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.auto_graph),
                  label: const Text('Generate schedule'),
                  onPressed: provider.isLoading
                      ? null
                      : () async {
                          final err = _validateScenario(scenario);
                          if (err != null) {
                            ScaffoldMessenger.of(
                              context,
                            ).showSnackBar(SnackBar(content: Text(err)));
                            return;
                          }
                          await provider.calculate();
                        },
                ),
              ),
              const SizedBox(height: 24),
              if (provider.result != null)
                _ArmResultCard(result: provider.result!, theme: theme),
              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }

  List<Step> _buildSteps(BuildContext context, ArmScenario scenario) {
    return [
      Step(
        title: const Text('Loan Basics'),
        content: Column(
          children: [
            _NumberField(
              label: 'Loan Amount',
              suffix: '\$',
              value: scenario.loanAmount,
              onChanged: (value) => _updateScenario(
                context,
                scenario.copyWith(loanAmount: value),
              ),
            ),
            _NumberField(
              label: 'Term (years)',
              value: scenario.termYears,
              onChanged: (value) =>
                  _updateScenario(context, scenario.copyWith(termYears: value)),
            ),
            _NumberField(
              label: 'Initial Rate (%)',
              value: scenario.initialRate,
              onChanged: (value) => _updateScenario(
                context,
                scenario.copyWith(initialRate: value),
              ),
            ),
          ],
        ),
        isActive: _currentStep == 0,
        state: _currentStep > 0 ? StepState.complete : StepState.indexed,
      ),
      Step(
        title: const Text('Adjustment Settings'),
        content: Column(
          children: [
            _NumberField(
              label: 'Initial Fixed Period (years)',
              value: scenario.initialFixedYears,
              onChanged: (value) => _updateScenario(
                context,
                scenario.copyWith(initialFixedYears: value),
              ),
            ),
            _NumberField(
              label: 'Adjustment Frequency (years)',
              value: scenario.adjustmentFrequencyYears,
              onChanged: (value) => _updateScenario(
                context,
                scenario.copyWith(adjustmentFrequencyYears: value),
              ),
            ),
            _NumberField(
              label: 'Rate Change Per Adjustment (%)',
              value: scenario.rateChangePerAdjustment,
              onChanged: (value) => _updateScenario(
                context,
                scenario.copyWith(rateChangePerAdjustment: value),
              ),
            ),
          ],
        ),
        isActive: _currentStep == 1,
        state: _currentStep > 1 ? StepState.complete : StepState.indexed,
      ),
      Step(
        title: const Text('Caps'),
        content: Column(
          children: [
            _NumberField(
              label: 'Periodic Cap (%)',
              value: scenario.periodicCap,
              onChanged: (value) => _updateScenario(
                context,
                scenario.copyWith(periodicCap: value),
              ),
            ),
            _NumberField(
              label: 'Lifetime Cap (%)',
              value: scenario.lifetimeCap,
              onChanged: (value) => _updateScenario(
                context,
                scenario.copyWith(lifetimeCap: value),
              ),
            ),
            _NumberField(
              label: 'Lifetime Floor (%)',
              value: scenario.lifetimeFloor,
              onChanged: (value) => _updateScenario(
                context,
                scenario.copyWith(lifetimeFloor: value),
              ),
            ),
          ],
        ),
        isActive: _currentStep == 2,
        state: StepState.indexed,
      ),
    ];
  }

  void _updateScenario(BuildContext context, ArmScenario scenario) {
    context.read<ArmWizardProvider>().updateScenario(scenario);
  }
}

class _NumberField extends StatefulWidget {
  const _NumberField({
    required this.label,
    required this.value,
    required this.onChanged,
    this.suffix,
  });

  final String label;
  final double value;
  final ValueChanged<double> onChanged;
  final String? suffix;

  @override
  State<_NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<_NumberField> {
  late TextEditingController _controller;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    // Format with 2 decimals for display
    _controller = TextEditingController(text: _format(widget.value));
  }

  @override
  void didUpdateWidget(_NumberField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Only update text if the external value significantly differs from current input
    // This prevents overwriting user input (e.g. "5.") with formatted value ("5.00")
    final currentInput = CurrencyFormatter.parseCurrency(_controller.text);
    if (currentInput != null && (widget.value - currentInput).abs() > 0.001) {
      // External update (e.g. preset loaded)
      final newValueFormatted = _format(widget.value);
      if (_controller.text != newValueFormatted) {
        _controller.text = newValueFormatted;
        _controller.selection = TextSelection.collapsed(
          offset: _controller.text.length,
        );
        _errorText = null;
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _format(double value) {
    // If integer, show as integer to look cleaner, else 2 decimals
    if (value % 1 == 0) return value.toInt().toString();
    return value.toStringAsFixed(2);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: TextFormField(
        controller: _controller,
        keyboardType: const TextInputType.numberWithOptions(
          decimal: true,
          signed: true,
        ),
        decoration: InputDecoration(
          labelText: widget.label,
          suffixText: widget.suffix,
          errorText: _errorText,
          border: const OutlineInputBorder(),
        ),
        onChanged: (text) {
          final trimmed = text.trim();
          if (trimmed.isEmpty) {
            setState(() => _errorText = 'Required');
            return;
          }
          final parsed = CurrencyFormatter.parseCurrency(trimmed);
          if (parsed == null) {
            setState(() => _errorText = 'Enter a valid number');
            return;
          }
          if (_errorText != null) {
            setState(() => _errorText = null);
          }
          widget.onChanged(parsed);
        },
      ),
    );
  }
}

class _ArmResultCard extends StatelessWidget {
  const _ArmResultCard({required this.result, required this.theme});

  final ArmScheduleResult result;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('ARM Schedule', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _ResultChip(
                  label: 'Total Paid',
                  value: _currency.format(result.totalPaid),
                ),
                _ResultChip(
                  label: 'Total Interest',
                  value: _currency.format(result.totalInterest),
                ),
                _ResultChip(
                  label: 'Adjustments',
                  value: result.periods.length.toString(),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...result.periods.map(
              (period) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Months ${period.startMonth}-${period.endMonth}',
                  style: theme.textTheme.bodyLarge,
                ),
                subtitle: Text(
                  'Rate ${CurrencyFormatter.formatPercent(period.rate, decimals: 3)} • Payment ${_currency.format(period.monthlyPayment)}',
                ),
                trailing: Text(
                  'Balance ${_currency.format(period.endingBalance)}',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResultChip extends StatelessWidget {
  const _ResultChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Chip(
      label: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label.toUpperCase(),
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(letterSpacing: 0.8),
          ),
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
