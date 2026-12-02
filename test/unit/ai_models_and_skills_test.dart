import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:loan_ranger/main.dart';
import 'package:loan_ranger/src/core/di/service_locator.dart';
import 'package:loan_ranger/src/core/persistence/preference_store.dart';
import 'package:loan_ranger/src/core/persistence/secure_store.dart';
import 'package:loan_ranger/src/core/services/connectivity_service.dart';
import 'package:loan_ranger/src/features/nlp/application/providers/ai_skills_provider.dart';
import 'package:loan_ranger/src/features/nlp/application/providers/nlp_settings_provider.dart';
import 'package:loan_ranger/src/features/nlp/domain/models/ai_model_config.dart';
import 'package:loan_ranger/src/features/nlp/domain/models/ai_skill.dart';
import 'package:loan_ranger/src/features/nlp/domain/services/nlp_cache_service.dart';
import 'package:loan_ranger/src/features/nlp/domain/services/nlp_calculator_service.dart';
import 'package:loan_ranger/src/features/nlp/presentation/screens/ai_studio_screen.dart';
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

  group('AiModelConfig & NlpSettingsProvider', () {
    test('AiModelConfig JSON round-trip preserves all fields', () {
      const config = AiModelConfig(
        modelId: 'gemini-2.5-pro',
        temperature: 0.9,
        maxOutputTokens: 2048,
        thinkingLevel: AiThinkingLevel.high,
        enableGoogleSearch: true,
        enableStructuredJson: false,
        globalSystemPrompt: 'Always include NMLS compliance note.',
        enableVoiceNlp: false,
        enableClientPitch: true,
        enableDtiAdvice: false,
        enablePointsAdvice: false,
        enablePayoffMilestones: true,
        enableRentVsBuyMemo: false,
      );

      final restored = AiModelConfig.fromJson(config.toJson());
      expect(restored, config);
    });

    test(
      'load() restores persisted config and auto-initializes NLPCalculatorService',
      () async {
        final secureStore = InMemorySecureStore();
        await secureStore.write(
          key: 'geminiApiKey',
          value: 'AIza-test-key-123',
        );
        final prefs = PreferenceStore();
        final nlpService = NLPCalculatorService();
        final connectivity = ConnectivityService();
        final cache = NlpCacheService(
          secureStore: secureStore,
          preferenceStore: prefs,
        );

        final firstProvider = NlpSettingsProvider(
          connectivity: connectivity,
          cache: cache,
          calculatorService: nlpService,
          secureStore: secureStore,
          preferenceStore: prefs,
        );
        await firstProvider.load();
        await firstProvider.updateModelConfig(
          const AiModelConfig(
            modelId: 'gemini-2.5-pro',
            thinkingLevel: AiThinkingLevel.medium,
            enableGoogleSearch: true,
            temperature: 0.7,
            maxOutputTokens: 2048,
            globalSystemPrompt: 'Concise MLO persona',
          ),
        );
        firstProvider.dispose();

        // Reload in a fresh provider + service instance (startup regression check)
        final freshService = NLPCalculatorService();
        final reloadedProvider = NlpSettingsProvider(
          connectivity: ConnectivityService(),
          cache: NlpCacheService(
            secureStore: secureStore,
            preferenceStore: PreferenceStore(),
          ),
          calculatorService: freshService,
          secureStore: secureStore,
          preferenceStore: PreferenceStore(),
        );
        await reloadedProvider.load();

        expect(reloadedProvider.hasKey, isTrue);
        expect(freshService.isInitialized, isTrue);
        expect(freshService.config.modelId, 'gemini-2.5-pro');
        expect(freshService.config.thinkingLevel, AiThinkingLevel.medium);
        expect(freshService.config.enableGoogleSearch, isTrue);
        expect(freshService.config.temperature, 0.7);
        expect(freshService.config.maxOutputTokens, 2048);
        expect(freshService.config.globalSystemPrompt, 'Concise MLO persona');

        await reloadedProvider.setApiKey('');
        expect(reloadedProvider.hasKey, isFalse);
        expect(freshService.isInitialized, isFalse);
        reloadedProvider.dispose();
      },
    );
  });

  group('NLPCalculatorService REST & Agent Skills', () {
    test(
      'generateText sends selected model, thinkingConfig, google_search, systemInstruction, and parses grounding sources',
      () async {
        late Uri capturedUri;
        late Map<String, String> capturedHeaders;
        late Map<String, dynamic> capturedBody;

        final mockClient = MockClient((request) async {
          capturedUri = request.url;
          capturedHeaders = request.headers;
          capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {'text': 'internal reasoning', 'thought': true},
                      {'text': 'Final MLO answer with current limits.'},
                    ],
                  },
                  'groundingMetadata': {
                    'groundingChunks': [
                      {
                        'web': {
                          'title': 'FHFA Limits',
                          'uri': 'https://www.fhfa.gov/limits',
                        },
                      },
                    ],
                  },
                },
              ],
              'usageMetadata': {
                'promptTokenCount': 42,
                'candidatesTokenCount': 18,
              },
            }),
            200,
          );
        });

        final service = NLPCalculatorService(httpClient: mockClient);
        await service.initialize(
          'secret-key-99',
          config: const AiModelConfig(
            modelId: 'gemini-2.5-pro',
            temperature: 0.6,
            maxOutputTokens: 2048,
            thinkingLevel: AiThinkingLevel.medium,
            enableGoogleSearch: true,
            globalSystemPrompt: 'Global MLO rule',
          ),
        );

        final res = await service.generateText(
          prompt: 'Check conforming limits',
          systemPrompt: 'Skill-specific role',
        );

        expect(
          capturedUri.toString(),
          'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-pro:generateContent',
        );
        expect(capturedHeaders['x-goog-api-key'], 'secret-key-99');
        expect(
          capturedBody['systemInstruction']['parts'][0]['text'],
          'Global MLO rule\n\nSkill-specific role',
        );
        expect(capturedBody['generationConfig']['temperature'], 0.6);
        expect(capturedBody['generationConfig']['maxOutputTokens'], 2048);
        expect(
          capturedBody['generationConfig']['thinkingConfig']['thinkingBudget'],
          AiThinkingLevel.medium.budget,
        );
        expect(capturedBody['tools'], [
          {'google_search': <String, dynamic>{}},
        ]);
        expect(res.text, 'Final MLO answer with current limits.');
        expect(res.sources.length, 1);
        expect(res.sources.first.title, 'FHFA Limits');
        expect(res.sources.first.uri, 'https://www.fhfa.gov/limits');
        expect(res.promptTokens, 42);
        expect(res.outputTokens, 18);
      },
    );

    test(
      'generateText omits google_search when expectJson is true and retries on HTTP 400 with optional features',
      () async {
        final requests = <Map<String, dynamic>>[];
        int calls = 0;

        final mockClient = MockClient((request) async {
          calls++;
          requests.add(jsonDecode(request.body) as Map<String, dynamic>);
          if (calls == 1) {
            return http.Response('{"error":"thinking unsupported"}', 400);
          }
          return http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {
                        'text':
                            '{"action":"calculate_payment","loanAmount":400000,"explanation":"ok"}',
                      },
                    ],
                  },
                },
              ],
            }),
            200,
          );
        });

        final service = NLPCalculatorService(httpClient: mockClient);
        await service.initialize(
          'key-400',
          config: const AiModelConfig(
            modelId: 'gemini-custom',
            thinkingLevel: AiThinkingLevel.high,
            enableGoogleSearch: true,
            enableStructuredJson: true,
          ),
        );

        final res = await service.generateText(
          prompt: 'parse 400k',
          expectJson: true,
        );

        expect(calls, 2);
        expect(requests[0].containsKey('tools'), isFalse);
        expect(
          requests[0]['generationConfig']['responseMimeType'],
          'application/json',
        );
        expect(
          requests[0]['generationConfig'].containsKey('thinkingConfig'),
          isTrue,
        );
        expect(
          requests[1]['generationConfig'].containsKey('thinkingConfig'),
          isFalse,
        );
        expect(res.text, contains('calculate_payment'));
      },
    );

    test(
      'fetchAvailableModels filters generateContent Gemini models',
      () async {
        final mockClient = MockClient((request) async {
          expect(request.headers['x-goog-api-key'], 'live-key');
          return http.Response(
            jsonEncode({
              'models': [
                {
                  'name': 'models/gemini-2.5-flash',
                  'displayName': 'Gemini 2.5 Flash',
                  'supportedGenerationMethods': ['generateContent'],
                },
                {
                  'name': 'models/text-embedding-004',
                  'displayName': 'Embedding',
                  'supportedGenerationMethods': ['embedContent'],
                },
                {
                  'name': 'models/gemini-2.5-pro',
                  'displayName': 'Gemini 2.5 Pro',
                  'supportedGenerationMethods': ['generateContent'],
                },
              ],
            }),
            200,
          );
        });

        final service = NLPCalculatorService(httpClient: mockClient);
        final models = await service.fetchAvailableModels('live-key');
        expect(models.map((m) => m.id).toList(), [
          'gemini-2.5-pro',
          'gemini-2.5-flash',
        ]);
      },
    );

    test('feature toggles bypass online API when turned off', () async {
      bool httpCalled = false;
      final mockClient = MockClient((request) async {
        httpCalled = true;
        return http.Response('{}', 200);
      });

      final service = NLPCalculatorService(httpClient: mockClient);
      await service.initialize(
        'test-key',
        config: const AiModelConfig(
          enableClientPitch: false,
          enableDtiAdvice: false,
        ),
      );

      final pitch = await service.generateClientPitch(
        loanAmount: 400000,
        interestRate: 6.5,
        termYears: 30,
        monthlyPayment: 2528.27,
      );
      final dti = await service.generateDtiAdvice(
        frontEndDti: 26,
        backEndDti: 34,
        annualIncome: 140000,
        monthlyDebt: 500,
        piti: 3100,
      );

      expect(httpCalled, isFalse);
      expect(pitch, contains('400000'));
      expect(dti, contains('Excellent DTI'));
    });

    test(
      'runSkill renders placeholders, applies overrides, and extracts calculation when enabled',
      () async {
        String? capturedModelPath;
        String? capturedPromptText;

        final mockClient = MockClient((request) async {
          capturedModelPath = request.url.path;
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          capturedPromptText =
              body['contents'][0]['parts'][0]['text'] as String;
          if (body['generationConfig']['responseMimeType'] ==
              'application/json') {
            return http.Response(
              jsonEncode({
                'candidates': [
                  {
                    'content': {
                      'parts': [
                        {
                          'text':
                              '{"action":"calculate_payment","loanAmount":450000,"interestRate":6.25,"termYears":30,"explanation":"Calculated 450k at 6.25%"}',
                        },
                      ],
                    },
                  },
                ],
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {'text': 'Scenario ready to apply.'},
                    ],
                  },
                },
              ],
            }),
            200,
          );
        });

        final service = NLPCalculatorService(httpClient: mockClient);
        await service.initialize(
          'skill-key',
          config: const AiModelConfig(modelId: 'gemini-2.5-flash'),
        );

        final skill = DefaultAiSkills.findDefaultById('scenario_agent')!;
        final run = await service.runSkill(
          skill: skill,
          contextVariables: const {
            'price': r'$500,000',
            'loanAmount': r'$400,000',
            'downPayment': r'$100,000 (20.0%)',
            'interestRate': '6.500%',
            'termYears': '30 years',
            'annualIncome': r'$150,000',
            'monthlyDebt': r'$500',
            'programName': 'Conventional 30yr',
          },
          userInput: '450k loan at 6.25% for 30 years',
          modelIdOverride: 'gemini-2.5-pro',
        );

        expect(capturedModelPath, contains('gemini-2.5-pro:generateContent'));
        expect(capturedPromptText, contains('Conventional 30yr'));
        expect(capturedPromptText, contains('450k loan at 6.25% for 30 years'));
        expect(run.usedOnlineAi, isTrue);
        expect(run.extractedCalculation, isNotNull);
        expect(run.extractedCalculation!.loanAmount, 450000);
        expect(run.extractedCalculation!.interestRate, 6.25);

        // Offline fallback check
        await service.initialize('');
        final offlineRun = await service.runSkill(
          skill: skill,
          contextVariables: const {'programName': 'FHA 30yr'},
          userInput: '350k loan at 6.0% for 30 years',
        );
        expect(offlineRun.usedOnlineAi, isFalse);
        expect(offlineRun.modelId, 'offline-local');
        expect(offlineRun.extractedCalculation?.loanAmount, 350000);
      },
    );
  });

  group('AiSkillsProvider', () {
    test(
      'supports built-in editing/reset, custom skills, run history, Worked counter, and promoteRunToSkill',
      () async {
        final provider = AiSkillsProvider(preferenceStore: PreferenceStore());
        await provider.load();

        expect(provider.builtInSkills.length, 6);
        final firstBuiltIn = provider.builtInSkills.first;

        // Edit & reset built-in skill
        await provider.updateSkill(
          firstBuiltIn.copyWith(name: 'Custom Quote Summary'),
        );
        expect(provider.isBuiltInModified(firstBuiltIn.id), isTrue);
        expect(provider.getById(firstBuiltIn.id)?.name, 'Custom Quote Summary');

        await provider.resetBuiltInSkill(firstBuiltIn.id);
        expect(provider.isBuiltInModified(firstBuiltIn.id), isFalse);
        expect(provider.getById(firstBuiltIn.id)?.name, firstBuiltIn.name);

        // Add, duplicate, pin, delete custom skill
        final custom = await provider.addSkill(
          name: 'FHA Cash Summary',
          promptTemplate: 'Summarize {{loanAmount}} FHA quote.',
          canApplyToCalculator: true,
        );
        final copy = await provider.duplicateSkill(custom);
        expect(copy.name, 'FHA Cash Summary (Copy)');
        await provider.togglePin(custom.id);
        expect(provider.getById(custom.id)?.isPinned, isTrue);

        // Record Prompt Lab run -> mark worked -> promote to Skill
        final labRun = AiSkillRunRecord(
          id: 'run-1',
          skillName: 'Prompt Lab',
          modelId: 'gemini-2.5-pro',
          promptUsed: 'Analyze {{loanAmount}} at {{interestRate}}',
          systemPromptUsed: 'Be concise',
          userInput: 'First-time buyer',
          output: 'Analysis complete',
          usedOnlineAi: true,
          timestamp: DateTime.now(),
          temperatureUsed: 0.5,
          thinkingLevelUsed: AiThinkingLevel.medium,
          googleSearchUsed: true,
          canApplyToCalculator: true,
        );
        await provider.recordRun(labRun);
        await provider.markRunWorked('run-1', worked: true);
        expect(provider.workedRuns.length, 1);

        final promoted = await provider.promoteRunToSkill(
          provider.recentRuns.first,
          name: 'First-Time Buyer Coach',
          category: AiSkillCategory.strategy,
        );
        expect(promoted.name, 'First-Time Buyer Coach');
        expect(promoted.modelIdOverride, 'gemini-2.5-pro');
        expect(promoted.thinkingLevelOverride, AiThinkingLevel.medium);
        expect(promoted.enableGoogleSearchOverride, isTrue);
        expect(promoted.canApplyToCalculator, isTrue);
        expect(promoted.successCount, 1);

        // Persistence across reload
        final reloaded = AiSkillsProvider(preferenceStore: PreferenceStore());
        await reloaded.load();
        expect(reloaded.getById('first')?.name, isNull);
        expect(reloaded.getById(promoted.id)?.name, 'First-Time Buyer Coach');
        expect(reloaded.recentRuns.first.worked, isTrue);

        await reloaded.deleteSkill(copy.id);
        expect(reloaded.getById(copy.id), isNull);
      },
    );
  });

  group('SettingsScreen & AiStudioScreen Widget Tests', () {
    testWidgets(
      'SettingsScreen exposes AI model & feature controls and navigates to AI Studio',
      (tester) async {
        await tester.pumpWidget(
          MultiProvider(
            providers: buildAppProviders(),
            child: const MaterialApp(home: SettingsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('AI Studio & Agent Skills'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        expect(find.text('AI Model'), findsOneWidget);
        expect(
          find.text('Gemini 2.5 Flash (gemini-2.5-flash)'),
          findsOneWidget,
        );

        await tester.scrollUntilVisible(
          find.text('High'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('High'));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('Google Search Grounding'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Google Search Grounding'));
        await tester.pumpAndSettle();

        final ctx = tester.element(find.byType(SettingsScreen));
        final nlpSettings = ctx.read<NlpSettingsProvider>();
        expect(nlpSettings.modelConfig.thinkingLevel, AiThinkingLevel.high);
        expect(nlpSettings.modelConfig.enableGoogleSearch, isTrue);

        // Navigate to AI Studio from Settings
        await tester.scrollUntilVisible(
          find.text('AI Studio & Agent Skills'),
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('AI Studio & Agent Skills'));
        await tester.pumpAndSettle();

        expect(find.text('AI Studio & Skills'), findsOneWidget);
        expect(find.text('Client Quote Pitch'), findsOneWidget);
      },
    );

    testWidgets(
      'AiStudioScreen runs a Prompt Lab prompt, marks it Worked!, and saves it as a reusable Skill',
      (tester) async {
        await tester.pumpWidget(
          MultiProvider(
            providers: buildAppProviders(),
            child: const MaterialApp(home: AiStudioScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Client Quote Pitch'), findsOneWidget);

        // Switch to Prompt Lab tab
        await tester.tap(find.text('Prompt Lab'));
        await tester.pumpAndSettle();

        final verticalScrollable = find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        );

        await tester.scrollUntilVisible(
          find.text('Run Prompt'),
          200,
          scrollable: verticalScrollable.last,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Run Prompt'));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Offline Preview (Prompt Lab)'),
          findsOneWidget,
        );

        // Mark Worked! and Save as Skill
        await tester.scrollUntilVisible(
          find.text('Worked!'),
          150,
          scrollable: verticalScrollable.last,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Worked!'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Save as Skill'));
        await tester.pumpAndSettle();

        expect(find.text('Save Agent Skill'), findsOneWidget);
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Skill Name'),
          'Weekend Rate Sheet Pitch',
        );
        await tester.scrollUntilVisible(
          find.text('Save Skill'),
          250,
          scrollable: find
              .descendant(
                of: find.byType(Form),
                matching: find.byWidgetPredicate(
                  (w) =>
                      w is Scrollable && w.axisDirection == AxisDirection.down,
                ),
              )
              .first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save Skill'));
        await tester.pumpAndSettle();

        final ctx = tester.element(find.byType(AiStudioScreen));
        expect(
          ctx.read<AiSkillsProvider>().customSkills.map((s) => s.name),
          contains('Weekend Rate Sheet Pitch'),
        );
        expect(find.text('Weekend Rate Sheet Pitch'), findsOneWidget);
      },
    );
  });
}
