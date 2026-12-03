import 'package:flutter/material.dart';
import 'package:loan_ranger/src/core/navigation/feature_catalog.dart';
import 'package:loan_ranger/src/features/arm/domain/services/arm_calculator_service.dart';
import 'package:loan_ranger/src/features/arm/domain/services/arm_preset_service.dart';
import 'package:loan_ranger/src/features/arm/presentation/screens/arm_wizard_screen.dart';
import 'package:loan_ranger/src/features/buydown/presentation/screens/buydown_screen.dart';
import 'package:loan_ranger/src/features/calculator/presentation/screens/calculator_layout_preview_screen.dart';
import 'package:loan_ranger/src/features/comparison/domain/models/comparison_data.dart';
import 'package:loan_ranger/src/features/comparison/presentation/screens/comparison_screen.dart';
import 'package:loan_ranger/src/features/help/presentation/screens/help_screen.dart';
import 'package:loan_ranger/src/features/income/presentation/screens/income_screen.dart';
import 'package:loan_ranger/src/features/loan_programs/domain/models/loan_program.dart';
import 'package:loan_ranger/src/features/loan_programs/presentation/widgets/loan_program_editor.dart';
import 'package:loan_ranger/src/features/options/presentation/screens/options_screen.dart';
import 'package:loan_ranger/src/features/refinance/presentation/screens/refinance_screen.dart';
import 'package:loan_ranger/src/features/rent_vs_buy/presentation/screens/rent_vs_buy_screen.dart';
import 'package:loan_ranger/src/features/second_lien/presentation/screens/second_lien_screen.dart';
import 'package:loan_ranger/src/features/settings/presentation/screens/settings_screen.dart';
import 'package:loan_ranger/src/features/share/domain/models/shared_calculator_link.dart';
import 'package:loan_ranger/src/features/workspace/presentation/screens/workspace_dashboard_screen.dart';

class AppRouter extends ChangeNotifier {
  AppRouter({
    required ArmCalculatorService armCalculatorService,
    required ArmPresetStorage armPresetStorage,
  }) : _catalog = const FeatureCatalog(),
       _armCalculatorService = armCalculatorService,
       _armPresetStorage = armPresetStorage;

  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  final FeatureCatalog _catalog;
  final ArmCalculatorService _armCalculatorService;
  final ArmPresetStorage _armPresetStorage;

  String _primaryFeatureId = FeatureCatalog.calculatorId;
  SharedCalculatorPayload? _pendingSharedPayload;
  double? _pendingAnalysisBalloonYears;
  double? lastAnalysisBalloonYears;

  String get primaryFeatureId => _primaryFeatureId;

  void setPendingSharedPayload(SharedCalculatorPayload? payload) {
    _pendingSharedPayload = payload;
  }

  SharedCalculatorPayload? consumePendingSharedPayload() {
    final payload = _pendingSharedPayload;
    _pendingSharedPayload = null;
    return payload;
  }

  void setPendingAnalysisBalloonYears(double? years) {
    _pendingAnalysisBalloonYears = years;
  }

  double? consumePendingAnalysisBalloonYears() {
    final years = _pendingAnalysisBalloonYears;
    _pendingAnalysisBalloonYears = null;
    return years;
  }

  Future<void> openSharedCalculator(SharedCalculatorPayload payload) async {
    if (payload.kind.isPrimaryTab) {
      selectPrimaryFeature(payload.kind.featureId);
      return;
    }

    final data = payload.hasData ? payload.data : null;
    switch (payload.kind) {
      case SharedCalculatorKind.buydown:
        await _push((_) => BuydownScreen(initialLinkData: data));
        break;
      case SharedCalculatorKind.refinance:
        await _push((_) => RefinanceScreen(initialLinkData: data));
        break;
      case SharedCalculatorKind.rentVsBuy:
        await _push((_) => RentVsBuyScreen(initialLinkData: data));
        break;
      case SharedCalculatorKind.secondLien:
        await _push((_) => SecondLienScreen(initialLinkData: data));
        break;
      case SharedCalculatorKind.income:
        await _push((_) => IncomeScreen(initialLinkData: data));
        break;
      case SharedCalculatorKind.options:
        await _push((_) => OptionsScreen(initialLinkData: data));
        break;
      case SharedCalculatorKind.arm:
        await _push(
          (_) => ArmWizardScreen(
            calculator: _armCalculatorService,
            presetStorage: _armPresetStorage,
            initialLinkData: data,
          ),
        );
        break;
      case SharedCalculatorKind.calculator:
      case SharedCalculatorKind.amortization:
      case SharedCalculatorKind.qualification:
      case SharedCalculatorKind.analysis:
        selectPrimaryFeature(payload.kind.featureId);
        break;
    }
  }

  int get primaryFeatureIndex {
    final index = FeatureCatalog.primaryFeatures.indexWhere(
      (entry) => entry.id == _primaryFeatureId,
    );
    return index < 0 ? 0 : index;
  }

  void selectPrimaryFeature(String featureId) {
    if (_primaryFeatureId == featureId) return;
    _primaryFeatureId = featureId;
    notifyListeners();
  }

  Future<void> openFeatureById(String featureId) async {
    final primaryIndex = FeatureCatalog.primaryFeatures.indexWhere(
      (entry) => entry.id == featureId,
    );
    if (primaryIndex != -1) {
      selectPrimaryFeature(featureId);
      return;
    }

    final feature = _catalog.byId(featureId);
    if (feature == null) return;
    await _push(feature.builder);
  }

  Future<String?> openWorkspaceDashboard() {
    return _push<String>((_) => const WorkspaceDashboardScreen());
  }

  Future<void> openSettings() {
    return _push((_) => const SettingsScreen());
  }

  Future<void> openHelp({int initialTabIndex = 0}) {
    return _push((_) => HelpScreen(initialTabIndex: initialTabIndex));
  }

  Future<void> openCalculatorLayoutPreview() {
    return _push((_) => const CalculatorLayoutPreviewScreen());
  }

  Future<void> openArmWizard() {
    return _push(
      (_) => ArmWizardScreen(
        calculator: _armCalculatorService,
        presetStorage: _armPresetStorage,
      ),
    );
  }

  Future<void> openLoanPrograms() {
    return openFeatureById(FeatureCatalog.loanProgramsId);
  }

  Future<void> openAiAgent() {
    return openFeatureById(FeatureCatalog.aiAgentId);
  }

  Future<void> openRentVsBuy() {
    return openFeatureById(FeatureCatalog.rentVsBuyId);
  }

  Future<void> openComparison(ComparisonData data) {
    return _push((_) => ComparisonScreen(data: data));
  }

  Future<void> openLoanProgramEditor({LoanProgram? program}) {
    return _push((_) => LoanProgramEditor(program: program));
  }

  Future<T?> _push<T>(WidgetBuilder builder) {
    final navigator = navigatorKey.currentState;
    if (navigator == null) {
      return Future<T?>.value();
    }
    return navigator.push<T>(MaterialPageRoute(builder: builder));
  }
}
