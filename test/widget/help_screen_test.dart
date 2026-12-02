import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loan_ranger/main.dart';
import 'package:loan_ranger/src/core/di/service_locator.dart';
import 'package:loan_ranger/src/core/navigation/feature_catalog.dart';
import 'package:loan_ranger/src/features/help/data/help_catalog.dart';
import 'package:loan_ranger/src/features/help/domain/models/help_content.dart';
import 'package:loan_ranger/src/features/help/presentation/screens/help_screen.dart';
import 'package:loan_ranger/src/features/settings/presentation/screens/settings_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await configureDependencies();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'calculator_layout': 'classic',
    });
  });

  group('HelpCatalog integrity', () {
    test('guides and faqs have unique ids and non-empty fields', () {
      final guideIds = HelpCatalog.guides.map((g) => g.id).toList();
      expect(guideIds.toSet().length, guideIds.length);
      for (final guide in HelpCatalog.guides) {
        expect(guide.title.trim(), isNotEmpty);
        expect(guide.summary.trim(), isNotEmpty);
        expect(guide.steps, isNotEmpty);
      }

      final faqIds = HelpCatalog.faqs.map((f) => f.id).toList();
      expect(faqIds.toSet().length, faqIds.length);
      for (final faq in HelpCatalog.faqs) {
        expect(faq.question.trim(), isNotEmpty);
        expect(faq.answer.trim(), isNotEmpty);
      }
    });

    test('covers every workspace feature outside help itself', () {
      final documentedFeatureIds = HelpCatalog.guides
          .map((g) => g.featureId)
          .whereType<String>()
          .toSet();

      for (final feature in FeatureCatalog.workspaceFeatures) {
        if (feature.id == FeatureCatalog.helpId) continue;
        expect(
          documentedFeatureIds,
          contains(feature.id),
          reason: 'Feature "${feature.id}" must have a How-To guide',
        );
      }
    });
  });

  group('HelpScreen UI', () {
    testWidgets('renders tabs, expands guide steps, and filters by search', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: buildAppProviders(),
          child: const MaterialApp(home: HelpScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('How-To & FAQs'), findsOneWidget);
      expect(find.text('How-To'), findsOneWidget);
      expect(find.text('FAQs'), findsOneWidget);
      expect(find.text('Shortcuts'), findsOneWidget);

      // Expand a guide to reveal numbered steps and Pro Tip
      await tester.tap(
        find.text('Modern Calculator & 3-Way Purchase Triangle'),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Core 4 Loan Solve:'), findsOneWidget);
      expect(find.text('Pro Tip'), findsOneWidget);

      // Search filters guides down to matching entries
      await tester.enterText(
        find.byKey(const Key('help_search_field')),
        'buydown',
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Temporary Buydowns (3-2-1, 2-1, 1-1, 1-0)'),
        findsOneWidget,
      );
      expect(
        find.text('Modern Calculator & 3-Way Purchase Triangle'),
        findsNothing,
      );

      // Switch to FAQs tab while search query is active
      await tester.tap(find.text('FAQs'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Do Buydown, Refinance, and Amortization'),
        findsOneWidget,
      );

      // Clear search and test category filtering on FAQs
      await tester.tap(find.byKey(const Key('help_search_clear')));
      await tester.pumpAndSettle();
      final privacyChip = find.text(HelpCategory.privacy.label);
      await tester.ensureVisible(privacyChip);
      await tester.pumpAndSettle();
      await tester.tap(privacyChip);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('where are my settings, API key'),
        findsOneWidget,
      );
    });

    testWidgets('initialTabIndex opens directly on FAQs tab', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: buildAppProviders(),
          child: const MaterialApp(home: HelpScreen(initialTabIndex: 1)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Expand all'), findsOneWidget);
      expect(
        find.text('Why didn\'t a loan field calculate automatically?'),
        findsOneWidget,
      );
    });

    testWidgets('MainNavigator AppBar Help button opens HelpScreen', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(500, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MultiProvider(
          providers: buildAppProviders(),
          child: const MaterialApp(home: MainNavigator()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('How-To & FAQs'));
      await tester.pumpAndSettle();

      expect(find.byType(HelpScreen), findsOneWidget);
      expect(find.text('Getting Started & Navigation'), findsOneWidget);
    });

    testWidgets('SettingsScreen Help & Reference opens FAQs tab', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: buildAppProviders(),
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Frequently Asked Questions'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(find.text('Feature How-To Guides'), findsOneWidget);
      await tester.tap(find.text('Frequently Asked Questions'));
      await tester.pumpAndSettle();

      expect(find.byType(HelpScreen), findsOneWidget);
      expect(find.text('Expand all'), findsOneWidget);
    });
  });
}
