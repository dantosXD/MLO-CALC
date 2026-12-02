import 'package:flutter/material.dart';

/// Topical grouping for MLO-Calc How-To guides and FAQs.
enum HelpCategory {
  gettingStarted(
    'Quick Start',
    Icons.rocket_launch_outlined,
    'App layout, navigation, and core workflows',
  ),
  calculator(
    'Calculator',
    Icons.calculate_outlined,
    'Modern & Classic keypads, purchase triangle, and PITI units',
  ),
  qualification(
    'Qualify & Income',
    Icons.person_outline,
    'Max affordability, DTI ratios, and income calculations',
  ),
  analysis(
    'Analysis',
    Icons.analytics_outlined,
    'Amortization, bi-weekly payoff, closing costs, ARM & PDF reports',
  ),
  scenarios(
    'Scenarios',
    Icons.view_column_outlined,
    'Options, Loan Programs, Buydown, Refi, 2nd Lien, Rent vs Buy, History',
  ),
  aiStudio(
    'AI & Voice',
    Icons.auto_awesome_outlined,
    'Voice input, Prompt Lab, model controls, and Agent Skills',
  ),
  sharing(
    'Share & Branding',
    Icons.ios_share,
    'Quote cards, SMS/Email templates, and MLO NMLS branding',
  ),
  privacy(
    'Settings & Web',
    Icons.shield_outlined,
    'Local device storage privacy, web offline use, and updates',
  );

  const HelpCategory(this.label, this.icon, this.subtitle);

  final String label;
  final IconData icon;
  final String subtitle;
}

/// Step-by-step instructional guide for an MLO-Calc feature.
@immutable
class HowToGuide {
  const HowToGuide({
    required this.id,
    required this.category,
    required this.title,
    required this.summary,
    required this.icon,
    required this.steps,
    this.featureId,
    this.opensSettings = false,
    this.proTips = const <String>[],
    this.tags = const <String>[],
  });

  final String id;
  final HelpCategory category;
  final String title;
  final String summary;
  final IconData icon;
  final String? featureId;
  final bool opensSettings;
  final List<String> steps;
  final List<String> proTips;
  final List<String> tags;

  bool matchesQuery(String normalizedQuery) {
    if (normalizedQuery.isEmpty) return true;
    return title.toLowerCase().contains(normalizedQuery) ||
        summary.toLowerCase().contains(normalizedQuery) ||
        category.label.toLowerCase().contains(normalizedQuery) ||
        steps.any((s) => s.toLowerCase().contains(normalizedQuery)) ||
        proTips.any((t) => t.toLowerCase().contains(normalizedQuery)) ||
        tags.any((t) => t.toLowerCase().contains(normalizedQuery));
  }
}

/// Frequently asked question and concise, practical answer.
@immutable
class FaqItem {
  const FaqItem({
    required this.id,
    required this.category,
    required this.question,
    required this.answer,
    this.tags = const <String>[],
  });

  final String id;
  final HelpCategory category;
  final String question;
  final String answer;
  final List<String> tags;

  bool matchesQuery(String normalizedQuery) {
    if (normalizedQuery.isEmpty) return true;
    return question.toLowerCase().contains(normalizedQuery) ||
        answer.toLowerCase().contains(normalizedQuery) ||
        category.label.toLowerCase().contains(normalizedQuery) ||
        tags.any((t) => t.toLowerCase().contains(normalizedQuery));
  }
}

/// Quick reference shortcut, gesture, or copyable sample query.
@immutable
class QuickShortcutItem {
  const QuickShortcutItem({
    required this.group,
    required this.trigger,
    required this.description,
    this.copyable = false,
  });

  final String group;
  final String trigger;
  final String description;
  final bool copyable;

  bool matchesQuery(String normalizedQuery) {
    if (normalizedQuery.isEmpty) return true;
    return group.toLowerCase().contains(normalizedQuery) ||
        trigger.toLowerCase().contains(normalizedQuery) ||
        description.toLowerCase().contains(normalizedQuery);
  }
}
