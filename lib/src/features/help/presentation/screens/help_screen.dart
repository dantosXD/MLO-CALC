import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:loan_ranger/src/core/navigation/app_router.dart';
import 'package:loan_ranger/src/core/navigation/feature_catalog.dart';
import 'package:loan_ranger/src/features/help/data/help_catalog.dart';
import 'package:loan_ranger/src/features/help/domain/models/help_content.dart';
import 'package:loan_ranger/src/features/settings/presentation/screens/settings_screen.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

/// Comprehensive, searchable Help Center containing feature How-To guides,
/// FAQs, and quick keyboard/voice shortcuts.
class HelpScreen extends StatefulWidget {
  const HelpScreen({super.key, this.initialTabIndex = 0});

  final int initialTabIndex;

  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  HelpCategory? _guideCategory;
  HelpCategory? _faqCategory;
  bool _expandAllFaqs = false;
  int _faqExpandEpoch = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 2),
    );
    _searchController.addListener(() {
      final next = _searchController.text.trim().toLowerCase();
      if (next != _query) {
        setState(() => _query = next);
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _clearSearchAndCategories() {
    _searchController.clear();
    setState(() {
      _query = '';
      _guideCategory = null;
      _faqCategory = null;
    });
  }

  Future<void> _openGuideDestination(HowToGuide guide) async {
    final router = Provider.of<AppRouter?>(context, listen: false);

    if (guide.opensSettings) {
      if (router != null && router.navigatorKey.currentState != null) {
        Navigator.of(context).pop();
        await router.openSettings();
        return;
      }
      await Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen()));
      return;
    }

    final featureId = guide.featureId;
    if (featureId == null) return;

    final feature = const FeatureCatalog().byId(featureId);
    if (feature == null) return;

    if (router != null && router.navigatorKey.currentState != null) {
      final isPrimary = FeatureCatalog.primaryFeatures.any(
        (entry) => entry.id == featureId,
      );
      Navigator.of(context).pop();
      if (isPrimary) {
        router.selectPrimaryFeature(featureId);
      } else {
        await router.openFeatureById(featureId);
      }
      return;
    }

    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: feature.builder));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filteredGuides = HelpCatalog.guides.where((guide) {
      if (_guideCategory != null && guide.category != _guideCategory) {
        return false;
      }
      return guide.matchesQuery(_query);
    }).toList();

    final filteredFaqs = HelpCatalog.faqs.where((faq) {
      if (_faqCategory != null && faq.category != _faqCategory) {
        return false;
      }
      return faq.matchesQuery(_query);
    }).toList();

    final filteredShortcuts = HelpCatalog.shortcuts
        .where((shortcut) => shortcut.matchesQuery(_query))
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('How-To & FAQs'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: theme.appBarTheme.foregroundColor ?? Colors.white,
          unselectedLabelColor:
              (theme.appBarTheme.foregroundColor ?? Colors.white).withValues(
                alpha: 0.72,
              ),
          indicatorColor: theme.colorScheme.secondary,
          tabs: const <Tab>[
            Tab(icon: Icon(Icons.menu_book_outlined), text: 'How-To'),
            Tab(icon: Icon(Icons.quiz_outlined), text: 'FAQs'),
            Tab(icon: Icon(Icons.keyboard_outlined), text: 'Shortcuts'),
          ],
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: TextField(
                  key: const Key('help_search_field'),
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText:
                        'Search guides, FAQs, PMI, buydown, AI skills, privacy...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            key: const Key('help_search_clear'),
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.close),
                            onPressed: () => _searchController.clear(),
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    filled: true,
                    isDense: true,
                  ),
                ),
              ),
              if (_query.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                  child: Row(
                    children: <Widget>[
                      Text(
                        '${filteredGuides.length} guides · '
                        '${filteredFaqs.length} FAQs · '
                        '${filteredShortcuts.length} shortcuts',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: <Widget>[
                    _HowToTab(
                      guides: filteredGuides,
                      selectedCategory: _guideCategory,
                      hasFilters: _query.isNotEmpty || _guideCategory != null,
                      onCategoryChanged: (category) =>
                          setState(() => _guideCategory = category),
                      onClearFilters: _clearSearchAndCategories,
                      onOpenTool: _openGuideDestination,
                    ),
                    _FaqsTab(
                      faqs: filteredFaqs,
                      selectedCategory: _faqCategory,
                      expandAll: _expandAllFaqs,
                      expandEpoch: _faqExpandEpoch,
                      hasFilters: _query.isNotEmpty || _faqCategory != null,
                      onCategoryChanged: (category) =>
                          setState(() => _faqCategory = category),
                      onToggleExpandAll: () => setState(() {
                        _expandAllFaqs = !_expandAllFaqs;
                        _faqExpandEpoch++;
                      }),
                      onClearFilters: _clearSearchAndCategories,
                    ),
                    _ShortcutsTab(
                      shortcuts: filteredShortcuts,
                      hasFilters: _query.isNotEmpty,
                      onClearFilters: _clearSearchAndCategories,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryFilterStrip extends StatelessWidget {
  const _CategoryFilterStrip({
    required this.selected,
    required this.onSelected,
    this.trailing,
  });

  final HelpCategory? selected;
  final ValueChanged<HelpCategory?> onSelected;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: const Text('All'),
                      selected: selected == null,
                      onSelected: (_) => onSelected(null),
                    ),
                  ),
                  ...HelpCategory.values.map((category) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        avatar: Icon(category.icon, size: 16),
                        label: Text(category.label),
                        selected: selected == category,
                        onSelected: (isSelected) =>
                            onSelected(isSelected ? category : null),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
          if (trailing != null) ...<Widget>[
            const SizedBox(width: 8),
            trailing!,
          ],
        ],
      ),
    );
  }
}

class _HowToTab extends StatelessWidget {
  const _HowToTab({
    required this.guides,
    required this.selectedCategory,
    required this.hasFilters,
    required this.onCategoryChanged,
    required this.onClearFilters,
    required this.onOpenTool,
  });

  final List<HowToGuide> guides;
  final HelpCategory? selectedCategory;
  final bool hasFilters;
  final ValueChanged<HelpCategory?> onCategoryChanged;
  final VoidCallback onClearFilters;
  final Future<void> Function(HowToGuide guide) onOpenTool;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        _CategoryFilterStrip(
          selected: selectedCategory,
          onSelected: onCategoryChanged,
        ),
        Expanded(
          child: guides.isEmpty
              ? _EmptyFilterState(
                  icon: Icons.menu_book_outlined,
                  title: 'No How-To guides match your filter',
                  hasFilters: hasFilters,
                  onClearFilters: onClearFilters,
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: guides.length,
                  itemBuilder: (context, index) => _GuideCard(
                    guide: guides[index],
                    onOpenTool: () => onOpenTool(guides[index]),
                  ),
                ),
        ),
      ],
    );
  }
}

class _GuideCard extends StatelessWidget {
  const _GuideCard({required this.guide, required this.onOpenTool});

  final HowToGuide guide;
  final VoidCallback onOpenTool;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final featureTitle = guide.opensSettings
        ? 'Settings'
        : guide.featureId != null
        ? const FeatureCatalog().byId(guide.featureId!)?.title
        : null;

    return Card(
      key: Key('guide_card_${guide.id}'),
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        leading: CircleAvatar(
          backgroundColor: colors.primaryContainer,
          foregroundColor: colors.onPrimaryContainer,
          child: Icon(guide.icon, size: 20),
        ),
        title: Text(
          guide.title,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(guide.summary, style: theme.textTheme.bodySmall),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  guide.category.label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        children: <Widget>[
          const Divider(height: 1),
          const SizedBox(height: 12),
          ...List<Widget>.generate(guide.steps.length, (i) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${i + 1}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      guide.steps[i],
                      style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
                    ),
                  ),
                ],
              ),
            );
          }),
          if (guide.proTips.isNotEmpty) ...<Widget>[
            const SizedBox(height: 4),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.secondaryContainer.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    Icons.lightbulb_outline,
                    size: 18,
                    color: colors.onSecondaryContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Pro Tip',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colors.onSecondaryContainer,
                          ),
                        ),
                        const SizedBox(height: 2),
                        ...guide.proTips.map(
                          (tip) => Text(
                            tip,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSecondaryContainer,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (featureTitle != null) ...<Widget>[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonalIcon(
                onPressed: onOpenTool,
                icon: const Icon(Icons.open_in_new, size: 18),
                label: Text('Open $featureTitle'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FaqsTab extends StatelessWidget {
  const _FaqsTab({
    required this.faqs,
    required this.selectedCategory,
    required this.expandAll,
    required this.expandEpoch,
    required this.hasFilters,
    required this.onCategoryChanged,
    required this.onToggleExpandAll,
    required this.onClearFilters,
  });

  final List<FaqItem> faqs;
  final HelpCategory? selectedCategory;
  final bool expandAll;
  final int expandEpoch;
  final bool hasFilters;
  final ValueChanged<HelpCategory?> onCategoryChanged;
  final VoidCallback onToggleExpandAll;
  final VoidCallback onClearFilters;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Column(
      children: <Widget>[
        _CategoryFilterStrip(
          selected: selectedCategory,
          onSelected: onCategoryChanged,
          trailing: TextButton.icon(
            onPressed: onToggleExpandAll,
            icon: Icon(
              expandAll ? Icons.unfold_less : Icons.unfold_more,
              size: 18,
            ),
            label: Text(expandAll ? 'Collapse' : 'Expand all'),
          ),
        ),
        Expanded(
          child: faqs.isEmpty
              ? _EmptyFilterState(
                  icon: Icons.quiz_outlined,
                  title: 'No FAQs match your filter',
                  hasFilters: hasFilters,
                  onClearFilters: onClearFilters,
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: faqs.length,
                  itemBuilder: (context, index) {
                    final faq = faqs[index];
                    return Card(
                      key: ValueKey('faq_${faq.id}_$expandEpoch'),
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ExpansionTile(
                        initiallyExpanded: expandAll,
                        shape: const Border(),
                        collapsedShape: const Border(),
                        tilePadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        childrenPadding: const EdgeInsets.fromLTRB(
                          16,
                          0,
                          16,
                          16,
                        ),
                        leading: Icon(
                          faq.category.icon,
                          color: colors.primary,
                          size: 20,
                        ),
                        title: Text(
                          faq.question,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            faq.category.label,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        children: <Widget>[
                          const Divider(height: 1),
                          const SizedBox(height: 10),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              faq.answer,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                height: 1.45,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _ShortcutsTab extends StatelessWidget {
  const _ShortcutsTab({
    required this.shortcuts,
    required this.hasFilters,
    required this.onClearFilters,
  });

  final List<QuickShortcutItem> shortcuts;
  final bool hasFilters;
  final VoidCallback onClearFilters;

  Future<String> _resolveVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (info.version.isNotEmpty) {
        return info.buildNumber.isNotEmpty
            ? 'Version ${info.version} (${info.buildNumber})'
            : 'Version ${info.version}';
      }
    } catch (_) {}
    return 'MLO-Calc';
  }

  @override
  Widget build(BuildContext context) {
    if (shortcuts.isEmpty) {
      return _EmptyFilterState(
        icon: Icons.keyboard_outlined,
        title: 'No shortcuts or voice examples match your search',
        hasFilters: hasFilters,
        onClearFilters: onClearFilters,
      );
    }

    final grouped = <String, List<QuickShortcutItem>>{};
    for (final item in shortcuts) {
      grouped.putIfAbsent(item.group, () => <QuickShortcutItem>[]).add(item);
    }

    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: <Widget>[
        ...grouped.entries.map((entry) {
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    entry.key,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.primary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...entry.value.asMap().entries.map((pair) {
                    final item = pair.value;
                    final isLast = pair.key == entry.value.length - 1;
                    return Column(
                      children: <Widget>[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: <Widget>[
                            Expanded(
                              flex: 5,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  item.trigger,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    fontFamily: 'monospace',
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 6,
                              child: Text(
                                item.description,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  height: 1.35,
                                ),
                              ),
                            ),
                            if (item.copyable)
                              IconButton(
                                tooltip: 'Copy sample query',
                                icon: const Icon(Icons.copy, size: 18),
                                onPressed: () async {
                                  await Clipboard.setData(
                                    ClipboardData(text: item.trigger),
                                  );
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Copied "${item.trigger}"'),
                                    ),
                                  );
                                },
                              ),
                          ],
                        ),
                        if (!isLast) const Divider(height: 16),
                      ],
                    );
                  }),
                ],
              ),
            ),
          );
        }),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset(
                    'assets/images/app_logo.png',
                    width: 44,
                    height: 44,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        Icon(Icons.calculate, size: 36, color: colors.primary),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'MLO-Calc Privacy & Storage',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        kIsWeb
                            ? 'Web Edition stores your profile, calculator state, AI keys, skills, and exported files strictly on your device in your browser — never on the server.'
                            : 'Your settings, calculator state, AI keys, skills, and exported reports are stored locally on your device.',
                        style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
                      ),
                      const SizedBox(height: 6),
                      FutureBuilder<String>(
                        future: _resolveVersion(),
                        builder: (context, snapshot) {
                          return Text(
                            snapshot.data ?? 'MLO-Calc',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptyFilterState extends StatelessWidget {
  const _EmptyFilterState({
    required this.icon,
    required this.title,
    required this.hasFilters,
    required this.onClearFilters,
  });

  final IconData icon;
  final String title;
  final bool hasFilters;
  final VoidCallback onClearFilters;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 48, color: colors.onSurfaceVariant),
            const SizedBox(height: 12),
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            if (hasFilters) ...<Widget>[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: onClearFilters,
                icon: const Icon(Icons.clear_all),
                label: const Text('Clear filters'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
