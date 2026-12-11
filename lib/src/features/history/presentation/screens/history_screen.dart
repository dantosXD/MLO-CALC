import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:loan_ranger/src/core/models/calculation_history.dart';
import 'package:loan_ranger/src/core/navigation/app_router.dart';
import 'package:loan_ranger/src/features/calculator/application/controllers/history_controller.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/calculator_provider.dart';
import 'package:loan_ranger/src/features/comparison/application/providers/comparison_provider.dart';
import 'package:loan_ranger/src/theme/app_theme.dart';
import 'package:provider/provider.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  String _type =
      'all'; // all | payment | loan_amount | term | interest_rate | qualification
  bool _selectionMode = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _toggleSelectionMode() {
    setState(() {
      _selectionMode = !_selectionMode;
      if (!_selectionMode) {
        // Clear selections when exiting selection mode
        context.read<ComparisonProvider>().clearSelections();
      }
    });
  }

  void _startComparison(BuildContext context) {
    final comparisonProvider = context.read<ComparisonProvider>();
    final historyController = context
        .read<CalculatorProvider>()
        .historyController;

    if (!comparisonProvider.canCompare) return;

    final comparisonData = comparisonProvider.buildComparison(
      historyController.entries,
    );

    if (comparisonData != null) {
      context.read<AppRouter>().openComparison(comparisonData);
    }
  }

  @override
  Widget build(BuildContext context) {
    final calculatorProvider = context.read<CalculatorProvider>();
    final historyController = calculatorProvider.historyController;

    return AnimatedBuilder(
      animation: historyController,
      builder: (context, _) {
        final entries = _filtered(historyController.entries);

        return Column(
          children: [
            _buildToolbar(context, historyController),
            _buildChips(),
            const SizedBox(height: 8),
            Expanded(
              child: entries.isEmpty
                  ? _empty(
                      hasFilter: _type != 'all' || _query.isNotEmpty,
                      onClearFilters: () => setState(() {
                        _type = 'all';
                        _query = '';
                        _searchController.clear();
                      }),
                    )
                  : ListView.builder(
                      itemCount: entries.length,
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                      itemBuilder: (context, i) =>
                          Selector<ComparisonProvider, bool>(
                            selector: (_, comparison) =>
                                comparison.isSelected(entries[i].id),
                            builder: (context, isSelected, _) => _HistoryCard(
                              entry: entries[i],
                              onApply: () {
                                calculatorProvider.applyHistoryEntry(
                                  entries[i],
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Applied "${entries[i].title}" to calculator',
                                    ),
                                  ),
                                );
                              },
                              onDelete: () {
                                historyController.remove(entries[i].id);
                                context
                                    .read<ComparisonProvider>()
                                    .removeSelection(entries[i].id);
                              },
                              selected: isSelected,
                              selectionMode: _selectionMode,
                              onSelect: () => context
                                  .read<ComparisonProvider>()
                                  .toggleSelection(entries[i].id),
                              onLongPress: () {
                                if (!_selectionMode) {
                                  _toggleSelectionMode();
                                  context
                                      .read<ComparisonProvider>()
                                      .toggleSelection(entries[i].id);
                                }
                              },
                            ),
                          ),
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildToolbar(
    BuildContext context,
    HistoryController historyController,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: 'Search history (loan, rate, term, notes)...',
                border: const OutlineInputBorder(),
                isDense: true,
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () => setState(() {
                          _query = '';
                          _searchController.clear();
                        }),
                      )
                    : null,
              ),
              onChanged: (v) => setState(() => _query = v.trim()),
            ),
          ),
          const SizedBox(width: 8),
          Consumer<ComparisonProvider>(
            builder: (context, comparisonProvider, _) {
              if (_selectionMode) {
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Tooltip(
                      message: 'Compare selected',
                      child: IconButton(
                        icon: Badge(
                          label: Text('${comparisonProvider.selectionCount}'),
                          child: const Icon(Icons.compare_arrows),
                        ),
                        onPressed: comparisonProvider.canCompare
                            ? () => _startComparison(context)
                            : null,
                      ),
                    ),
                    Tooltip(
                      message: 'Exit selection',
                      child: IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: _toggleSelectionMode,
                      ),
                    ),
                  ],
                );
              }
              return Tooltip(
                message: 'Compare calculations',
                child: IconButton(
                  icon: const Icon(Icons.compare_arrows),
                  onPressed: historyController.entries.length >= 2
                      ? _toggleSelectionMode
                      : null,
                ),
              );
            },
          ),
          Tooltip(
            message: 'Clear all history',
            child: IconButton(
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: historyController.entries.isEmpty
                  ? null
                  : () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (c) => AlertDialog(
                          title: const Text('Clear all history?'),
                          content: const Text(
                            'This will permanently remove all saved calculations.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(c, false),
                              child: const Text('Cancel'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(c, true),
                              child: const Text('Clear'),
                            ),
                          ],
                        ),
                      );
                      if (ok == true) {
                        historyController.clear();
                        if (context.mounted) {
                          context.read<ComparisonProvider>().clearSelections();
                          if (_selectionMode) {
                            setState(() => _selectionMode = false);
                          }
                        }
                      }
                    },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChips() {
    final types = <String, (String, IconData)>{
      'all': ('All', Icons.filter_alt_outlined),
      'payment': ('Payment', Icons.payments_outlined),
      'loan_amount': ('Loan Amount', Icons.account_balance_outlined),
      'term': ('Term', Icons.schedule_outlined),
      'interest_rate': ('Rate', Icons.percent_outlined),
      'qualification': ('Qualification', Icons.verified_user_outlined),
    };
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: types.entries.map((e) {
          final selected = _type == e.key;
          return Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ChoiceChip(
              label: Row(
                children: [
                  Icon(e.value.$2, size: 16),
                  const SizedBox(width: 6),
                  Text(e.value.$1),
                ],
              ),
              selected: selected,
              onSelected: (_) => setState(() => _type = e.key),
            ),
          );
        }).toList(),
      ),
    );
  }

  List<CalculationEntry> _filtered(List<CalculationEntry> source) {
    Iterable<CalculationEntry> items = source;
    if (_type != 'all') {
      items = items.where((e) => e.type.storageName == _type);
    }
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      items = items.where((e) {
        if (e.title.toLowerCase().contains(q) ||
            e.summary.toLowerCase().contains(q) ||
            (e.notes ?? '').toLowerCase().contains(q)) {
          return true;
        }
        return e.outputFields.any((f) => _fieldMatches(f, q)) ||
            e.inputFields.any((f) => _fieldMatches(f, q));
      });
    }
    return items.toList();
  }

  static bool _fieldMatches(CalculationCopyField field, String query) {
    return field.label.toLowerCase().contains(query) ||
        field.displayValue.toLowerCase().contains(query) ||
        field.copyValue.toLowerCase().contains(query);
  }

  Widget _empty({bool hasFilter = false, VoidCallback? onClearFilters}) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            hasFilter ? Icons.search_off : Icons.history,
            size: 64,
            color: Colors.grey,
          ),
          const SizedBox(height: 12),
          Text(
            hasFilter ? 'No matching calculations' : 'No history yet',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            hasFilter
                ? 'Try clearing your search or filter.'
                : 'Perform a calculation to see it here.',
            style: const TextStyle(color: Colors.grey),
          ),
          if (hasFilter && onClearFilters != null) ...[
            const SizedBox(height: 12),
            TextButton(
              onPressed: onClearFilters,
              child: const Text('Clear filters'),
            ),
          ],
        ],
      ),
    );
  }
}

class _HistoryCard extends StatefulWidget {
  final CalculationEntry entry;
  final VoidCallback onApply;
  final VoidCallback onDelete;
  final bool selected;
  final bool selectionMode;
  final VoidCallback onSelect;
  final VoidCallback onLongPress;

  const _HistoryCard({
    required this.entry,
    required this.onApply,
    required this.onDelete,
    required this.selected,
    required this.selectionMode,
    required this.onSelect,
    required this.onLongPress,
  });

  @override
  State<_HistoryCard> createState() => _HistoryCardState();
}

class _HistoryCardState extends State<_HistoryCard> {
  String? _copiedKey;
  Timer? _copiedTimer;

  @override
  void dispose() {
    _copiedTimer?.cancel();
    super.dispose();
  }

  void _markCopied(String key) {
    _copiedTimer?.cancel();
    setState(() => _copiedKey = key);
    _copiedTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) {
        setState(() => _copiedKey = null);
      }
    });
  }

  Future<void> _copyField(CalculationCopyField field) async {
    await Clipboard.setData(ClipboardData(text: field.copyValue));
    unawaited(HapticFeedback.selectionClick());
    if (!mounted) return;
    _markCopied(field.key);
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        content: Text('Copied ${field.label}: ${field.copyValue}'),
        duration: const Duration(milliseconds: 2200),
        behavior: SnackBarBehavior.floating,
        action: field.formattedCopyValue != field.copyValue
            ? SnackBarAction(
                label: 'Formatted',
                onPressed: () {
                  unawaited(
                    Clipboard.setData(
                      ClipboardData(text: field.formattedCopyValue),
                    ),
                  );
                },
              )
            : null,
      ),
    );
  }

  Future<void> _copyText({
    required String copiedKey,
    required String text,
    required String message,
  }) async {
    await Clipboard.setData(ClipboardData(text: text));
    unawaited(HapticFeedback.selectionClick());
    if (!mounted) return;
    _markCopied(copiedKey);
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(milliseconds: 2200),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entry = widget.entry;
    final outputs = entry.outputFields;
    final inputs = entry.inputFields;
    final notes = entry.notes?.trim();

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: widget.selected
            ? BorderSide(color: theme.colorScheme.primary, width: 2)
            : BorderSide.none,
      ),
      color: widget.selected
          ? theme.colorScheme.primaryContainer.withValues(alpha: 0.3)
          : null,
      child: InkWell(
        onLongPress: widget.onLongPress,
        onTap: widget.selectionMode ? widget.onSelect : null,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (widget.selectionMode)
                    Checkbox(
                      value: widget.selected,
                      onChanged: (_) => widget.onSelect(),
                    )
                  else
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: theme.colorScheme.primaryContainer,
                      child: Icon(
                        _iconFor(entry.type),
                        size: 18,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _fmt(entry.timestamp),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!widget.selectionMode)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Copy all values',
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            _copiedKey == '__all__'
                                ? Icons.check_rounded
                                : Icons.copy_all_outlined,
                            color: _copiedKey == '__all__'
                                ? AppTheme.successGreen
                                : null,
                          ),
                          onPressed: () => unawaited(
                            _copyText(
                              copiedKey: '__all__',
                              text: entry.toCopySummary(),
                              message: 'Copied "${entry.title}" summary',
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Apply to calculator',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.playlist_add_check_outlined),
                          onPressed: widget.onApply,
                        ),
                        IconButton(
                          tooltip: 'Delete',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            final ok = await showDialog<bool>(
                              context: context,
                              builder: (c) => AlertDialog(
                                title: const Text('Delete entry?'),
                                content: Text(entry.summary),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(c, false),
                                    child: const Text('Cancel'),
                                  ),
                                  FilledButton(
                                    onPressed: () => Navigator.pop(c, true),
                                    child: const Text('Delete'),
                                  ),
                                ],
                              ),
                            );
                            if (ok == true) widget.onDelete();
                          },
                        ),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (outputs.isEmpty && inputs.isEmpty)
                    Text(
                      entry.summary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    )
                  else ...[
                    if (outputs.isNotEmpty)
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          for (final field in outputs)
                            _CopyValueChip(
                              key: Key(
                                'history_copy_${entry.id}_out_${field.key}',
                              ),
                              field: field,
                              copied: _copiedKey == field.key,
                              isOutput: true,
                              onTap: widget.selectionMode
                                  ? null
                                  : () => unawaited(_copyField(field)),
                            ),
                        ],
                      ),
                    if (outputs.isNotEmpty && inputs.isNotEmpty)
                      const SizedBox(height: 8),
                    if (inputs.isNotEmpty)
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final field in inputs)
                            _CopyValueChip(
                              key: Key(
                                'history_copy_${entry.id}_in_${field.key}',
                              ),
                              field: field,
                              copied: _copiedKey == field.key,
                              isOutput: false,
                              onTap: widget.selectionMode
                                  ? null
                                  : () => unawaited(_copyField(field)),
                            ),
                        ],
                      ),
                  ],
                  if (notes != null && notes.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _NoteCopyRow(
                      notes: notes,
                      copied: _copiedKey == '__notes__',
                      onTap: widget.selectionMode
                          ? null
                          : () => unawaited(
                              _copyText(
                                copiedKey: '__notes__',
                                text: notes,
                                message: 'Copied note',
                              ),
                            ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static IconData _iconFor(CalculationEntryType type) => switch (type) {
    CalculationEntryType.payment => Icons.payments_outlined,
    CalculationEntryType.loanAmount => Icons.account_balance_outlined,
    CalculationEntryType.term => Icons.schedule_outlined,
    CalculationEntryType.interestRate => Icons.percent_outlined,
    CalculationEntryType.qualification => Icons.verified_user_outlined,
  };

  static String _fmt(DateTime dt) {
    return '${dt.year}-${_two(dt.month)}-${_two(dt.day)} ${_two(dt.hour)}:${_two(dt.minute)}';
  }

  static String _two(int n) => n.toString().padLeft(2, '0');
}

class _NoteCopyRow extends StatelessWidget {
  const _NoteCopyRow({
    required this.notes,
    required this.copied,
    required this.onTap,
  });

  final String notes;
  final bool copied;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            copied ? Icons.check_rounded : Icons.notes_outlined,
            size: 14,
            color: copied
                ? AppTheme.successGreen
                : theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              notes,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return content;

    return Semantics(
      button: true,
      label: 'Copy note: $notes',
      child: Tooltip(
        message: 'Tap to copy note',
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: content,
        ),
      ),
    );
  }
}

class _CopyValueChip extends StatelessWidget {
  const _CopyValueChip({
    super.key,
    required this.field,
    required this.copied,
    required this.isOutput,
    required this.onTap,
  });

  final CalculationCopyField field;
  final bool copied;
  final bool isOutput;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final colorScheme = theme.colorScheme;

    final Color backgroundColor;
    final Color borderColor;
    final Color labelColor;
    final Color iconColor;

    if (copied) {
      backgroundColor = AppTheme.successGreen.withValues(
        alpha: isDark ? 0.22 : 0.12,
      );
      borderColor = AppTheme.successGreen;
      labelColor = AppTheme.successGreen;
      iconColor = AppTheme.successGreen;
    } else if (isOutput) {
      backgroundColor = colorScheme.primary.withValues(
        alpha: isDark ? 0.22 : 0.10,
      );
      borderColor = colorScheme.primary.withValues(alpha: 0.45);
      labelColor = colorScheme.primary;
      iconColor = colorScheme.primary;
    } else {
      backgroundColor = colorScheme.surfaceContainerHighest.withValues(
        alpha: isDark ? 0.45 : 0.55,
      );
      borderColor = colorScheme.outlineVariant;
      labelColor = colorScheme.onSurfaceVariant;
      iconColor = colorScheme.onSurfaceVariant;
    }

    final chipBody = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: EdgeInsets.symmetric(
        horizontal: isOutput ? 12 : 10,
        vertical: isOutput ? 8 : 7,
      ),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: borderColor,
          width: isOutput || copied ? 1.2 : 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: isOutput
                        ? 'Output · ${field.label}: '
                        : '${field.label}: ',
                    style:
                        (isOutput
                                ? theme.textTheme.bodySmall
                                : theme.textTheme.labelMedium)
                            ?.copyWith(
                              color: labelColor,
                              fontWeight: isOutput
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                  ),
                  TextSpan(
                    text: field.displayValue,
                    style:
                        (isOutput
                                ? theme.textTheme.titleSmall
                                : theme.textTheme.bodyMedium)
                            ?.copyWith(
                              color: colorScheme.onSurface,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                  ),
                ],
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 6),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 150),
            child: Icon(
              copied ? Icons.check_rounded : Icons.content_copy_rounded,
              key: ValueKey<bool>(copied),
              size: isOutput ? 16 : 14,
              color: iconColor,
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return chipBody;

    return Semantics(
      button: true,
      label: 'Copy ${field.label}: ${field.displayValue}',
      child: Tooltip(
        message: 'Tap to copy ${field.label} (${field.copyValue})',
        waitDuration: const Duration(milliseconds: 400),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(10),
            child: chipBody,
          ),
        ),
      ),
    );
  }
}
