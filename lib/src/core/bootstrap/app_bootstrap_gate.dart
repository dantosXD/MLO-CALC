import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../features/calculator/application/providers/calculator_provider.dart';
import '../../features/calculator/application/providers/layout_preference_provider.dart';
import '../../features/loan_programs/application/providers/loan_programs_provider.dart';
import '../../features/nlp/application/providers/ai_agent_provider.dart';
import '../../features/nlp/application/providers/ai_skills_provider.dart';
import '../../features/nlp/application/providers/nlp_settings_provider.dart';
import '../../features/qualification/application/providers/qualifying_ratios_provider.dart';
import '../../features/settings/domain/providers/mlo_profile_provider.dart';
import '../../features/share/application/providers/share_templates_provider.dart';
import '../../features/share/domain/models/shared_calculator_link.dart';
import '../../features/share/domain/services/calculator_link_codec.dart';
import '../../features/updater/application/providers/update_notifier.dart';
import '../../features/updater/presentation/widgets/update_dialog.dart';
import '../navigation/app_router.dart';
import '../services/analytics_service.dart';
import '../services/connectivity_service.dart';
import '../theme/theme_provider.dart';
import '../utils/unit_conversion.dart';

class AppBootstrapGate extends StatefulWidget {
  const AppBootstrapGate({
    super.key,
    required this.child,
    this.initialUri,
    this.runInTests = false,
  });

  final Widget child;
  final Uri? initialUri;
  final bool runInTests;

  @override
  State<AppBootstrapGate> createState() => _AppBootstrapGateState();
}

class _AppBootstrapGateState extends State<AppBootstrapGate> {
  Future<void>? _bootstrapFuture;

  bool get _isTestEnvironment {
    return WidgetsBinding.instance.runtimeType.toString().contains('Test');
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bootstrapFuture ??= _bootstrap();
  }

  Future<void> _bootstrap() async {
    try {
      final connectivity = context.read<ConnectivityService>();
      final analytics = context.read<AnalyticsService>();
      final calculator = context.read<CalculatorProvider>();
      final layout = context.read<LayoutPreferenceProvider>();
      final units = context.read<UnitConversionProvider>();
      final ratios = context.read<QualifyingRatiosProvider>();
      final programs = context.read<LoanProgramsProvider>();
      final templates = context.read<ShareTemplatesProvider>();
      final nlp = context.read<NlpSettingsProvider>();
      final skills = context.read<AiSkillsProvider>();
      final agent = Provider.of<AiAgentProvider?>(context, listen: false);
      final mloProfile = context.read<MloProfileProvider>();
      final theme = context.read<ThemeProvider>();
      final updater = context.read<UpdateNotifier>();
      final router = Provider.of<AppRouter?>(context, listen: false);
      final sharedPayload = CalculatorLinkCodec.parseUri(
        widget.initialUri ?? (kIsWeb ? Uri.base : null),
      );

      await connectivity.initialize();
      await analytics.initialize();
      await Future.wait([
        calculator.initialize(),
        layout.load(),
        units.load(),
        ratios.load(),
        programs.load(),
        templates.load(),
        nlp.load(),
        skills.load(),
        if (agent != null) agent.load(),
        mloProfile.load(),
        theme.load(),
      ]);

      if (!kIsWeb && !widget.runInTests) {
        unawaited(_checkAndShowUpdate(updater));
      }

      if (sharedPayload != null && sharedPayload.kind.isPrimaryTab) {
        if (sharedPayload.hasData) {
          final setup = sharedPayload.mainSetup;
          calculator.applySharedSetup(setup);
          if (setup.layout != null) {
            await layout.setLayout(setup.layout!);
          }
          if (setup.escrowUnits != null) {
            await setup.escrowUnits!.save();
          }
          if (setup.qualRatio1 != null) {
            await ratios.selectRatio(setup.qualRatio1!);
          }
          if (sharedPayload.kind == SharedCalculatorKind.analysis &&
              setup.balloonYears != null) {
            router?.setPendingAnalysisBalloonYears(setup.balloonYears);
          }
          if (sharedPayload.kind == SharedCalculatorKind.amortization &&
              calculator.loanAmount != null &&
              calculator.interestRate != null &&
              calculator.termYears != null) {
            unawaited(calculator.generateAmortizationSchedule());
          }
        }
        router?.selectPrimaryFeature(sharedPayload.kind.featureId);
        router?.setPendingSharedPayload(sharedPayload);
      } else {
        // Sync selected qualifying ratio (preserving custom ratio overrides)
        if (ratios.selectedRatio != null) {
          calculator.setQualRatio1(ratios.selectedRatio!);
        }

        // Apply MLO-defined defaults to fields with no prior session value
        calculator.applyDefaultsIfEmpty(
          interestRate: mloProfile.defaultInterestRate,
          termYears: mloProfile.defaultTermYears,
          downPaymentPct: mloProfile.defaultDownPaymentPct,
          propertyTaxRate: mloProfile.defaultPropertyTaxRate,
          insuranceRate: mloProfile.defaultInsuranceRate,
        );

        if (sharedPayload != null) {
          router?.setPendingSharedPayload(sharedPayload);
        }
      }
    } catch (e) {
      debugPrint('AppBootstrapGate._bootstrap error: $e');
    }
  }

  Future<void> _checkAndShowUpdate(UpdateNotifier updater) async {
    await updater.checkForUpdate();
    if (!mounted) return;
    await UpdateDialog.showIfNeeded(context);
  }

  @override
  Widget build(BuildContext context) {
    if (_isTestEnvironment && !widget.runInTests) {
      return widget.child;
    }

    final future = _bootstrapFuture;
    if (future == null) {
      return const SizedBox.shrink();
    }

    return FutureBuilder<void>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return widget.child;
      },
    );
  }
}
