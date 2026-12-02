import 'package:flutter/material.dart';
import 'package:loan_ranger/src/core/navigation/app_router.dart';
import 'package:loan_ranger/src/core/utils/formatters.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/calculator_provider.dart';
import 'package:loan_ranger/src/features/qualification/application/providers/qualifying_ratios_provider.dart';
import 'package:provider/provider.dart';

import '../../application/providers/loan_programs_provider.dart';

import '../../domain/models/loan_program.dart';

class LoanProgramsScreen extends StatelessWidget {
  const LoanProgramsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Loan Programs'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Add Custom Program',
            onPressed: () => _showProgramEditor(context, null),
          ),
        ],
      ),
      body: Consumer<LoanProgramsProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Selected Program Card
              if (provider.selectedProgram != null) ...[
                _SelectedProgramCard(
                  program: provider.selectedProgram!,
                  isModified: provider.isBuiltInModified(
                    provider.selectedProgram!.id,
                  ),
                  onEdit: () =>
                      _showProgramEditor(context, provider.selectedProgram!),
                ),
                const SizedBox(height: 24),
              ],

              // Built-in Programs
              Text(
                'Built-in Programs',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ...provider.builtInPrograms.map(
                (p) => _ProgramCard(
                  program: p,
                  isSelected: p.id == provider.selectedProgram?.id,
                  isModified: provider.isBuiltInModified(p.id),
                  onSelect: () => _selectProgram(context, provider, p),
                  onUse: () => _useInCalculator(context, provider, p),
                  onDuplicate: () => _duplicateProgram(context, provider, p),
                  onEdit: () => _showProgramEditor(context, p),
                  onReset: provider.isBuiltInModified(p.id)
                      ? () => _resetProgram(context, provider, p)
                      : null,
                  onDelete: null, // Can't delete built-in
                ),
              ),

              // Custom Programs
              if (provider.customPrograms.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text(
                  'Custom Programs',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                ...provider.customPrograms.map(
                  (p) => _ProgramCard(
                    program: p,
                    isSelected: p.id == provider.selectedProgram?.id,
                    onSelect: () => _selectProgram(context, provider, p),
                    onUse: () => _useInCalculator(context, provider, p),
                    onDuplicate: () => _duplicateProgram(context, provider, p),
                    onEdit: () => _showProgramEditor(context, p),
                    onDelete: () => _deleteProgram(context, provider, p),
                  ),
                ),
              ],

              const SizedBox(height: 80), // Space for FAB
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showProgramEditor(context, null),
        icon: const Icon(Icons.add),
        label: const Text('New Program'),
      ),
    );
  }

  void _showProgramEditor(BuildContext context, LoanProgram? program) {
    context.read<AppRouter>().openLoanProgramEditor(program: program);
  }

  void _selectProgram(
    BuildContext context,
    LoanProgramsProvider provider,
    LoanProgram program,
  ) {
    // Select the program
    provider.selectProgram(program);

    // Sync the program's DTI ratios to QualifyingRatiosProvider & CalculatorProvider
    final ratio = program.toQualifyingRatio();
    Provider.of<QualifyingRatiosProvider?>(
      context,
      listen: false,
    )?.selectRatio(ratio);
    Provider.of<CalculatorProvider?>(
      context,
      listen: false,
    )?.setQualRatio1(ratio);

    final housingLabel = program.housingRatio <= 0
        ? 'N/A'
        : CurrencyFormatter.formatPercent(program.housingRatio, decimals: 2);
    final debtLabel = program.debtRatio <= 0
        ? 'N/A'
        : CurrencyFormatter.formatPercent(program.debtRatio, decimals: 2);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Selected "${program.name}" ($housingLabel/$debtLabel)',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _useInCalculator(
    BuildContext context,
    LoanProgramsProvider provider,
    LoanProgram program,
  ) {
    _selectProgram(context, provider, program);
    context.read<CalculatorProvider>().applyLoanProgram(program);
    Navigator.of(context).maybePop();
  }

  Future<void> _duplicateProgram(
    BuildContext context,
    LoanProgramsProvider provider,
    LoanProgram program,
  ) async {
    try {
      final newProgram = await provider.duplicateProgram(program);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Created "${newProgram.name}"')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not duplicate program: $e')),
        );
      }
    }
  }

  Future<void> _resetProgram(
    BuildContext context,
    LoanProgramsProvider provider,
    LoanProgram program,
  ) async {
    final wasSelected = provider.selectedProgram?.id == program.id;
    final ratiosProvider = Provider.of<QualifyingRatiosProvider?>(
      context,
      listen: false,
    );
    final calcProvider = Provider.of<CalculatorProvider?>(
      context,
      listen: false,
    );
    try {
      final restored = await provider.resetBuiltInProgram(program.id);
      if (wasSelected) {
        final ratio = restored.toQualifyingRatio();
        await ratiosProvider?.selectRatio(ratio);
        calcProvider?.setQualRatio1(ratio);
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Reset "${restored.name}" to defaults')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not reset program: $e')));
      }
    }
  }

  Future<void> _deleteProgram(
    BuildContext context,
    LoanProgramsProvider provider,
    LoanProgram program,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete Program?'),
        content: Text('Are you sure you want to delete "${program.name}"?'),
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

    if (confirmed == true) {
      final wasSelected = provider.selectedProgram?.id == program.id;
      final ratiosProvider = context.mounted
          ? Provider.of<QualifyingRatiosProvider?>(context, listen: false)
          : null;
      final calcProvider = context.mounted
          ? Provider.of<CalculatorProvider?>(context, listen: false)
          : null;
      try {
        await provider.deleteProgram(program.id);
        if (wasSelected && provider.selectedProgram != null) {
          final fallbackRatio = provider.selectedProgram!.toQualifyingRatio();
          await ratiosProvider?.selectRatio(fallbackRatio);
          calcProvider?.setQualRatio1(fallbackRatio);
        }
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Program deleted')));
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not delete program: $e')),
          );
        }
      }
    }
  }
}

class _SelectedProgramCard extends StatelessWidget {
  final LoanProgram program;
  final bool isModified;
  final VoidCallback onEdit;

  const _SelectedProgramCard({
    required this.program,
    required this.isModified,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mi = program.miConfig;
    return Card(
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.check_circle,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isModified ? 'Active Program (Edited)' : 'Active Program',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(
                    Icons.edit,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                  tooltip: 'Edit Program Figures',
                  onPressed: onEdit,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              program.name,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              program.description,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _InfoChip(
                  label: 'DTI',
                  value:
                      '${CurrencyFormatter.formatPercent(program.housingRatio, decimals: 2)}/${CurrencyFormatter.formatPercent(program.debtRatio, decimals: 2)}',
                ),
                _InfoChip(
                  label: 'Min Down',
                  value: CurrencyFormatter.formatPercent(
                    program.minDownPaymentPercent,
                    decimals: 2,
                  ),
                ),
                if (program.maxLoanAmount != null)
                  _InfoChip(
                    label: 'Max Loan',
                    value: '\$${_formatNumber(program.maxLoanAmount!)}',
                  ),
                if (mi?.upfrontPercent != null)
                  _InfoChip(
                    label: 'Upfront MI',
                    value: CurrencyFormatter.formatPercent(
                      mi!.upfrontPercent!,
                      decimals: 2,
                    ),
                  ),
                if (mi?.annualPercent != null)
                  _InfoChip(
                    label: 'Annual MI',
                    value: CurrencyFormatter.formatPercent(
                      mi!.annualPercent!,
                      decimals: 2,
                    ),
                  ),
                if (mi?.fundingFeePercent != null)
                  _InfoChip(
                    label: 'Funding Fee',
                    value: CurrencyFormatter.formatPercent(
                      mi!.fundingFeePercent!,
                      decimals: 2,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _formatNumber(double value) {
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}M';
    } else if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(0)}K';
    }
    return value.toStringAsFixed(0);
  }
}

class _InfoChip extends StatelessWidget {
  final String label;
  final String value;

  const _InfoChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$label: ', style: Theme.of(context).textTheme.labelSmall),
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

class _ProgramCard extends StatelessWidget {
  final LoanProgram program;
  final bool isSelected;
  final bool isModified;
  final VoidCallback onSelect;
  final VoidCallback onUse;
  final VoidCallback? onDuplicate;
  final VoidCallback? onEdit;
  final VoidCallback? onReset;
  final VoidCallback? onDelete;

  const _ProgramCard({
    required this.program,
    required this.isSelected,
    this.isModified = false,
    required this.onSelect,
    required this.onUse,
    this.onDuplicate,
    this.onEdit,
    this.onReset,
    this.onDelete,
  });

  String _subtitleText() {
    final housing = program.housingRatio <= 0
        ? 'N/A'
        : CurrencyFormatter.formatPercent(program.housingRatio, decimals: 2);
    final debt = program.debtRatio <= 0
        ? 'N/A'
        : CurrencyFormatter.formatPercent(program.debtRatio, decimals: 2);
    final parts = <String>[
      'DTI: $housing/$debt',
      'Min Down: ${CurrencyFormatter.formatPercent(program.minDownPaymentPercent, decimals: 2)}',
    ];
    if (program.maxLoanAmount != null) {
      parts.add(
        'Max: ${_SelectedProgramCard._formatNumber(program.maxLoanAmount!)}',
      );
    }
    final mi = program.miConfig;
    if (mi != null) {
      if (mi.upfrontPercent != null && mi.upfrontPercent! > 0) {
        parts.add(
          'UF: ${CurrencyFormatter.formatPercent(mi.upfrontPercent!, decimals: 2)}',
        );
      }
      if (mi.annualPercent != null && mi.annualPercent! > 0) {
        parts.add(
          'MI: ${CurrencyFormatter.formatPercent(mi.annualPercent!, decimals: 2)}',
        );
      }
      if (mi.fundingFeePercent != null && mi.fundingFeePercent! > 0) {
        parts.add(
          'FF: ${CurrencyFormatter.formatPercent(mi.fundingFeePercent!, decimals: 2)}',
        );
      }
    }
    return parts.join(' • ');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: isSelected
            ? BorderSide(color: theme.colorScheme.primary, width: 2)
            : BorderSide.none,
      ),
      child: InkWell(
        onTap: onSelect,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              // Program Type Icon
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: _getTypeColor(
                    program.type,
                    context,
                  ).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(
                  child: Text(
                    _getTypeAbbrev(program.type),
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: _getTypeColor(program.type, context),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Program Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            program.name,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isModified)
                          Container(
                            margin: const EdgeInsets.only(right: 6),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.secondaryContainer,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Edited',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSecondaryContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        if (isSelected)
                          Icon(
                            Icons.check_circle,
                            color: theme.colorScheme.primary,
                            size: 20,
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _subtitleText(),
                      style: theme.textTheme.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              // Actions
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert),
                onSelected: (value) {
                  switch (value) {
                    case 'select':
                      onSelect();
                      break;
                    case 'use':
                      onUse();
                      break;
                    case 'edit':
                      onEdit?.call();
                      break;
                    case 'reset':
                      onReset?.call();
                      break;
                    case 'duplicate':
                      onDuplicate?.call();
                      break;
                    case 'delete':
                      onDelete?.call();
                      break;
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'select',
                    child: ListTile(
                      leading: Icon(Icons.check),
                      title: Text('Select'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'use',
                    child: ListTile(
                      leading: Icon(Icons.calculate),
                      title: Text('Use in calculator'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  if (onEdit != null)
                    const PopupMenuItem(
                      value: 'edit',
                      child: ListTile(
                        leading: Icon(Icons.edit),
                        title: Text('Edit'),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  if (onReset != null)
                    const PopupMenuItem(
                      value: 'reset',
                      child: ListTile(
                        leading: Icon(Icons.restore),
                        title: Text('Reset to Default'),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  const PopupMenuItem(
                    value: 'duplicate',
                    child: ListTile(
                      leading: Icon(Icons.copy),
                      title: Text('Duplicate'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  if (onDelete != null)
                    PopupMenuItem(
                      value: 'delete',
                      child: ListTile(
                        leading: Icon(
                          Icons.delete,
                          color: Theme.of(context).colorScheme.error,
                        ),
                        title: Text(
                          'Delete',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _getTypeColor(LoanProgramType type, BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    switch (type) {
      case LoanProgramType.conventional:
        return cs.primary;
      case LoanProgramType.fha:
        return cs.secondary;
      case LoanProgramType.va:
        return cs.tertiary;
      case LoanProgramType.usda:
        return cs.primaryContainer;
      case LoanProgramType.jumbo:
        return cs.tertiaryContainer;
      case LoanProgramType.nonQm:
        return cs.secondaryContainer;
      case LoanProgramType.custom:
        return cs.outline;
    }
  }

  String _getTypeAbbrev(LoanProgramType type) {
    switch (type) {
      case LoanProgramType.conventional:
        return 'CNV';
      case LoanProgramType.fha:
        return 'FHA';
      case LoanProgramType.va:
        return 'VA';
      case LoanProgramType.usda:
        return 'USD';
      case LoanProgramType.jumbo:
        return 'JMB';
      case LoanProgramType.nonQm:
        return 'NQM';
      case LoanProgramType.custom:
        return 'CUS';
    }
  }
}
