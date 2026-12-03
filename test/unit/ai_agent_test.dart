import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:loan_ranger/src/core/di/service_locator.dart';
import 'package:loan_ranger/src/core/persistence/preference_store.dart';
import 'package:loan_ranger/src/core/persistence/secure_store.dart';
import 'package:loan_ranger/src/core/services/connectivity_service.dart';
import 'package:loan_ranger/src/core/theme/theme_provider.dart';
import 'package:loan_ranger/src/core/utils/unit_conversion.dart';
import 'package:loan_ranger/src/features/arm/domain/services/arm_preset_service.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/calculator_provider.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/layout_preference_provider.dart';
import 'package:loan_ranger/src/features/calculator/domain/models/escrow_unit.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/amortization_service.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/core_calculation_service.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/persistence_service.dart';
import 'package:loan_ranger/src/features/calculator/domain/services/qualification_service.dart';
import 'package:loan_ranger/src/features/loan_programs/application/providers/loan_programs_provider.dart';
import 'package:loan_ranger/src/features/nlp/application/providers/ai_agent_provider.dart';
import 'package:loan_ranger/src/features/nlp/application/providers/ai_skills_provider.dart';
import 'package:loan_ranger/src/features/nlp/application/providers/nlp_settings_provider.dart';
import 'package:loan_ranger/src/features/nlp/domain/models/ai_agent_models.dart';
import 'package:loan_ranger/src/features/nlp/domain/models/ai_model_config.dart';
import 'package:loan_ranger/src/features/nlp/domain/services/agent_attachment_picker.dart';
import 'package:loan_ranger/src/features/nlp/domain/services/ai_agent_tool_executor.dart';
import 'package:loan_ranger/src/features/nlp/domain/services/nlp_cache_service.dart';
import 'package:loan_ranger/src/features/nlp/domain/services/nlp_calculator_service.dart';
import 'package:loan_ranger/src/features/nlp/presentation/screens/ai_agent_screen.dart';
import 'package:loan_ranger/src/features/options/application/rate_sheet_store.dart';
import 'package:loan_ranger/src/features/qualification/application/providers/qualifying_ratios_provider.dart';
import 'package:loan_ranger/src/features/settings/domain/providers/mlo_profile_provider.dart';
import 'package:loan_ranger/src/features/settings/domain/services/app_backup_service.dart';
import 'package:loan_ranger/src/features/share/application/providers/share_templates_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// 1x1 transparent PNG
final Uint8List _samplePngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
);

class _FakeAttachmentPicker extends AgentAttachmentPicker {
  _FakeAttachmentPicker(this._attachments);

  final List<AiAgentAttachment> _attachments;

  @override
  bool get supportsCamera => false;

  @override
  Future<List<AiAgentAttachment>> pickImagesAndPdfs() async => _attachments;
}

class _AgentTestHarness {
  _AgentTestHarness({http.Client? httpClient}) {
    prefs = PreferenceStore();
    secure = InMemorySecureStore();
    mlo = MloProfileProvider(preferenceStore: prefs, secureStore: secure);
    theme = ThemeProvider(preferenceStore: prefs);
    layout = LayoutPreferenceProvider(preferenceStore: prefs);
    units = UnitConversionProvider(preferenceStore: prefs);
    ratios = QualifyingRatiosProvider(preferenceStore: prefs);
    programs = LoanProgramsProvider(preferenceStore: prefs);
    templates = ShareTemplatesProvider(preferenceStore: prefs);
    connectivity = ConnectivityService();
    nlpCache = NlpCacheService(secureStore: secure, preferenceStore: prefs);
    nlpCalc = NLPCalculatorService(httpClient: httpClient);
    nlp = NlpSettingsProvider(
      connectivity: connectivity,
      cache: nlpCache,
      calculatorService: nlpCalc,
      secureStore: secure,
      preferenceStore: prefs,
    );
    skills = AiSkillsProvider(preferenceStore: prefs);
    calc = CalculatorProvider(
      coreCalculationService: serviceLocator<CoreCalculationService>(),
      amortizationService: serviceLocator<AmortizationService>(),
      qualificationService: serviceLocator<QualificationService>(),
      persistenceService: CalculatorPersistenceService(
        secureStore: secure,
        legacyStore: prefs,
      ),
    );
    armStorage = ArmPresetStorage(secureStore: secure);
    backup = AppBackupService(
      mloProfile: mlo,
      theme: theme,
      layout: layout,
      units: units,
      ratios: ratios,
      loanPrograms: programs,
      shareTemplates: templates,
      nlpSettings: nlp,
      aiSkills: skills,
      calculator: calc,
      preferenceStore: prefs,
      armPresetStorage: armStorage,
    );
    executor = AiAgentToolExecutor(
      mloProfile: mlo,
      theme: theme,
      layout: layout,
      units: units,
      ratios: ratios,
      loanPrograms: programs,
      shareTemplates: templates,
      nlpSettings: nlp,
      aiSkills: skills,
      calculator: calc,
      preferenceStore: prefs,
      armPresetStorage: armStorage,
    );
    agent = AiAgentProvider(
      nlpService: nlpCalc,
      nlpSettings: nlp,
      toolExecutor: executor,
      backupService: backup,
      preferenceStore: prefs,
    );
  }

  late final PreferenceStore prefs;
  late final InMemorySecureStore secure;
  late final MloProfileProvider mlo;
  late final ThemeProvider theme;
  late final LayoutPreferenceProvider layout;
  late final UnitConversionProvider units;
  late final QualifyingRatiosProvider ratios;
  late final LoanProgramsProvider programs;
  late final ShareTemplatesProvider templates;
  late final ConnectivityService connectivity;
  late final NlpCacheService nlpCache;
  late final NLPCalculatorService nlpCalc;
  late final NlpSettingsProvider nlp;
  late final AiSkillsProvider skills;
  late final CalculatorProvider calc;
  late final ArmPresetStorage armStorage;
  late final AppBackupService backup;
  late final AiAgentToolExecutor executor;
  late final AiAgentProvider agent;

  Future<void> loadAll({String? apiKey}) async {
    if (apiKey != null) {
      await secure.write(key: 'geminiApiKey', value: apiKey);
    }
    await prefs.load();
    await Future.wait([
      mlo.load(),
      theme.load(),
      layout.load(),
      units.load(),
      ratios.load(),
      programs.load(),
      templates.load(),
      skills.load(),
      nlp.load(),
      agent.load(),
      calc.initialize(),
    ]);
  }

  void dispose() {
    agent.dispose();
    mlo.dispose();
    theme.dispose();
    layout.dispose();
    units.dispose();
    ratios.dispose();
    programs.dispose();
    templates.dispose();
    nlp.dispose();
    skills.dispose();
    calc.dispose();
    connectivity.dispose();
    nlpCalc.dispose();
  }
}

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

  group('AiAgentToolExecutor', () {
    test(
      'creates, updates, selects, deletes, and resets loan programs + rate sheet',
      () async {
        final h = _AgentTestHarness();
        await h.loadAll();

        // Create custom loan program with MI and rate sheet rate
        final createRes = await h.executor.execute('upsert_loan_program', {
          'name': 'Elite DSCR 30',
          'description': 'Investor cash-flow loan',
          'type': 'nonQm',
          'housingRatio': 0,
          'debtRatio': 0,
          'minDownPaymentPercent': 20,
          'maxLoanAmount': 2500000,
          'annualMiPercent': 0.25,
          'rateSheetRate': 7.125,
          'selectAfterSave': true,
        });
        expect(createRes.success, isTrue);
        expect(createRes.mutatedAppState, isTrue);

        final createdId = (createRes.data['program'] as Map)['id'] as String;
        expect(h.programs.selectedProgram?.id, createdId);
        expect(
          RateSheetStore(h.prefs).load().ratesByProgramId[createdId],
          7.125,
        );

        // Update custom program by name
        final updateRes = await h.executor.execute('upsert_loan_program', {
          'name': 'Elite DSCR 30',
          'minDownPaymentPercent': 25,
        });
        expect(updateRes.success, isTrue);
        expect(h.programs.getById(createdId)?.minDownPaymentPercent, 25);

        // Override built-in and reset it
        final overrideRes = await h.executor.execute('upsert_loan_program', {
          'id': 'fha_30',
          'debtRatio': 55,
        });
        expect(overrideRes.success, isTrue);
        expect(h.programs.getById('fha_30')?.debtRatio, 55);

        final resetRes = await h.executor.execute('reset_loan_programs', {
          'id': 'fha_30',
        });
        expect(resetRes.success, isTrue);
        expect(h.programs.getById('fha_30')?.debtRatio, 43);

        // Cannot delete built-in
        final failDelete = await h.executor.execute('delete_loan_program', {
          'id': 'fha_30',
        });
        expect(failDelete.success, isFalse);

        // Can delete custom
        final deleteCustom = await h.executor.execute('delete_loan_program', {
          'id': createdId,
        });
        expect(deleteCustom.success, isTrue);
        expect(h.programs.getById(createdId), isNull);

        // Batch rate sheet update
        final rateSheetRes = await h.executor.execute('update_rate_sheet', {
          'replaceAll': true,
          'rates': [
            {'programIdOrName': 'Conventional 30-Year', 'interestRate': 6.375},
            {'programIdOrName': 'fha_30', 'interestRate': 5.875},
          ],
        });
        expect(rateSheetRes.success, isTrue);
        final sheet = RateSheetStore(h.prefs).load().ratesByProgramId;
        expect(sheet['conventional_30'], 6.375);
        expect(sheet['fha_30'], 5.875);

        h.dispose();
      },
    );

    test('manages share templates, AI skills, and qualifying ratios', () async {
      final h = _AgentTestHarness();
      await h.loadAll();

      // Share templates
      final tplRes = await h.executor.execute('upsert_share_template', {
        'name': 'VIP SMS Quote',
        'body': 'Loan {{loan_amount}} @ {{interest_rate}} -> {{piti_payment}}',
        'assignToChannels': ['sms'],
      });
      expect(tplRes.success, isTrue);
      final tplId = (tplRes.data['template'] as Map)['id'] as String;
      expect(h.templates.selectedTemplateIds[ShareChannel.sms], tplId);

      // AI skills
      final skillRes = await h.executor.execute('upsert_ai_skill', {
        'name': 'AUS Pre-Check',
        'description': 'Checks DTI and LTV',
        'category': 'underwriting',
        'systemPrompt': 'Be concise.',
        'promptTemplate': 'Review {{programName}} at {{interestRate}}',
        'isPinned': true,
        'thinkingLevelOverride': 'low',
      });
      expect(skillRes.success, isTrue);
      final skillId = (skillRes.data['skill'] as Map)['id'] as String;
      expect(h.skills.getById(skillId)?.isPinned, isTrue);

      // Qualifying ratios
      final ratioRes = await h.executor.execute('upsert_qualifying_ratio', {
        'name': 'FHA Expanded',
        'housingRatio': 40,
        'debtRatio': 50,
        'selectAfterSave': true,
      });
      expect(ratioRes.success, isTrue);
      expect(h.ratios.selectedRatio?.name, 'FHA Expanded');
      expect(h.calc.qualRatio1.debtRatio, 50);

      // Delete custom items
      expect(
        (await h.executor.execute('delete_share_template', {
          'id': tplId,
        })).success,
        isTrue,
      );
      expect(
        (await h.executor.execute('delete_ai_skill', {'id': skillId})).success,
        isTrue,
      );
      final ratioId = (ratioRes.data['ratio'] as Map)['id'] as String;
      expect(
        (await h.executor.execute('delete_qualifying_ratio', {
          'id': ratioId,
        })).success,
        isTrue,
      );

      h.dispose();
    });

    test(
      'updates MLO profile (including attached logo), app preferences, AI settings, calculator, closing costs, and ARM preset',
      () async {
        final h = _AgentTestHarness();
        await h.loadAll();

        final logoAttachment = AiAgentAttachment(
          id: 'att_1',
          name: 'logo.png',
          mimeType: 'image/png',
          bytes: _samplePngBytes,
          sizeBytes: _samplePngBytes.length,
        );

        // Validation error on bad NMLS
        final badProfile = await h.executor.execute('update_mlo_profile', {
          'nmls': 'ABC',
        });
        expect(badProfile.success, isFalse);

        // Valid profile + attached logo
        final goodProfile = await h.executor.execute(
          'update_mlo_profile',
          {
            'name': 'Jordan Vance',
            'nmls': '1234567',
            'company': 'Summit Lending',
            'email': 'jordan@summit.com',
            'accentColorHex': '#1E40AF',
            'useAttachedImageIndexAsLogo': 0,
            'defaultInterestRate': 6.25,
          },
          currentAttachments: [logoAttachment],
        );
        expect(goodProfile.success, isTrue);
        expect(h.mlo.mloName, 'Jordan Vance');
        expect(h.mlo.mloNmls, '1234567');
        expect(h.mlo.accentColorValue, 0xFF1E40AF);
        expect(h.mlo.logoBytesBase64, base64Encode(_samplePngBytes));
        expect(h.mlo.defaultInterestRate, 6.25);

        // App preferences
        final prefRes = await h.executor.execute('update_app_preferences', {
          'themeMode': 'dark',
          'calculatorLayout': 'modern',
          'taxInsuranceUnit': 'monthly',
          'escrowTaxPeriod': 'monthly',
        });
        expect(prefRes.success, isTrue);
        expect(h.theme.themeMode, ThemeMode.dark);
        expect(h.layout.isModern, isTrue);
        expect(h.units.isTaxInsuranceMonthly, isTrue);
        final escrow = await EscrowUnitPreferences.load();
        expect(escrow.tax, EscrowPeriod.monthly);

        // AI settings
        final aiRes = await h.executor.execute('update_ai_settings', {
          'modelId': 'gemini-2.5-pro',
          'thinkingLevel': 'medium',
          'temperature': 0.6,
          'globalSystemPrompt': 'Always include NMLS.',
        });
        expect(aiRes.success, isTrue);
        expect(h.nlp.modelConfig.modelId, 'gemini-2.5-pro');
        expect(h.nlp.modelConfig.thinkingLevel, AiThinkingLevel.medium);

        // Calculator & closing costs
        final calcRes = await h.executor.execute('configure_calculator', {
          'price': 500000,
          'downPayment': 20,
          'interestRate': 6.5,
          'termYears': 30,
          'action': 'calculate_payment',
        });
        expect(calcRes.success, isTrue);
        expect(h.calc.loanAmount, 400000);
        expect(h.calc.payment, closeTo(2528.27, 0.5));

        final ccRes = await h.executor.execute('update_closing_costs', {
          'autoEstimate': true,
        });
        expect(ccRes.success, isTrue);
        expect(h.calc.closingCosts.total, greaterThan(0));

        // ARM preset
        final armRes = await h.executor.execute('update_arm_preset', {
          'initialRate': 5.5,
          'initialFixedYears': 7,
        });
        expect(armRes.success, isTrue);
        final savedArm = await h.armStorage.load();
        expect(savedArm?.initialRate, 5.5);
        expect(savedArm?.initialFixedYears, 7);

        // App state snapshot
        final snapRes = await h.executor.execute('get_app_state_snapshot', {
          'sections': ['profile', 'settings', 'calculator'],
        });
        expect(snapRes.success, isTrue);
        expect((snapRes.data['profile'] as Map)['mloName'], 'Jordan Vance');

        h.dispose();
      },
    );
  });

  group('AiAgentProvider Multi-Turn & Multimodal Flow', () {
    test(
      'processes image attachment + multi-turn tool calls preserving thoughtSignature, then cleanly undoes all changes',
      () async {
        final capturedPayloads = <Map<String, dynamic>>[];
        var callCount = 0;

        final mockHttp = MockClient((request) async {
          callCount++;
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          capturedPayloads.add(body);

          if (callCount == 1) {
            return http.Response(
              jsonEncode({
                'candidates': [
                  {
                    'content': {
                      'role': 'model',
                      'parts': [
                        {
                          'thought': true,
                          'text': 'Extracting rate sheet programs.',
                        },
                        {
                          'functionCall': {
                            'name': 'upsert_loan_program',
                            'args': {
                              'name': 'Bank Statement 12Mo',
                              'type': 'nonQm',
                              'housingRatio': 43,
                              'debtRatio': 50,
                              'minDownPaymentPercent': 10,
                              'rateSheetRate': 7.5,
                            },
                          },
                          'thoughtSignature': 'sig_round_1_abc',
                        },
                        {
                          'functionCall': {
                            'name': 'update_app_preferences',
                            'args': {'themeMode': 'dark'},
                          },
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
                    'role': 'model',
                    'parts': [
                      {
                        'text':
                            'Added Bank Statement 12Mo at 7.500% and switched to Dark Mode.',
                      },
                    ],
                  },
                },
              ],
            }),
            200,
          );
        });

        final h = _AgentTestHarness(httpClient: mockHttp);
        await h.loadAll(apiKey: 'AIza-test-agent-key');

        final initialProgramCount = h.programs.allPrograms.length;
        expect(h.theme.themeMode, ThemeMode.light);

        final attachment = AiAgentAttachment(
          id: 'img_1',
          name: 'rate_sheet.png',
          mimeType: 'image/png',
          bytes: _samplePngBytes,
          sizeBytes: _samplePngBytes.length,
        );

        await h.agent.sendMessage(
          'Set up the programs from this sheet and enable dark mode',
          attachments: [attachment],
        );

        expect(callCount, 2);
        // Verify Turn 1 payload includes multimodal inlineData and functionDeclarations without google_search or responseMimeType
        final turn1 = capturedPayloads[0];
        final turn1GenCfg = turn1['generationConfig'] as Map<String, dynamic>;
        expect(turn1GenCfg.containsKey('responseMimeType'), isFalse);
        final turn1Tools = turn1['tools'] as List;
        expect(
          (turn1Tools.first as Map).containsKey('functionDeclarations'),
          isTrue,
        );
        expect(
          turn1Tools.any((t) => (t as Map).containsKey('google_search')),
          isFalse,
        );

        final turn1Parts =
            ((turn1['contents'] as List).first as Map)['parts'] as List;
        expect(
          turn1Parts.any(
            (p) =>
                p is Map &&
                p['inlineData'] is Map &&
                (p['inlineData'] as Map)['mimeType'] == 'image/png',
          ),
          isTrue,
        );

        // Verify Turn 2 preserves thoughtSignature verbatim and sends functionResponses
        final turn2Contents = capturedPayloads[1]['contents'] as List;
        expect(turn2Contents.length, 3); // user, model, user(functionResponses)
        final echoedModelParts = (turn2Contents[1] as Map)['parts'] as List;
        expect(
          (echoedModelParts[1] as Map)['thoughtSignature'],
          'sig_round_1_abc',
        );
        final fnResponses = (turn2Contents[2] as Map)['parts'] as List;
        expect(fnResponses.length, 2);

        // Verify app state was mutated
        expect(h.programs.allPrograms.length, initialProgramCount + 1);
        expect(h.theme.themeMode, ThemeMode.dark);

        final assistantMsg = h.agent.messages.last;
        expect(assistantMsg.role, AiAgentRole.assistant);
        expect(assistantMsg.actions.length, 2);
        expect(assistantMsg.hasUndoSnapshot, isTrue);

        // Test 1-tap Undo reverts both program creation and dark mode
        final undone = await h.agent.undoMessageChanges(assistantMsg.id);
        expect(undone, isTrue);
        expect(h.programs.allPrograms.length, initialProgramCount);
        expect(h.theme.themeMode, ThemeMode.light);

        h.dispose();
      },
    );
  });

  group('AiAgentScreen Widget Tests', () {
    testWidgets(
      'attaches image via picker, runs agent, displays action cards, and undoes changes',
      (tester) async {
        var turn = 0;
        final mockHttp = MockClient((request) async {
          turn++;
          if (turn == 1) {
            return http.Response(
              jsonEncode({
                'candidates': [
                  {
                    'content': {
                      'role': 'model',
                      'parts': [
                        {
                          'functionCall': {
                            'name': 'upsert_loan_program',
                            'args': {
                              'name': 'Portfolio Flex 30',
                              'type': 'nonQm',
                              'housingRatio': 35,
                              'debtRatio': 48,
                              'minDownPaymentPercent': 15,
                            },
                          },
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
                    'role': 'model',
                    'parts': [
                      {
                        'text':
                            'Created Portfolio Flex 30 from your attachment.',
                      },
                    ],
                  },
                },
              ],
            }),
            200,
          );
        });

        final h = _AgentTestHarness(httpClient: mockHttp);
        await tester.runAsync(() => h.loadAll(apiKey: 'AIza-widget-key'));

        final fakePicker = _FakeAttachmentPicker([
          AiAgentAttachment(
            id: 'fake_1',
            name: 'matrix.png',
            mimeType: 'image/png',
            bytes: _samplePngBytes,
            sizeBytes: _samplePngBytes.length,
          ),
        ]);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: h.mlo),
              ChangeNotifierProvider.value(value: h.theme),
              ChangeNotifierProvider.value(value: h.layout),
              ChangeNotifierProvider.value(value: h.units),
              ChangeNotifierProvider.value(value: h.ratios),
              ChangeNotifierProvider.value(value: h.programs),
              ChangeNotifierProvider.value(value: h.templates),
              ChangeNotifierProvider.value(value: h.nlp),
              ChangeNotifierProvider.value(value: h.skills),
              ChangeNotifierProvider.value(value: h.calc),
              ChangeNotifierProvider.value(value: h.agent),
            ],
            child: MaterialApp(
              home: AiAgentScreen(attachmentPicker: fakePicker),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('MLO-Calc AI Agent'), findsOneWidget);
        expect(find.text('Import Loan Programs from Image'), findsOneWidget);

        // Attach image using toolbar button
        await tester.tap(find.byTooltip('Attach image or PDF'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();

        // Type prompt and send
        await tester.enterText(
          find.byType(TextField),
          'Create this loan program',
        );
        await tester.pump();
        await tester.tap(find.byTooltip('Send'));
        await tester.pump();
        await tester.runAsync(() async {
          for (var i = 0; i < 100 && h.agent.isRunning; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
          }
        });
        await tester.pumpAndSettle();

        expect(
          find.text('Created Portfolio Flex 30 from your attachment.'),
          findsOneWidget,
        );
        expect(
          find.textContaining('Created loan program "Portfolio Flex 30"'),
          findsOneWidget,
        );
        expect(
          h.programs.customPrograms.any((p) => p.name == 'Portfolio Flex 30'),
          isTrue,
        );

        // Tap Undo changes
        await tester.tap(find.text('Undo changes'));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();

        expect(
          h.programs.customPrograms.any((p) => p.name == 'Portfolio Flex 30'),
          isFalse,
        );
        expect(find.text('Changes reverted'), findsOneWidget);

        h.dispose();
      },
    );
  });
}
