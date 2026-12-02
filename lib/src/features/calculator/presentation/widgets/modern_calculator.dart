import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:loan_ranger/src/core/utils/formatters.dart';
import 'package:loan_ranger/src/features/calculator/application/controllers/loan_quote_controller.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/calculator_display_provider.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/calculator_provider.dart';
import 'package:loan_ranger/src/features/calculator/application/states/loan_quote_state.dart';
import 'package:loan_ranger/src/features/calculator/domain/models/escrow_unit.dart';
import 'package:loan_ranger/src/features/calculator/presentation/widgets/calculator_button.dart';
import 'package:loan_ranger/src/theme/app_theme.dart';
import 'package:provider/provider.dart';

class ModernCalculator extends StatefulWidget {
  const ModernCalculator({super.key});

  @override
  State<ModernCalculator> createState() => _ModernCalculatorState();
}

class _ModernCalculatorState extends State<ModernCalculator> {
  late FocusNode _focusNode;
  LoanQuoteController? _loanQuoteController;
  CalculatorDisplayNotifier? _displayNotifier;
  double? _lastPresentedValue;
  EscrowUnitPreferences _escrowUnits = const EscrowUnitPreferences.defaults();

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode();
    unawaited(_loadEscrowUnits());
  }

  Future<void> _loadEscrowUnits() async {
    final loaded = await EscrowUnitPreferences.load();
    if (!mounted) return;
    setState(() => _escrowUnits = loaded);
  }

  void _setAllEscrowPeriod(EscrowPeriod period) {
    unawaited(HapticFeedback.selectionClick());
    final next = _escrowUnits.withAll(period);
    setState(() => _escrowUnits = next);
    unawaited(next.save());
  }

  void _setFieldEscrowPeriod(EscrowField field, EscrowPeriod period) {
    unawaited(HapticFeedback.selectionClick());
    final next = _escrowUnits.withField(field, period);
    setState(() => _escrowUnits = next);
    unawaited(next.save());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextQuoteController = context
        .read<CalculatorProvider>()
        .loanQuoteController;
    final nextDisplayNotifier = context.read<CalculatorDisplayNotifier>();

    if (!identical(_loanQuoteController, nextQuoteController)) {
      _loanQuoteController?.removeListener(_syncPresentedValue);
      _loanQuoteController = nextQuoteController;
      _loanQuoteController?.addListener(_syncPresentedValue);
    }
    _displayNotifier = nextDisplayNotifier;
    _syncPresentedValue(force: true);
  }

  @override
  void dispose() {
    _loanQuoteController?.removeListener(_syncPresentedValue);
    _focusNode.dispose();
    super.dispose();
  }

  void _syncPresentedValue({bool force = false}) {
    final quoteController = _loanQuoteController;
    final displayNotifier = _displayNotifier;
    if (quoteController == null || displayNotifier == null) return;

    final presentedValue = quoteController.presentedValue;
    if (presentedValue == null) {
      _lastPresentedValue = null;
      return;
    }
    if (!force && presentedValue == _lastPresentedValue) {
      return;
    }

    _lastPresentedValue = presentedValue;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      displayNotifier.setValue(presentedValue);
    });
  }

  void _handleKeyPress(
    KeyEvent event,
    CalculatorDisplayNotifier displayProvider,
    CalculatorProvider calculatorProvider,
  ) {
    if (event is! KeyDownEvent) return;

    final key = event.logicalKey;

    // Numbers 0-9
    if (key == LogicalKeyboardKey.digit0 || key == LogicalKeyboardKey.numpad0) {
      displayProvider.inputDigit('0');
    } else if (key == LogicalKeyboardKey.digit1 ||
        key == LogicalKeyboardKey.numpad1) {
      displayProvider.inputDigit('1');
    } else if (key == LogicalKeyboardKey.digit2 ||
        key == LogicalKeyboardKey.numpad2) {
      displayProvider.inputDigit('2');
    } else if (key == LogicalKeyboardKey.digit3 ||
        key == LogicalKeyboardKey.numpad3) {
      displayProvider.inputDigit('3');
    } else if (key == LogicalKeyboardKey.digit4 ||
        key == LogicalKeyboardKey.numpad4) {
      displayProvider.inputDigit('4');
    } else if (key == LogicalKeyboardKey.digit5 ||
        key == LogicalKeyboardKey.numpad5) {
      displayProvider.inputDigit('5');
    } else if (key == LogicalKeyboardKey.digit6 ||
        key == LogicalKeyboardKey.numpad6) {
      displayProvider.inputDigit('6');
    } else if (key == LogicalKeyboardKey.digit7 ||
        key == LogicalKeyboardKey.numpad7) {
      displayProvider.inputDigit('7');
    } else if (key == LogicalKeyboardKey.digit8 ||
        key == LogicalKeyboardKey.numpad8) {
      displayProvider.inputDigit('8');
    } else if (key == LogicalKeyboardKey.digit9 ||
        key == LogicalKeyboardKey.numpad9) {
      displayProvider.inputDigit('9');
    }
    // Decimal point
    else if (key == LogicalKeyboardKey.period ||
        key == LogicalKeyboardKey.numpadDecimal) {
      displayProvider.inputDecimal();
    }
    // Operations
    else if (key == LogicalKeyboardKey.add ||
        key == LogicalKeyboardKey.numpadAdd) {
      displayProvider.performOperation('+');
    } else if (key == LogicalKeyboardKey.minus ||
        key == LogicalKeyboardKey.numpadSubtract) {
      displayProvider.performOperation('-');
    } else if (key == LogicalKeyboardKey.asterisk ||
        key == LogicalKeyboardKey.numpadMultiply) {
      displayProvider.performOperation('x');
    } else if (key == LogicalKeyboardKey.slash ||
        key == LogicalKeyboardKey.numpadDivide) {
      displayProvider.performOperation('/');
    }
    // Equals
    else if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.equal) {
      displayProvider.calculateResult();
    }
    // Clear
    else if (key == LogicalKeyboardKey.escape) {
      displayProvider.clearAll();
      calculatorProvider.clearAll();
    } else if (key == LogicalKeyboardKey.backspace ||
        key == LogicalKeyboardKey.delete) {
      displayProvider.backspace();
    }
    // Percent
    else if (key == LogicalKeyboardKey.percent) {
      displayProvider.calculatePercent();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final calculatorProvider = context.read<CalculatorProvider>();
    final displayProvider = context.read<CalculatorDisplayNotifier>();

    // Only use keyboard listener on desktop platforms
    final bool isDesktop =
        kIsWeb ||
        defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.macOS;

    final Widget calculatorUI = Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
              : [const Color(0xFFF1F5F9), const Color(0xFFE2E8F0)],
        ),
      ),
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final height = constraints.maxHeight < 640
                ? 640.0
                : constraints.maxHeight;
            return SingleChildScrollView(
              child: SizedBox(
                height: height,
                child: Consumer2<CalculatorProvider, CalculatorDisplayNotifier>(
                  builder: (context, calc, display, _) {
                    return Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                          child: _DisplayCard(calc: calc, display: display),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: _SecondaryFieldsRow(
                            calc: calc,
                            display: display,
                            escrowUnits: _escrowUnits,
                            onSetAllPeriod: _setAllEscrowPeriod,
                            onSetFieldPeriod: _setFieldEscrowPeriod,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Expanded(
                          child: _ModernKeypad(
                            displayProvider: display,
                            calculatorProvider: calc,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            );
          },
        ),
      ),
    );

    // Wrap with KeyboardListener only on desktop
    return isDesktop
        ? KeyboardListener(
            focusNode: _focusNode,
            autofocus: true,
            onKeyEvent: (event) =>
                _handleKeyPress(event, displayProvider, calculatorProvider),
            child: calculatorUI,
          )
        : calculatorUI;
  }
}

class _DisplayCard extends StatelessWidget {
  const _DisplayCard({required this.calc, required this.display});

  final CalculatorProvider calc;
  final CalculatorDisplayNotifier display;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isError =
        display.displayValue == 'Error' ||
        display.inputError != null ||
        calc.inputError != null;

    return GestureDetector(
      onVerticalDragEnd: (details) {
        // Swipe up = forward, Swipe down = reverse
        if (details.primaryVelocity != null) {
          if (details.primaryVelocity! < -500) {
            // Swipe up
            calc.cycleDisplayMode();
          } else if (details.primaryVelocity! > 500) {
            // Swipe down
            calc.cycleDisplayMode(reverse: true);
          }
        }
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? [const Color(0xFF1A365D), const Color(0xFF0891B2)]
                : [AppTheme.primaryNavy, AppTheme.primaryTeal],
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: AppTheme.primaryTeal.withValues(alpha: 0.25),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    _formatDisplayValue(display.displayValue),
                    style: const TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: () => calc.cycleDisplayMode(),
                  onLongPress: () =>
                      _showPaymentOptions(context, calc, display),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isError
                          ? Colors.red.withValues(alpha: 0.3)
                          : calc.isInterestOnly
                          ? const Color(0xFF7B68EE).withValues(alpha: 0.3)
                          : AppTheme.accentGold.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      display.inputError ??
                          calc.inputError ??
                          _getDisplayLabel(calc),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: isError ? Colors.red.shade100 : Colors.white,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _StatChip(
                  label: 'L/A',
                  value: CurrencyFormatter.formatCompactCurrency(
                    calc.loanAmount,
                  ),
                  isSet: calc.loanAmount != null,
                  onTap: () {
                    // If there's a value in the display, set it as the loan amount
                    final parsed = double.tryParse(display.displayValue);
                    if (parsed != null && parsed != 0) {
                      _setFromDisplay(
                        context,
                        'Loan Amount',
                        (v) => calc.setLoanAmount(value: v),
                      );
                    } else {
                      // Otherwise, solve for loan amount if we have payment, interest rate, and term
                      calc.calculateLoanAmount();
                    }
                  },
                  onLongPress: calc.loanAmount != null
                      ? () {
                          _showChipOptions(
                            context,
                            'Loan Amount',
                            CurrencyFormatter.formatCurrency(calc.loanAmount),
                            calc.loanAmount!,
                            display,
                          );
                        }
                      : null,
                  onDoubleTap: calc.loanAmount != null
                      ? () {
                          final prev = calc.loanAmount;
                          _clearChipField(
                            context,
                            'Loan Amount',
                            () => calc.clearLoanAmount(),
                            undoAction: () => calc.setLoanAmount(value: prev),
                          );
                        }
                      : null,
                ),
                const SizedBox(width: 6),
                _StatChip(
                  label: 'Rate',
                  value: calc.interestRate != null
                      ? CurrencyFormatter.formatPercent(
                          calc.interestRate,
                          decimals: 3,
                        )
                      : '--',
                  isSet: calc.interestRate != null,
                  onTap: () {
                    final parsed = double.tryParse(display.displayValue);
                    if (parsed != null && parsed != 0) {
                      _setFromDisplay(
                        context,
                        'Rate',
                        (v) => calc.setInterestRate(value: v),
                      );
                    } else {
                      calc.calculateInterestRate();
                    }
                  },
                  onLongPress: calc.interestRate != null
                      ? () {
                          _showChipOptions(
                            context,
                            'Rate',
                            CurrencyFormatter.formatPercent(
                              calc.interestRate,
                              decimals: 3,
                            ),
                            calc.interestRate!,
                            display,
                          );
                        }
                      : null,
                  onDoubleTap: calc.interestRate != null
                      ? () {
                          final prev = calc.interestRate;
                          _clearChipField(
                            context,
                            'Rate',
                            () => calc.clearInterestRate(),
                            undoAction: () => calc.setInterestRate(value: prev),
                          );
                        }
                      : null,
                ),
                const SizedBox(width: 6),
                _StatChip(
                  label: 'Term',
                  value: calc.termYears != null
                      ? '${CurrencyFormatter.formatNumber(calc.termYears, decimals: calc.termYears == calc.termYears!.roundToDouble() ? 0 : 1)}y'
                      : '--',
                  isSet: calc.termYears != null,
                  onTap: () {
                    // If there's a value in the display, set it as the term
                    final parsed = double.tryParse(display.displayValue);
                    if (parsed != null && parsed != 0) {
                      _setFromDisplay(
                        context,
                        'Term',
                        (v) => calc.setTermYears(value: v),
                      );
                    } else {
                      // Otherwise, solve for term if we have loan amount, payment, and interest rate
                      calc.calculateTerm();
                    }
                  },
                  onLongPress: calc.termYears != null
                      ? () {
                          final formattedTerm =
                              '${CurrencyFormatter.formatNumber(calc.termYears, decimals: calc.termYears == calc.termYears!.roundToDouble() ? 0 : 1)}y';
                          _showChipOptions(
                            context,
                            'Term',
                            formattedTerm,
                            calc.termYears!,
                            display,
                          );
                        }
                      : null,
                  onDoubleTap: calc.termYears != null
                      ? () {
                          final prev = calc.termYears;
                          _clearChipField(
                            context,
                            'Term',
                            () => calc.clearTermYears(),
                            undoAction: () => calc.setTermYears(value: prev),
                          );
                        }
                      : null,
                ),
                const SizedBox(width: 6),
                _StatChip(
                  label: calc.isInterestOnly ? 'I/O' : 'Pmt',
                  value: CurrencyFormatter.formatCompactCurrency(
                    calc.displayPayment,
                  ),
                  isSet: calc.displayPayment != null,
                  isInterestOnly: calc.isInterestOnly,
                  onTap: () {
                    final parsed = double.tryParse(display.displayValue);
                    if (parsed != null && parsed != 0) {
                      _setFromDisplay(
                        context,
                        'Payment',
                        (v) => calc.setPayment(value: v),
                      );
                    } else {
                      calc.calculate();
                    }
                  },
                  onLongPress: calc.payment != null
                      ? () {
                          _showChipOptions(
                            context,
                            'Payment',
                            CurrencyFormatter.formatCurrency(calc.payment),
                            calc.payment!,
                            display,
                          );
                        }
                      : () => _showPaymentOptions(context, calc, display),
                  onDoubleTap: calc.payment != null
                      ? () {
                          final prev = calc.payment;
                          _clearChipField(
                            context,
                            'Payment',
                            () => calc.clearPayment(),
                            undoAction: () => calc.setPayment(value: prev),
                          );
                        }
                      : null,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatDisplayValue(String rawValue) {
    final double? numValue = double.tryParse(rawValue);
    if (numValue == null) return rawValue;

    final dotIndex = rawValue.indexOf('.');
    if (dotIndex == -1) {
      return CurrencyFormatter.formatNumber(numValue, decimals: 0);
    }

    // Format integer part with commas; preserve the decimal portion exactly
    // as typed so "5.125" is never rounded to "5.13".
    final sign = numValue < 0 ? '-' : '';
    final intFormatted = CurrencyFormatter.formatNumber(
      numValue.truncateToDouble().abs(),
      decimals: 0,
    );
    final decimalPart = rawValue.substring(dotIndex);
    return '$sign$intFormatted$decimalPart';
  }

  void _setFromDisplay(
    BuildContext context,
    String label,
    void Function(double) setter, {
    bool allowZero = false,
  }) {
    final parsed = double.tryParse(display.displayValue);
    final canAssign =
        parsed != null && (parsed != 0 || (allowZero && display.hasTypedInput));
    if (canAssign) {
      display.clear();
      setter(parsed);
      if (calc.inputError == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$label = ${formatAssignedValue(label, parsed)}'),
            duration: const Duration(milliseconds: 800),
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.only(bottom: 80, left: 16, right: 16),
          ),
        );
      }
    }
  }

  String _getDisplayLabel(CalculatorProvider provider) {
    switch (provider.displayMode) {
      case PaymentDisplayMode.interestOnly:
        return 'INTEREST ONLY';
      case PaymentDisplayMode.piti:
        return 'MONTHLY PITI';
      case PaymentDisplayMode.standardPI:
        return 'MONTHLY P&I';
    }
  }

  void _showPaymentOptions(
    BuildContext context,
    CalculatorProvider provider,
    CalculatorDisplayNotifier displayNotifier,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => Consumer<CalculatorProvider>(
        builder: (context, liveProvider, _) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Payment Options',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              SwitchListTile(
                title: const Text('Interest Only Payment'),
                subtitle: Text(
                  liveProvider.isInterestOnly
                      ? 'Calculating interest-only payment'
                      : 'Standard P&I payment',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                value: liveProvider.isInterestOnly,
                onChanged: (_) => liveProvider.toggleInterestOnly(),
                activeTrackColor: const Color(0xFF7B68EE),
              ),
              const Divider(height: 24),
              TextButton.icon(
                icon: const Icon(Icons.info_outline),
                label: const Text('View PITI Breakdown'),
                onPressed: () {
                  Navigator.pop(sheetContext);
                  _showPitiBreakdown(context, liveProvider);
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  void _showPitiBreakdown(BuildContext context, CalculatorProvider provider) {
    final payment = provider.payment;
    final monthlyTax = (provider.propertyTax ?? 0) / 12;
    final monthlyIns = (provider.homeInsurance ?? 0) / 12;
    final monthlyPmi = (provider.mortgageInsurance ?? 0) / 12;
    final monthlyHoa = provider.monthlyExpenses ?? 0;
    final totalPiti =
        (payment ?? 0) + monthlyTax + monthlyIns + monthlyPmi + monthlyHoa;

    Widget row(String label, double? val, {bool isTotal = false}) {
      final formatted = val != null && val > 0
          ? CurrencyFormatter.formatCurrency(val)
          : '--';
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: isTotal ? 16 : 14,
                fontWeight: isTotal ? FontWeight.bold : FontWeight.normal,
              ),
            ),
            Text(
              formatted,
              style: TextStyle(
                fontSize: isTotal ? 18 : 14,
                fontWeight: isTotal ? FontWeight.bold : FontWeight.w500,
                color: isTotal ? Theme.of(context).colorScheme.primary : null,
              ),
            ),
          ],
        ),
      );
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'PITI Breakdown',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            row(
              provider.isInterestOnly
                  ? 'Interest Only'
                  : 'Principal & Interest',
              payment,
            ),
            row('Property Tax', monthlyTax),
            row('Home Insurance', monthlyIns),
            if (monthlyPmi > 0) row('Mortgage Insurance', monthlyPmi),
            if (monthlyHoa > 0) row('HOA/Expenses', monthlyHoa),
            const Divider(height: 24),
            row('Total Monthly', totalPiti, isTotal: true),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

void _clearChipField(
  BuildContext context,
  String label,
  VoidCallback clearAction, {
  VoidCallback? undoAction,
}) {
  HapticFeedback.mediumImpact();
  clearAction();
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text('$label cleared'),
      duration: const Duration(milliseconds: 2500),
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.only(bottom: 80, left: 16, right: 16),
      action: undoAction != null
          ? SnackBarAction(
              label: 'UNDO',
              textColor: AppTheme.accentGold,
              onPressed: () {
                HapticFeedback.lightImpact();
                undoAction();
              },
            )
          : null,
    ),
  );
}

void _showChipOptions(
  BuildContext context,
  String label,
  String? formattedValue,
  double? rawValue,
  CalculatorDisplayNotifier display, {
  EscrowPeriod? activePeriod,
  VoidCallback? onTogglePeriod,
}) {
  HapticFeedback.lightImpact();
  final box = context.findRenderObject() as RenderBox?;
  if (box == null) return;
  final position = box.localToGlobal(Offset.zero);
  final size = box.size;
  final headerText = formattedValue != null
      ? '$label${activePeriod != null ? ' (${activePeriod.label})' : ''}: $formattedValue'
      : '$label${activePeriod != null ? ' (${activePeriod.label})' : ''}';

  showMenu<String>(
    context: context,
    position: RelativeRect.fromLTRB(
      position.dx,
      position.dy + size.height,
      position.dx + size.width,
      position.dy + size.height,
    ),
    items: [
      PopupMenuItem<String>(
        enabled: false,
        child: Text(
          headerText,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      if (activePeriod != null && onTogglePeriod != null)
        PopupMenuItem<String>(
          value: 'toggle_unit',
          child: ListTile(
            dense: true,
            leading: const Icon(Icons.swap_horiz, size: 20),
            title: Text(
              'Switch to ${activePeriod.toggled.label} (${activePeriod.toggled.suffix})',
            ),
            contentPadding: EdgeInsets.zero,
          ),
        ),
      if (rawValue != null && formattedValue != null) ...[
        const PopupMenuItem<String>(
          value: 'copy',
          child: ListTile(
            dense: true,
            leading: Icon(Icons.copy, size: 20),
            title: Text('Copy'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        const PopupMenuItem<String>(
          value: 'edit',
          child: ListTile(
            dense: true,
            leading: Icon(Icons.edit, size: 20),
            title: Text('Edit'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
      ],
    ],
  ).then((action) {
    if (action == 'toggle_unit') {
      onTogglePeriod?.call();
      return;
    }
    if (rawValue == null || formattedValue == null) return;
    if (action == 'copy') {
      final cleanVal = rawValue == rawValue.roundToDouble()
          ? rawValue.toStringAsFixed(0)
          : rawValue.toStringAsFixed(2);
      Clipboard.setData(ClipboardData(text: cleanVal));
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('$label copied: $formattedValue'),
              duration: const Duration(milliseconds: 1500),
              behavior: SnackBarBehavior.floating,
              margin: const EdgeInsets.only(bottom: 80, left: 16, right: 16),
            ),
          );
      }
    } else if (action == 'edit') {
      final cleanVal = rawValue == rawValue.roundToDouble()
          ? rawValue.toStringAsFixed(0)
          : rawValue.toStringAsFixed(2);
      display.setDisplayValue(cleanVal);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                '$label loaded to display — edit & tap chip to save',
              ),
              duration: const Duration(milliseconds: 2500),
              behavior: SnackBarBehavior.floating,
              margin: const EdgeInsets.only(bottom: 80, left: 16, right: 16),
            ),
          );
      }
    }
  });
}

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.label,
    required this.value,
    required this.isSet,
    required this.onTap,
    this.onLongPress,
    this.onDoubleTap,
    this.isInterestOnly = false,
  });

  final String label;
  final String value;
  final bool isSet;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onDoubleTap;
  final bool isInterestOnly;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Tooltip(
        message: isSet
            ? '$label: Long-press for options, double-tap to clear'
            : '$label: Tap to set from display',
        waitDuration: const Duration(milliseconds: 500),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            onLongPress: onLongPress,
            onDoubleTap: onDoubleTap,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              decoration: BoxDecoration(
                color: isInterestOnly
                    ? const Color(0xFF7B68EE).withValues(alpha: 0.3)
                    : Colors.white.withValues(alpha: isSet ? 0.2 : 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isInterestOnly
                      ? const Color(0xFF7B68EE).withValues(alpha: 0.8)
                      : isSet
                      ? AppTheme.accentGold.withValues(alpha: 0.6)
                      : Colors.white.withValues(alpha: 0.2),
                  width: isSet || isInterestOnly ? 1.5 : 1,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      color: Colors.white.withValues(alpha: 0.7),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isSet
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.5),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SecondaryFieldsRow extends StatelessWidget {
  const _SecondaryFieldsRow({
    required this.calc,
    required this.display,
    required this.escrowUnits,
    required this.onSetAllPeriod,
    required this.onSetFieldPeriod,
  });

  final CalculatorProvider calc;
  final CalculatorDisplayNotifier display;
  final EscrowUnitPreferences escrowUnits;
  final ValueChanged<EscrowPeriod> onSetAllPeriod;
  final void Function(EscrowField field, EscrowPeriod period) onSetFieldPeriod;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Row 1: Purchase Price, Down Payment & Global /mo | /yr toggle
        Row(
          children: [
            _RowChip(
              label: 'Price',
              value: calc.price,
              color: AppTheme.loanButton,
              onTap: () => _setFromDisplay(
                context,
                'Price',
                (v) => calc.setPrice(value: v),
              ),
              onLongPress: calc.price != null
                  ? () {
                      _showChipOptions(
                        context,
                        'Price',
                        CurrencyFormatter.formatCurrency(calc.price),
                        calc.price!,
                        display,
                      );
                    }
                  : null,
              onDoubleTap: calc.price != null
                  ? () {
                      final prev = calc.price;
                      _clearChipField(
                        context,
                        'Price',
                        () => calc.clearPrice(),
                        undoAction: () => calc.setPrice(value: prev),
                      );
                    }
                  : null,
            ),
            Selector<CalculatorProvider, (double?, double?, double?)>(
              selector: (_, calc) =>
                  (calc.downPayment, calc.downPaymentPercentage, calc.price),
              builder: (context, values, _) {
                final (downPayment, downPaymentPct, price) = values;
                return _RowChip(
                  label: 'DnPmt',
                  value: downPayment,
                  // Stored value is a percent when < 100; show the dollar amount.
                  valueText: downPayment != null && downPayment < 100
                      ? (price != null
                            ? CurrencyFormatter.formatCompactCurrency(
                                price * downPayment / 100,
                              )
                            : CurrencyFormatter.formatPercent(
                                downPayment,
                                decimals: 2,
                              ))
                      : null,
                  color: AppTheme.successGreen,
                  onTap: () => _setFromDisplay(
                    context,
                    'Down Pmt',
                    (v) => calc.setDownPayment(value: v),
                    allowZero: true,
                  ),
                  onLongPress: downPayment != null
                      ? () {
                          _showChipOptions(
                            context,
                            'Down Payment',
                            LoanQuoteState.formatDownPaymentDisplay(
                              downPayment: downPayment,
                              price: calc.price,
                              loanAmount: calc.loanAmount,
                            ),
                            downPayment,
                            display,
                          );
                        }
                      : null,
                  onDoubleTap: downPayment != null
                      ? () {
                          final prev = downPayment;
                          _clearChipField(
                            context,
                            'Down Payment',
                            () => calc.clearDownPayment(),
                            undoAction: () => calc.setDownPayment(value: prev),
                          );
                        }
                      : null,
                  subtitle: downPaymentPct != null
                      ? CurrencyFormatter.formatPercent(
                          downPaymentPct,
                          decimals: 2,
                        )
                      : null,
                );
              },
            ),
            Padding(
              padding: const EdgeInsets.only(left: 2),
              child: _EscrowPeriodToggle(
                escrowUnits: escrowUnits,
                onSelectPeriod: onSetAllPeriod,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        // Row 2: Escrow / PITI chips (Tax, Ins, PMI, HOA)
        Row(
          children: [
            _buildEscrowChip(
              context: context,
              field: EscrowField.tax,
              storedValue: calc.propertyTax,
              color: AppTheme.pitiButton,
              onSave: (v) => calc.setPropertyTax(value: v),
              onClear: () => calc.clearPropertyTax(),
            ),
            _buildEscrowChip(
              context: context,
              field: EscrowField.insurance,
              storedValue: calc.homeInsurance,
              color: AppTheme.pitiButton,
              onSave: (v) => calc.setHomeInsurance(value: v),
              onClear: () => calc.clearHomeInsurance(),
            ),
            _buildEscrowChip(
              context: context,
              field: EscrowField.pmi,
              storedValue: calc.mortgageInsurance,
              color: AppTheme.primaryTeal,
              onSave: (v) => calc.setMortgageInsurance(value: v),
              onClear: () => calc.clearMortgageInsurance(),
            ),
            _buildEscrowChip(
              context: context,
              field: EscrowField.hoa,
              storedValue: calc.monthlyExpenses,
              color: AppTheme.warningOrange,
              onSave: (v) => calc.setMonthlyExpenses(value: v),
              onClear: () => calc.clearMonthlyExpenses(),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildEscrowChip({
    required BuildContext context,
    required EscrowField field,
    required double? storedValue,
    required Color color,
    required void Function(double?) onSave,
    required VoidCallback onClear,
  }) {
    final period = escrowUnits.periodFor(field);
    final displayedValue = storedValue != null
        ? EscrowUnitConverter.fromStoredValue(field, storedValue, period)
        : null;

    return Builder(
      builder: (chipContext) => _RowChip(
        label: field.label,
        unitBadge: period.suffix,
        value: displayedValue,
        color: color,
        onTap: () => _setFromDisplay(
          context,
          '${field.label}${period.suffix}',
          (entered) {
            final converted = EscrowUnitConverter.toStoredValue(
              field,
              entered,
              period,
            );
            onSave(converted);
          },
          allowZero: true,
        ),
        onLongPress: () => _showChipOptions(
          chipContext,
          field.displayName,
          displayedValue != null
              ? CurrencyFormatter.formatCurrency(displayedValue)
              : null,
          displayedValue,
          display,
          activePeriod: period,
          onTogglePeriod: () => onSetFieldPeriod(field, period.toggled),
        ),
        onDoubleTap: storedValue != null
            ? () {
                final prev = storedValue;
                _clearChipField(
                  context,
                  field.displayName,
                  onClear,
                  undoAction: () => onSave(prev),
                );
              }
            : null,
      ),
    );
  }

  void _setFromDisplay(
    BuildContext context,
    String label,
    void Function(double) setter, {
    bool allowZero = false,
  }) {
    final parsed = double.tryParse(display.displayValue);
    final canAssign =
        parsed != null && (parsed != 0 || (allowZero && display.hasTypedInput));
    if (canAssign) {
      display.clear();
      setter(parsed);
      if (calc.inputError == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$label = ${formatAssignedValue(label, parsed)}'),
            duration: const Duration(milliseconds: 800),
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.only(bottom: 80, left: 16, right: 16),
          ),
        );
      }
    }
  }
}

class _EscrowPeriodToggle extends StatelessWidget {
  const _EscrowPeriodToggle({
    required this.escrowUnits,
    required this.onSelectPeriod,
  });

  final EscrowUnitPreferences escrowUnits;
  final ValueChanged<EscrowPeriod> onSelectPeriod;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? Colors.white.withValues(alpha: 0.06)
        : Colors.grey.shade200;

    return Tooltip(
      message: 'Switch Tax, Ins, PMI & HOA between Monthly and Annual',
      child: Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.1)
                : Colors.grey.shade300,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _PeriodSegment(
              key: const Key('escrow_unit_toggle_mo'),
              label: '/mo',
              selected: escrowUnits.allMonthly,
              onTap: () => onSelectPeriod(EscrowPeriod.monthly),
            ),
            _PeriodSegment(
              key: const Key('escrow_unit_toggle_yr'),
              label: '/yr',
              selected: escrowUnits.allAnnual,
              onTap: () => onSelectPeriod(EscrowPeriod.annual),
            ),
          ],
        ),
      ),
    );
  }
}

class _PeriodSegment extends StatelessWidget {
  const _PeriodSegment({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final selectedBg = AppTheme.primaryTeal.withValues(
      alpha: isDark ? 0.35 : 0.18,
    );
    final selectedFg = isDark ? Colors.white : AppTheme.primaryNavy;
    final unselectedFg = isDark ? Colors.white60 : Colors.grey.shade700;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? selectedBg : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? selectedFg : unselectedFg,
          ),
        ),
      ),
    );
  }
}

/// Confirmation text for a value assigned from the display: rate and term are
/// not dollars, and a down payment under 100 is a percent (see LoanQuoteState).
@visibleForTesting
String formatAssignedValue(String label, double v) {
  switch (label) {
    case 'Rate':
      return CurrencyFormatter.formatPercent(v, decimals: 3);
    case 'Term':
      return '${CurrencyFormatter.formatNumber(v, decimals: v == v.roundToDouble() ? 0 : 1)} yrs';
    case 'Down Pmt':
      if (v < 100) return CurrencyFormatter.formatPercent(v, decimals: 2);
  }
  return CurrencyFormatter.formatCurrency(v);
}

class _RowChip extends StatelessWidget {
  const _RowChip({
    required this.label,
    required this.value,
    required this.color,
    required this.onTap,
    this.unitBadge,
    this.onLongPress,
    this.onDoubleTap,
    this.subtitle,
    this.valueText,
  });

  final String label;
  final String? unitBadge;
  final double? value;
  final String? valueText;
  final Color color;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onDoubleTap;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasValue = value != null;
    final tooltipText = unitBadge != null
        ? (hasValue
              ? '$label$unitBadge: Tap to set, long-press to switch /mo or /yr, double-tap to clear'
              : '$label$unitBadge: Tap to set from display, long-press to switch /mo or /yr')
        : (hasValue
              ? '$label: Long-press for options, double-tap to clear'
              : '$label: Tap to set from display');

    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Tooltip(
          message: tooltipText,
          waitDuration: const Duration(milliseconds: 500),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              onLongPress: onLongPress,
              onDoubleTap: onDoubleTap,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                decoration: BoxDecoration(
                  color: hasValue
                      ? color.withValues(alpha: isDark ? 0.15 : 0.1)
                      : (isDark
                            ? Colors.white.withValues(alpha: 0.05)
                            : Colors.grey.shade200),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                              color: hasValue ? color : Colors.grey,
                            ),
                          ),
                        ),
                        if (unitBadge != null)
                          Text(
                            unitBadge!,
                            style: TextStyle(
                              fontSize: 8,
                              fontWeight: FontWeight.w500,
                              color: hasValue
                                  ? color.withValues(alpha: 0.85)
                                  : Colors.grey.shade500,
                            ),
                          ),
                      ],
                    ),
                    Text(
                      hasValue
                          ? (valueText ??
                                CurrencyFormatter.formatCompactCurrency(value))
                          : '--',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: hasValue
                            ? (isDark ? Colors.white : Colors.black87)
                            : Colors.grey,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 8,
                          fontWeight: FontWeight.w500,
                          color: color.withValues(alpha: 0.8),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ModernKeypad extends StatelessWidget {
  const _ModernKeypad({
    required this.displayProvider,
    required this.calculatorProvider,
  });

  final CalculatorDisplayNotifier displayProvider;
  final CalculatorProvider calculatorProvider;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final numBg = isDark ? const Color(0xFF374151) : Colors.white;
    final numFg = isDark ? Colors.white : Colors.black87;
    final opBg = AppTheme.primaryTeal;
    const opFg = Colors.white;

    return Container(
      padding: const EdgeInsets.all(8),
      child: Column(
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CalculatorButton(
                  text: 'AC',
                  onPressed: () {
                    calculatorProvider.clearAll();
                    displayProvider.clearAll();
                  },
                  backgroundColor: AppTheme.errorRed,
                  foregroundColor: Colors.white,
                ),
                CalculatorButton(
                  text: '⌫',
                  semanticLabel: 'Backspace',
                  icon: Icons.backspace_outlined,
                  onPressed: displayProvider.backspace,
                  onLongPress: displayProvider.clear,
                  backgroundColor: numBg,
                  foregroundColor: numFg,
                ),
                CalculatorButton(
                  text: '%',
                  onPressed: displayProvider.calculatePercent,
                  backgroundColor: numBg,
                  foregroundColor: numFg,
                ),
                CalculatorButton(
                  text: '÷',
                  onPressed: () => displayProvider.performOperation('/'),
                  backgroundColor: opBg,
                  foregroundColor: opFg,
                ),
              ],
            ),
          ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CalculatorButton(
                  text: '7',
                  onPressed: () => displayProvider.inputDigit('7'),
                  backgroundColor: numBg,
                  foregroundColor: numFg,
                ),
                CalculatorButton(
                  text: '8',
                  onPressed: () => displayProvider.inputDigit('8'),
                  backgroundColor: numBg,
                  foregroundColor: numFg,
                ),
                CalculatorButton(
                  text: '9',
                  onPressed: () => displayProvider.inputDigit('9'),
                  backgroundColor: numBg,
                  foregroundColor: numFg,
                ),
                CalculatorButton(
                  text: '×',
                  onPressed: () => displayProvider.performOperation('x'),
                  backgroundColor: opBg,
                  foregroundColor: opFg,
                ),
              ],
            ),
          ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CalculatorButton(
                  text: '4',
                  onPressed: () => displayProvider.inputDigit('4'),
                  backgroundColor: numBg,
                  foregroundColor: numFg,
                ),
                CalculatorButton(
                  text: '5',
                  onPressed: () => displayProvider.inputDigit('5'),
                  backgroundColor: numBg,
                  foregroundColor: numFg,
                ),
                CalculatorButton(
                  text: '6',
                  onPressed: () => displayProvider.inputDigit('6'),
                  backgroundColor: numBg,
                  foregroundColor: numFg,
                ),
                CalculatorButton(
                  text: '−',
                  onPressed: () => displayProvider.performOperation('-'),
                  backgroundColor: opBg,
                  foregroundColor: opFg,
                ),
              ],
            ),
          ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CalculatorButton(
                  text: '1',
                  onPressed: () => displayProvider.inputDigit('1'),
                  backgroundColor: numBg,
                  foregroundColor: numFg,
                ),
                CalculatorButton(
                  text: '2',
                  onPressed: () => displayProvider.inputDigit('2'),
                  backgroundColor: numBg,
                  foregroundColor: numFg,
                ),
                CalculatorButton(
                  text: '3',
                  onPressed: () => displayProvider.inputDigit('3'),
                  backgroundColor: numBg,
                  foregroundColor: numFg,
                ),
                CalculatorButton(
                  text: '+',
                  onPressed: () => displayProvider.performOperation('+'),
                  backgroundColor: opBg,
                  foregroundColor: opFg,
                ),
              ],
            ),
          ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CalculatorButton(
                  text: '00',
                  onPressed: () {
                    displayProvider.inputDigit('0');
                    displayProvider.inputDigit('0');
                  },
                  backgroundColor: numBg,
                  foregroundColor: numFg,
                ),
                CalculatorButton(
                  text: '0',
                  onPressed: () => displayProvider.inputDigit('0'),
                  backgroundColor: numBg,
                  foregroundColor: numFg,
                ),
                CalculatorButton(
                  text: '.',
                  onPressed: displayProvider.inputDecimal,
                  backgroundColor: numBg,
                  foregroundColor: numFg,
                ),
                CalculatorButton(
                  text: '=',
                  onPressed: displayProvider.calculateResult,
                  backgroundColor: AppTheme.accentGold,
                  foregroundColor: Colors.white,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
