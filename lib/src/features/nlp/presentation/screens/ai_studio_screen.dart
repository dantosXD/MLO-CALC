import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/calculator_provider.dart';
import 'package:loan_ranger/src/features/loan_programs/application/providers/loan_programs_provider.dart';
import 'package:loan_ranger/src/features/nlp/application/providers/ai_skills_provider.dart';
import 'package:loan_ranger/src/features/nlp/application/providers/nlp_settings_provider.dart';
import 'package:loan_ranger/src/features/nlp/domain/models/ai_model_config.dart';
import 'package:loan_ranger/src/features/nlp/domain/models/ai_skill.dart';
import 'package:loan_ranger/src/features/nlp/presentation/screens/ai_agent_screen.dart';
import 'package:loan_ranger/src/features/settings/domain/providers/mlo_profile_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

/// Hub for running MLO Agent Skills, experimenting in Prompt Lab, and saving
/// working prompts as reusable skills.
class AiStudioScreen extends StatefulWidget {
  const AiStudioScreen({super.key, this.initialTabIndex = 0});

  final int initialTabIndex;

  @override
  State<AiStudioScreen> createState() => _AiStudioScreenState();
}

class _AiStudioScreenState extends State<AiStudioScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 4,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 3),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Provider.of<AiSkillsProvider?>(context, listen: false)?.load();
      Provider.of<NlpSettingsProvider?>(context, listen: false)?.load();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Map<String, String> _buildLiveContext(
    BuildContext context, [
    String userInput = '',
  ]) {
    final calculator = context.read<CalculatorProvider>();
    final programs = Provider.of<LoanProgramsProvider?>(context, listen: false);
    final mloProfile = Provider.of<MloProfileProvider?>(context, listen: false);
    return AiSkillContextBuilder.build(
      calculator: calculator,
      programs: programs,
      mloProfile: mloProfile,
      userInput: userInput,
    );
  }

  Future<void> _openEditor({
    AiSkill? existing,
    AiSkillRunRecord? fromRun,
    bool switchToSkillsOnSave = false,
  }) async {
    final saved = await Navigator.of(context).push<AiSkill>(
      MaterialPageRoute(
        builder: (_) =>
            _AiSkillEditorScreen(existingSkill: existing, fromRun: fromRun),
      ),
    );
    if (saved != null && mounted) {
      if (switchToSkillsOnSave) {
        _tabController.animateTo(0);
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Saved skill "${saved.name}"')));
    }
  }

  void _openSkillRunner(AiSkill skill, {String initialInput = ''}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _SkillRunnerSheet(
        skill: skill,
        initialInput: initialInput,
        buildContextMap: (input) => _buildLiveContext(context, input),
        onSaveVariation: (run) =>
            _openEditor(fromRun: run, switchToSkillsOnSave: true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<NlpSettingsProvider>();
    final modelOption = AiModelCatalog.describe(
      settings.modelConfig.modelId,
      settings.availableModels,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('AI Studio & Skills'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Chip(
              avatar: Icon(
                settings.hasKey ? Icons.auto_awesome : Icons.bolt,
                size: 16,
              ),
              label: Text(
                settings.hasKey ? modelOption.displayName : 'Offline Mode',
                style: const TextStyle(fontSize: 12),
              ),
              visualDensity: VisualDensity.compact,
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.psychology_outlined), text: 'Skills'),
            Tab(icon: Icon(Icons.science_outlined), text: 'Prompt Lab'),
            Tab(icon: Icon(Icons.history), text: 'History'),
            Tab(icon: Icon(Icons.smart_toy_outlined), text: 'Agent'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _SkillsTab(
            onRunSkill: (skill) => _openSkillRunner(skill),
            onEditSkill: (skill) => _openEditor(existing: skill),
            onNewSkill: () => _openEditor(),
          ),
          _PromptLabTab(
            buildContextMap: (input) => _buildLiveContext(context, input),
            onSaveAsSkill: (run) =>
                _openEditor(fromRun: run, switchToSkillsOnSave: true),
          ),
          _HistoryTab(
            onSaveAsSkill: (run) =>
                _openEditor(fromRun: run, switchToSkillsOnSave: true),
            onReRunSkill: (run) {
              final skills = context.read<AiSkillsProvider>();
              final existing = run.skillId != null
                  ? skills.getById(run.skillId!)
                  : null;
              if (existing != null) {
                _openSkillRunner(existing, initialInput: run.userInput);
              } else {
                final adHocSkill = AiSkill(
                  id: 'adhoc_rerun',
                  name: run.skillName,
                  description: 'Re-running saved prompt from history',
                  category: AiSkillCategory.custom,
                  systemPrompt: run.systemPromptUsed,
                  promptTemplate: run.promptUsed,
                  canApplyToCalculator: run.canApplyToCalculator,
                  modelIdOverride: run.modelId == 'offline-local'
                      ? null
                      : run.modelId,
                  temperatureOverride: run.temperatureUsed,
                  thinkingLevelOverride: run.thinkingLevelUsed,
                  enableGoogleSearchOverride: run.googleSearchUsed,
                  createdAt: run.timestamp,
                  updatedAt: run.timestamp,
                );
                _openSkillRunner(adHocSkill, initialInput: run.userInput);
              }
            },
          ),
          const AiAgentChatView(embedded: true),
        ],
      ),
    );
  }
}

class _SkillsTab extends StatefulWidget {
  const _SkillsTab({
    required this.onRunSkill,
    required this.onEditSkill,
    required this.onNewSkill,
  });

  final ValueChanged<AiSkill> onRunSkill;
  final ValueChanged<AiSkill> onEditSkill;
  final VoidCallback onNewSkill;

  @override
  State<_SkillsTab> createState() => _SkillsTabState();
}

class _SkillsTabState extends State<_SkillsTab> {
  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final skillsProvider = context.watch<AiSkillsProvider>();
    final settings = context.watch<NlpSettingsProvider>();
    final calculator = context.watch<CalculatorProvider>();
    final programs = Provider.of<LoanProgramsProvider?>(context, listen: true);
    final currency = NumberFormat.compactCurrency(symbol: r'$');

    final filtered = skillsProvider.allSkills.where((skill) {
      if (_filter == 'all') return true;
      if (_filter == 'pinned') return skill.isPinned;
      return skill.category.name == _filter;
    }).toList();

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: widget.onNewSkill,
        icon: const Icon(Icons.add),
        label: const Text('New Skill'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.link,
                        size: 16,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Live Calculator Context',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      _ContextPill(
                        'Loan',
                        calculator.loanAmount != null
                            ? currency.format(calculator.loanAmount)
                            : '--',
                      ),
                      _ContextPill(
                        'Price',
                        calculator.price != null
                            ? currency.format(calculator.price)
                            : '--',
                      ),
                      _ContextPill(
                        'Rate',
                        calculator.interestRate != null
                            ? '${calculator.interestRate!.toStringAsFixed(2)}%'
                            : '--',
                      ),
                      _ContextPill(
                        'P&I',
                        calculator.payment != null
                            ? currency.format(calculator.payment)
                            : '--',
                      ),
                      _ContextPill(
                        'Program',
                        programs?.selectedProgram?.name ?? 'Custom',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: const Text('All'),
                    selected: _filter == 'all',
                    onSelected: (_) => setState(() => _filter = 'all'),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: const Text('Pinned'),
                    selected: _filter == 'pinned',
                    onSelected: (_) => setState(() => _filter = 'pinned'),
                  ),
                ),
                for (final category in AiSkillCategory.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(category.displayName),
                      selected: _filter == category.name,
                      onSelected: (_) =>
                          setState(() => _filter = category.name),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (filtered.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: Text('No skills match this filter yet.')),
            )
          else
            for (final skill in filtered)
              _SkillCard(
                skill: skill,
                defaultModelId: settings.modelConfig.modelId,
                isModifiedBuiltIn: skillsProvider.isBuiltInModified(skill.id),
                onRun: () => widget.onRunSkill(skill),
                onTogglePin: () => skillsProvider.togglePin(skill.id),
                onEdit: () => widget.onEditSkill(skill),
                onDuplicate: () async {
                  final copy = await skillsProvider.duplicateSkill(skill);
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Duplicated "${copy.name}"')),
                  );
                },
                onReset: () async {
                  await skillsProvider.resetBuiltInSkill(skill.id);
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Reset "${skill.name}" to default')),
                  );
                },
                onDelete: () async {
                  await skillsProvider.deleteSkill(skill.id);
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Deleted "${skill.name}"')),
                  );
                },
              ),
        ],
      ),
    );
  }
}

class _ContextPill extends StatelessWidget {
  const _ContextPill(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return RichText(
      text: TextSpan(
        style: Theme.of(context).textTheme.bodySmall,
        children: [
          TextSpan(
            text: '$label: ',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          TextSpan(
            text: value,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: scheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _SkillCard extends StatelessWidget {
  const _SkillCard({
    required this.skill,
    required this.defaultModelId,
    required this.isModifiedBuiltIn,
    required this.onRun,
    required this.onTogglePin,
    required this.onEdit,
    required this.onDuplicate,
    required this.onReset,
    required this.onDelete,
  });

  final AiSkill skill;
  final String defaultModelId;
  final bool isModifiedBuiltIn;
  final VoidCallback onRun;
  final VoidCallback onTogglePin;
  final VoidCallback onEdit;
  final VoidCallback onDuplicate;
  final VoidCallback onReset;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final modelText = skill.modelIdOverride ?? defaultModelId;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        skill.name,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      if (skill.description.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          skill.description,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(
                    skill.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                    size: 20,
                    color: skill.isPinned ? scheme.primary : null,
                  ),
                  tooltip: skill.isPinned ? 'Unpin skill' : 'Pin skill',
                  onPressed: onTogglePin,
                ),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    switch (value) {
                      case 'edit':
                        onEdit();
                        break;
                      case 'duplicate':
                        onDuplicate();
                        break;
                      case 'reset':
                        onReset();
                        break;
                      case 'delete':
                        onDelete();
                        break;
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'edit', child: Text('Edit')),
                    const PopupMenuItem(
                      value: 'duplicate',
                      child: Text('Duplicate'),
                    ),
                    if (skill.isBuiltIn && isModifiedBuiltIn)
                      const PopupMenuItem(
                        value: 'reset',
                        child: Text('Reset to Default'),
                      ),
                    if (!skill.isBuiltIn)
                      const PopupMenuItem(
                        value: 'delete',
                        child: Text('Delete'),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _BadgeChip(
                  label: skill.category.displayName,
                  color: scheme.primaryContainer,
                  foreground: scheme.onPrimaryContainer,
                ),
                _BadgeChip(
                  label: skill.isBuiltIn
                      ? (isModifiedBuiltIn ? 'Built-in (Edited)' : 'Built-in')
                      : 'Custom',
                  color: scheme.surfaceContainerHighest,
                  foreground: scheme.onSurfaceVariant,
                ),
                _BadgeChip(
                  label: modelText,
                  color: scheme.secondaryContainer,
                  foreground: scheme.onSecondaryContainer,
                ),
                if (skill.canApplyToCalculator)
                  _BadgeChip(
                    label: 'Calc Agent',
                    color: scheme.tertiaryContainer,
                    foreground: scheme.onTertiaryContainer,
                  ),
                if (skill.successCount > 0)
                  _BadgeChip(
                    label: 'Worked x${skill.successCount}',
                    color: Colors.green.withValues(alpha: 0.16),
                    foreground: Colors.green.shade800,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: onRun,
                icon: const Icon(Icons.play_arrow, size: 18),
                label: const Text('Run Skill'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BadgeChip extends StatelessWidget {
  const _BadgeChip({
    required this.label,
    required this.color,
    required this.foreground,
  });

  final String label;
  final Color color;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: foreground,
        ),
      ),
    );
  }
}

class _SkillRunnerSheet extends StatefulWidget {
  const _SkillRunnerSheet({
    required this.skill,
    this.initialInput = '',
    required this.buildContextMap,
    required this.onSaveVariation,
  });

  final AiSkill skill;
  final String initialInput;
  final Map<String, String> Function(String userInput) buildContextMap;
  final ValueChanged<AiSkillRunRecord> onSaveVariation;

  @override
  State<_SkillRunnerSheet> createState() => _SkillRunnerSheetState();
}

class _SkillRunnerSheetState extends State<_SkillRunnerSheet> {
  late final TextEditingController _inputController;
  String? _modelOverride;
  AiThinkingLevel? _thinkingOverride;
  bool? _searchOverride;
  bool _running = false;
  AiSkillRunRecord? _lastRun;

  @override
  void initState() {
    super.initState();
    _inputController = TextEditingController(text: widget.initialInput);
    _modelOverride = widget.skill.modelIdOverride;
    _thinkingOverride = widget.skill.thinkingLevelOverride;
    _searchOverride = widget.skill.enableGoogleSearchOverride;
  }

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  Future<void> _execute() async {
    final settings = context.read<NlpSettingsProvider>();
    final skillsProvider = context.read<AiSkillsProvider>();
    setState(() => _running = true);

    try {
      final input = _inputController.text.trim();
      final contextMap = widget.buildContextMap(input);
      final record = await settings.calculatorService.runSkill(
        skill: widget.skill,
        contextVariables: contextMap,
        userInput: input,
        modelIdOverride: _modelOverride,
        thinkingLevelOverride: _thinkingOverride,
        enableGoogleSearchOverride: _searchOverride,
      );
      await skillsProvider.recordRun(record);
      if (!mounted) return;
      setState(() => _lastRun = record);
    } finally {
      if (mounted) {
        setState(() => _running = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<NlpSettingsProvider>();
    final skillsProvider = context.watch<AiSkillsProvider>();
    final activeRun = _lastRun == null
        ? null
        : skillsProvider.recentRuns.firstWhere(
            (r) => r.id == _lastRun!.id,
            orElse: () => _lastRun!,
          );
    final effectiveModel = _modelOverride ?? settings.modelConfig.modelId;
    final effectiveThinking =
        _thinkingOverride ?? settings.modelConfig.thinkingLevel;
    final effectiveSearch =
        _searchOverride ?? settings.modelConfig.enableGoogleSearch;

    return SafeArea(
      child: DraggableScrollableSheet(
        initialChildSize: 0.78,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (_, scrollController) {
          return ListView(
            controller: scrollController,
            padding: EdgeInsets.fromLTRB(
              20,
              4,
              20,
              MediaQuery.of(context).viewInsets.bottom + 24,
            ),
            children: [
              Text(
                widget.skill.name,
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              if (widget.skill.description.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  widget.skill.description,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              _QuickOverrideControls(
                availableModels: settings.availableModels,
                selectedModelId: effectiveModel,
                thinkingLevel: effectiveThinking,
                enableSearch: effectiveSearch,
                onModelChanged: (v) => setState(() => _modelOverride = v),
                onThinkingChanged: (v) => setState(() => _thinkingOverride = v),
                onSearchChanged: (v) => setState(() => _searchOverride = v),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _inputController,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: 'Borrower Notes / Scenario Input (optional)',
                  hintText: widget.skill.canApplyToCalculator
                      ? 'e.g. 525k purchase price, 10% down, 6.25% for 30 years'
                      : 'Add borrower context, objection, or scenario goals...',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _running ? null : _execute,
                icon: _running
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.auto_awesome),
                label: Text(_running ? 'Running Skill...' : 'Run Skill'),
              ),
              if (activeRun != null) ...[
                const SizedBox(height: 16),
                _RunResultCard(
                  record: activeRun,
                  onToggleWorked: () => skillsProvider.markRunWorked(
                    activeRun.id,
                    worked: !activeRun.worked,
                  ),
                  onSaveAsSkill: () {
                    Navigator.of(context).pop();
                    widget.onSaveVariation(activeRun);
                  },
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _PromptLabTab extends StatefulWidget {
  const _PromptLabTab({
    required this.buildContextMap,
    required this.onSaveAsSkill,
  });

  final Map<String, String> Function(String userInput) buildContextMap;
  final ValueChanged<AiSkillRunRecord> onSaveAsSkill;

  @override
  State<_PromptLabTab> createState() => _PromptLabTabState();
}

class _PromptLabTabState extends State<_PromptLabTab> {
  final TextEditingController _systemController = TextEditingController();
  final TextEditingController _promptController = TextEditingController(
    text:
        'Summarize our active {{programName}} quote ({{loanAmount}} at {{interestRate}} for {{termYears}}, P&I {{payment}}) for the borrower. Extra context: {{userInput}}',
  );
  final TextEditingController _inputController = TextEditingController();

  String? _modelOverride;
  AiThinkingLevel? _thinkingOverride;
  bool? _searchOverride;
  double? _temperatureOverride;
  bool _canApplyToCalc = false;
  bool _running = false;
  AiSkillRunRecord? _lastRun;

  @override
  void dispose() {
    _systemController.dispose();
    _promptController.dispose();
    _inputController.dispose();
    super.dispose();
  }

  void _insertPlaceholder(String tokenName) {
    final token = '{{$tokenName}}';
    final text = _promptController.text;
    final selection = _promptController.selection;
    final start = selection.isValid && selection.start >= 0
        ? selection.start
        : text.length;
    final end = selection.isValid && selection.end >= 0
        ? selection.end
        : text.length;
    final updated = text.replaceRange(start, end, token);
    _promptController.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: start + token.length),
    );
  }

  Future<void> _runPrompt() async {
    final prompt = _promptController.text.trim();
    if (prompt.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a prompt template first.')),
      );
      return;
    }

    final settings = context.read<NlpSettingsProvider>();
    final skillsProvider = context.read<AiSkillsProvider>();

    setState(() => _running = true);
    try {
      final input = _inputController.text.trim();
      final contextMap = widget.buildContextMap(input);
      final record = await settings.calculatorService.runAdHocPrompt(
        prompt: prompt,
        systemPrompt: _systemController.text.trim(),
        skillName: 'Prompt Lab',
        contextVariables: contextMap,
        userInput: input,
        modelIdOverride: _modelOverride,
        temperatureOverride: _temperatureOverride,
        thinkingLevelOverride: _thinkingOverride,
        enableGoogleSearchOverride: _searchOverride,
        canApplyToCalculator: _canApplyToCalc,
      );
      await skillsProvider.recordRun(record);
      if (!mounted) return;
      setState(() => _lastRun = record);
    } finally {
      if (mounted) {
        setState(() => _running = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<NlpSettingsProvider>();
    final skillsProvider = context.watch<AiSkillsProvider>();
    final activeRun = _lastRun == null
        ? null
        : skillsProvider.recentRuns.firstWhere(
            (r) => r.id == _lastRun!.id,
            orElse: () => _lastRun!,
          );

    final effectiveModel = _modelOverride ?? settings.modelConfig.modelId;
    final effectiveThinking =
        _thinkingOverride ?? settings.modelConfig.thinkingLevel;
    final effectiveSearch =
        _searchOverride ?? settings.modelConfig.enableGoogleSearch;
    final effectiveTemp =
        _temperatureOverride ?? settings.modelConfig.temperature;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        _QuickOverrideControls(
          availableModels: settings.availableModels,
          selectedModelId: effectiveModel,
          thinkingLevel: effectiveThinking,
          enableSearch: effectiveSearch,
          temperature: effectiveTemp,
          onModelChanged: (v) => setState(() => _modelOverride = v),
          onThinkingChanged: (v) => setState(() => _thinkingOverride = v),
          onSearchChanged: (v) => setState(() => _searchOverride = v),
          onTemperatureChanged: (v) => setState(() => _temperatureOverride = v),
        ),
        const SizedBox(height: 10),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Extract Calculator Scenario'),
          subtitle: const Text(
            'Detect loan numbers in output/input so you can Apply to Calculator in 1 tap',
          ),
          value: _canApplyToCalc,
          onChanged: (v) => setState(() => _canApplyToCalc = v),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _systemController,
          minLines: 1,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'System Role / Instructions (optional)',
            hintText: 'e.g. Senior FHA underwriter advising on DTI...',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _promptController,
          minLines: 3,
          maxLines: 6,
          decoration: const InputDecoration(
            labelText: 'Prompt Template',
            hintText:
                'Write a prompt using {{loanAmount}}, {{interestRate}}...',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Insert live placeholder:',
          style: Theme.of(context).textTheme.labelMedium,
        ),
        const SizedBox(height: 4),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: AiSkillContextBuilder.supportedPlaceholders.map((token) {
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ActionChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    '{{$token}}',
                    style: const TextStyle(fontSize: 11),
                  ),
                  onPressed: () => _insertPlaceholder(token),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _inputController,
          decoration: const InputDecoration(
            labelText: 'Test Borrower Note / {{userInput}} (optional)',
            hintText: 'e.g. Borrower asked if they should wait for lower rates',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _running ? null : _runPrompt,
          icon: _running
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.play_arrow),
          label: Text(_running ? 'Running Prompt...' : 'Run Prompt'),
        ),
        if (activeRun != null) ...[
          const SizedBox(height: 16),
          _RunResultCard(
            record: activeRun,
            onToggleWorked: () => skillsProvider.markRunWorked(
              activeRun.id,
              worked: !activeRun.worked,
            ),
            onSaveAsSkill: () => widget.onSaveAsSkill(activeRun),
          ),
        ],
      ],
    );
  }
}

class _HistoryTab extends StatefulWidget {
  const _HistoryTab({required this.onSaveAsSkill, required this.onReRunSkill});

  final ValueChanged<AiSkillRunRecord> onSaveAsSkill;
  final ValueChanged<AiSkillRunRecord> onReRunSkill;

  @override
  State<_HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<_HistoryTab> {
  bool _workedOnly = false;

  @override
  Widget build(BuildContext context) {
    final skillsProvider = context.watch<AiSkillsProvider>();
    final runs = _workedOnly
        ? skillsProvider.workedRuns
        : skillsProvider.recentRuns;
    final dateFmt = DateFormat('MMM d, h:mm a');

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        Row(
          children: [
            ChoiceChip(
              label: const Text('All'),
              selected: !_workedOnly,
              onSelected: (_) => setState(() => _workedOnly = false),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: const Text('Worked Only'),
              selected: _workedOnly,
              onSelected: (_) => setState(() => _workedOnly = true),
            ),
            const Spacer(),
            if (skillsProvider.recentRuns.isNotEmpty)
              TextButton.icon(
                onPressed: skillsProvider.clearRunHistory,
                icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                label: const Text('Clear'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (runs.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Text(
                _workedOnly
                    ? 'No runs marked as Worked yet.'
                    : 'Run a skill or Prompt Lab test to see history here.',
              ),
            ),
          )
        else
          for (final run in runs)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            run.skillName,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(
                          dateFmt.format(run.timestamp.toLocal()),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _BadgeChip(
                          label: run.usedOnlineAi ? run.modelId : 'Offline',
                          color: Theme.of(
                            context,
                          ).colorScheme.secondaryContainer,
                          foreground: Theme.of(
                            context,
                          ).colorScheme.onSecondaryContainer,
                        ),
                        if (run.worked)
                          _BadgeChip(
                            label: 'Worked',
                            color: Colors.green.withValues(alpha: 0.16),
                            foreground: Colors.green.shade800,
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      run.output,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        FilterChip(
                          label: const Text('Worked!'),
                          selected: run.worked,
                          onSelected: (v) =>
                              skillsProvider.markRunWorked(run.id, worked: v),
                        ),
                        ActionChip(
                          avatar: const Icon(
                            Icons.bookmark_add_outlined,
                            size: 16,
                          ),
                          label: const Text('Save as Skill'),
                          onPressed: () => widget.onSaveAsSkill(run),
                        ),
                        ActionChip(
                          avatar: const Icon(Icons.replay, size: 16),
                          label: const Text('Re-run'),
                          onPressed: () => widget.onReRunSkill(run),
                        ),
                        ActionChip(
                          avatar: const Icon(Icons.copy, size: 16),
                          label: const Text('Copy'),
                          onPressed: () async {
                            await Clipboard.setData(
                              ClipboardData(text: run.output),
                            );
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Copied response to clipboard'),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

class _QuickOverrideControls extends StatelessWidget {
  const _QuickOverrideControls({
    required this.availableModels,
    required this.selectedModelId,
    required this.thinkingLevel,
    required this.enableSearch,
    this.temperature,
    required this.onModelChanged,
    required this.onThinkingChanged,
    required this.onSearchChanged,
    this.onTemperatureChanged,
  });

  final List<AiModelOption> availableModels;
  final String selectedModelId;
  final AiThinkingLevel thinkingLevel;
  final bool enableSearch;
  final double? temperature;
  final ValueChanged<String> onModelChanged;
  final ValueChanged<AiThinkingLevel> onThinkingChanged;
  final ValueChanged<bool> onSearchChanged;
  final ValueChanged<double>? onTemperatureChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: availableModels.any((m) => m.id == selectedModelId)
              ? selectedModelId
              : availableModels.first.id,
          decoration: const InputDecoration(
            labelText: 'Model',
            border: OutlineInputBorder(),
            isDense: true,
          ),
          items: availableModels
              .map(
                (model) => DropdownMenuItem<String>(
                  value: model.id,
                  child: Text(
                    '${model.displayName} (${model.id})',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )
              .toList(),
          onChanged: (value) {
            if (value != null) onModelChanged(value);
          },
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            PopupMenuButton<AiThinkingLevel>(
              onSelected: onThinkingChanged,
              itemBuilder: (_) => AiThinkingLevel.values
                  .map(
                    (level) => PopupMenuItem<AiThinkingLevel>(
                      value: level,
                      child: Text('Thinking: ${level.label}'),
                    ),
                  )
                  .toList(),
              child: Chip(
                avatar: const Icon(Icons.psychology, size: 16),
                label: Text('Thinking: ${thinkingLevel.label}'),
                visualDensity: VisualDensity.compact,
              ),
            ),
            FilterChip(
              avatar: const Icon(Icons.travel_explore, size: 16),
              label: const Text('Google Search'),
              selected: enableSearch,
              onSelected: onSearchChanged,
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
        if (temperature != null && onTemperatureChanged != null) ...[
          const SizedBox(height: 4),
          Row(
            children: [
              Text(
                'Temp: ${temperature!.toStringAsFixed(1)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              Expanded(
                child: Slider(
                  min: 0.0,
                  max: 1.5,
                  divisions: 15,
                  value: temperature!.clamp(0.0, 1.5),
                  onChanged: onTemperatureChanged,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _RunResultCard extends StatelessWidget {
  const _RunResultCard({
    required this.record,
    required this.onToggleWorked,
    required this.onSaveAsSkill,
  });

  final AiSkillRunRecord record;
  final VoidCallback onToggleWorked;
  final VoidCallback onSaveAsSkill;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final calculator = context.read<CalculatorProvider>();

    return Card(
      color: scheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  record.usedOnlineAi ? Icons.auto_awesome : Icons.bolt,
                  size: 16,
                  color: scheme.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    record.usedOnlineAi
                        ? 'Response (${record.modelId})'
                        : 'Offline Preview',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 16),
            SelectableText(
              record.output,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            if (record.sources.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Grounding Sources:',
                style: Theme.of(
                  context,
                ).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              for (final src in record.sources)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '• ${src.title}: ${src.uri}',
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: scheme.primary),
                  ),
                ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilterChip(
                  avatar: Icon(
                    record.worked
                        ? Icons.check_circle
                        : Icons.thumb_up_outlined,
                    size: 16,
                  ),
                  label: const Text('Worked!'),
                  selected: record.worked,
                  onSelected: (_) => onToggleWorked(),
                ),
                FilledButton.icon(
                  onPressed: onSaveAsSkill,
                  icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                  label: const Text('Save as Skill'),
                ),
                if (record.extractedCalculation != null)
                  OutlinedButton.icon(
                    onPressed: () async {
                      final message = await calculator.applyNlpRequest(
                        record.extractedCalculation!,
                      );
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text(message)));
                    },
                    icon: const Icon(Icons.calculate_outlined, size: 18),
                    label: const Text('Apply to Calc'),
                  ),
                OutlinedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: record.output));
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Copied to clipboard')),
                    );
                  },
                  icon: const Icon(Icons.copy, size: 16),
                  label: const Text('Copy'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    await SharePlus.instance.share(
                      ShareParams(
                        text: record.output,
                        subject: record.skillName,
                      ),
                    );
                  },
                  icon: const Icon(Icons.ios_share, size: 16),
                  label: const Text('Share'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AiSkillEditorScreen extends StatefulWidget {
  const _AiSkillEditorScreen({this.existingSkill, this.fromRun});

  final AiSkill? existingSkill;
  final AiSkillRunRecord? fromRun;

  @override
  State<_AiSkillEditorScreen> createState() => _AiSkillEditorScreenState();
}

class _AiSkillEditorScreenState extends State<_AiSkillEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _systemController;
  late final TextEditingController _promptController;

  late AiSkillCategory _category;
  late bool _isPinned;
  late bool _canApplyToCalculator;
  String? _modelOverride;
  AiThinkingLevel? _thinkingOverride;
  bool? _searchOverride;
  double? _temperatureOverride;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingSkill;
    final run = widget.fromRun;
    _nameController = TextEditingController(
      text:
          existing?.name ??
          (run != null && run.skillName != 'Prompt Lab'
              ? '${run.skillName} Custom'
              : ''),
    );
    _descriptionController = TextEditingController(
      text:
          existing?.description ??
          (run != null ? 'Saved from working ${run.skillName} prompt' : ''),
    );
    _systemController = TextEditingController(
      text: existing?.systemPrompt ?? run?.systemPromptUsed ?? '',
    );
    _promptController = TextEditingController(
      text: existing?.promptTemplate ?? run?.promptUsed ?? '',
    );
    _category = existing?.category ?? AiSkillCategory.custom;
    _isPinned = existing?.isPinned ?? (run != null);
    _canApplyToCalculator =
        existing?.canApplyToCalculator ??
        (run != null &&
            (run.canApplyToCalculator || run.extractedCalculation != null));
    _modelOverride =
        existing?.modelIdOverride ??
        (run != null && run.modelId != 'offline-local' ? run.modelId : null);
    _thinkingOverride =
        existing?.thinkingLevelOverride ?? run?.thinkingLevelUsed;
    _searchOverride =
        existing?.enableGoogleSearchOverride ?? run?.googleSearchUsed;
    _temperatureOverride =
        existing?.temperatureOverride ?? run?.temperatureUsed;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _systemController.dispose();
    _promptController.dispose();
    super.dispose();
  }

  void _insertPlaceholder(String tokenName) {
    final token = '{{$tokenName}}';
    final text = _promptController.text;
    final selection = _promptController.selection;
    final start = selection.isValid && selection.start >= 0
        ? selection.start
        : text.length;
    final end = selection.isValid && selection.end >= 0
        ? selection.end
        : text.length;
    _promptController.value = TextEditingValue(
      text: text.replaceRange(start, end, token),
      selection: TextSelection.collapsed(offset: start + token.length),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final skillsProvider = context.read<AiSkillsProvider>();
    final navigator = Navigator.of(context);

    final existing = widget.existingSkill;
    AiSkill saved;
    if (existing != null) {
      saved = existing.copyWith(
        name: _nameController.text.trim(),
        description: _descriptionController.text.trim(),
        category: _category,
        systemPrompt: _systemController.text.trim(),
        promptTemplate: _promptController.text.trim(),
        canApplyToCalculator: _canApplyToCalculator,
        isPinned: _isPinned,
        modelIdOverride: _modelOverride,
        clearModelIdOverride: _modelOverride == null,
        temperatureOverride: _temperatureOverride,
        clearTemperatureOverride: _temperatureOverride == null,
        thinkingLevelOverride: _thinkingOverride,
        clearThinkingLevelOverride: _thinkingOverride == null,
        enableGoogleSearchOverride: _searchOverride,
        clearSearchOverride: _searchOverride == null,
      );
      await skillsProvider.updateSkill(saved);
    } else if (widget.fromRun != null) {
      final base = await skillsProvider.promoteRunToSkill(
        widget.fromRun!,
        name: _nameController.text.trim(),
        description: _descriptionController.text.trim(),
        category: _category,
        pin: _isPinned,
      );
      saved = base.copyWith(
        systemPrompt: _systemController.text.trim(),
        promptTemplate: _promptController.text.trim(),
        canApplyToCalculator: _canApplyToCalculator,
        modelIdOverride: _modelOverride,
        clearModelIdOverride: _modelOverride == null,
        temperatureOverride: _temperatureOverride,
        clearTemperatureOverride: _temperatureOverride == null,
        thinkingLevelOverride: _thinkingOverride,
        clearThinkingLevelOverride: _thinkingOverride == null,
        enableGoogleSearchOverride: _searchOverride,
        clearSearchOverride: _searchOverride == null,
      );
      await skillsProvider.updateSkill(saved);
    } else {
      saved = await skillsProvider.addSkill(
        name: _nameController.text.trim(),
        description: _descriptionController.text.trim(),
        category: _category,
        systemPrompt: _systemController.text.trim(),
        promptTemplate: _promptController.text.trim(),
        canApplyToCalculator: _canApplyToCalculator,
        modelIdOverride: _modelOverride,
        temperatureOverride: _temperatureOverride,
        thinkingLevelOverride: _thinkingOverride,
        enableGoogleSearchOverride: _searchOverride,
        isPinned: _isPinned,
      );
    }

    if (!mounted) return;
    navigator.pop(saved);
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<NlpSettingsProvider>();
    final skillsProvider = context.watch<AiSkillsProvider>();
    final existing = widget.existingSkill;
    final showReset =
        existing != null &&
        existing.isBuiltIn &&
        skillsProvider.isBuiltInModified(existing.id);

    return Scaffold(
      appBar: AppBar(
        title: Text(existing != null ? 'Edit Agent Skill' : 'Save Agent Skill'),
        actions: [
          if (showReset)
            TextButton(
              onPressed: () async {
                final navigator = Navigator.of(context);
                await skillsProvider.resetBuiltInSkill(existing.id);
                if (!mounted) return;
                navigator.pop();
              },
              child: const Text('Reset Default'),
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Skill Name',
                hintText: 'e.g. FHA Cash-to-Close Breakdown',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter a skill name' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descriptionController,
              decoration: const InputDecoration(
                labelText: 'Description',
                hintText: 'What does this skill do?',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<AiSkillCategory>(
              isExpanded: true,
              initialValue: _category,
              decoration: const InputDecoration(
                labelText: 'Category',
                border: OutlineInputBorder(),
              ),
              items: AiSkillCategory.values
                  .map(
                    (c) => DropdownMenuItem<AiSkillCategory>(
                      value: c,
                      child: Text(c.displayName),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _category = v);
              },
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Pin to Top'),
              value: _isPinned,
              onChanged: (v) => setState(() => _isPinned = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Can Apply to Calculator'),
              subtitle: const Text(
                'Extracts loan figures so results can update calculator inputs',
              ),
              value: _canApplyToCalculator,
              onChanged: (v) => setState(() => _canApplyToCalculator = v),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _systemController,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'System Role / Instructions (optional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _promptController,
              minLines: 4,
              maxLines: 8,
              decoration: const InputDecoration(
                labelText: 'Prompt Template',
                border: OutlineInputBorder(),
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Enter a prompt template'
                  : null,
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: AiSkillContextBuilder.supportedPlaceholders.map((t) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ActionChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        '{{$t}}',
                        style: const TextStyle(fontSize: 11),
                      ),
                      onPressed: () => _insertPlaceholder(t),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Model & Feature Overrides',
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String?>(
              isExpanded: true,
              initialValue:
                  _modelOverride != null &&
                      settings.availableModels.any(
                        (m) => m.id == _modelOverride,
                      )
                  ? _modelOverride
                  : null,
              decoration: const InputDecoration(
                labelText: 'Preferred Model',
                border: OutlineInputBorder(),
              ),
              items: [
                DropdownMenuItem<String?>(
                  value: null,
                  child: Text(
                    'Use Global Model (${settings.modelConfig.modelId})',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                ...settings.availableModels.map(
                  (m) => DropdownMenuItem<String?>(
                    value: m.id,
                    child: Text(
                      '${m.displayName} (${m.id})',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
              onChanged: (v) => setState(() => _modelOverride = v),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<AiThinkingLevel?>(
              isExpanded: true,
              initialValue: _thinkingOverride,
              decoration: const InputDecoration(
                labelText: 'Reasoning / Thinking Override',
                border: OutlineInputBorder(),
              ),
              items: [
                DropdownMenuItem<AiThinkingLevel?>(
                  value: null,
                  child: Text(
                    'Use Global Default (${settings.modelConfig.thinkingLevel.label})',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                ...AiThinkingLevel.values.map(
                  (lvl) => DropdownMenuItem<AiThinkingLevel?>(
                    value: lvl,
                    child: Text(lvl.label),
                  ),
                ),
              ],
              onChanged: (v) => setState(() => _thinkingOverride = v),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<bool?>(
              isExpanded: true,
              initialValue: _searchOverride,
              decoration: const InputDecoration(
                labelText: 'Google Search Grounding Override',
                border: OutlineInputBorder(),
              ),
              items: [
                DropdownMenuItem<bool?>(
                  value: null,
                  child: Text(
                    'Use Global Default (${settings.modelConfig.enableGoogleSearch ? "On" : "Off"})',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const DropdownMenuItem<bool?>(
                  value: true,
                  child: Text('Force On'),
                ),
                const DropdownMenuItem<bool?>(
                  value: false,
                  child: Text('Force Off'),
                ),
              ],
              onChanged: (v) => setState(() => _searchOverride = v),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Custom Temperature'),
              value: _temperatureOverride != null,
              onChanged: (v) => setState(
                () => _temperatureOverride = v
                    ? settings.modelConfig.temperature
                    : null,
              ),
            ),
            if (_temperatureOverride != null)
              Row(
                children: [
                  Text('Temp: ${_temperatureOverride!.toStringAsFixed(1)}'),
                  Expanded(
                    child: Slider(
                      min: 0.0,
                      max: 1.5,
                      divisions: 15,
                      value: _temperatureOverride!.clamp(0.0, 1.5),
                      onChanged: (v) =>
                          setState(() => _temperatureOverride = v),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.save),
              label: const Text('Save Skill'),
            ),
          ],
        ),
      ),
    );
  }
}
