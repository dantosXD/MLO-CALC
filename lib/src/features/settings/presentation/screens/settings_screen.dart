import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:loan_ranger/src/core/di/service_locator.dart';
import 'package:loan_ranger/src/core/persistence/preference_store.dart';
import 'package:loan_ranger/src/core/theme/theme_provider.dart';
import 'package:loan_ranger/src/core/utils/unit_conversion.dart';
import 'package:loan_ranger/src/features/arm/domain/services/arm_preset_service.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/calculator_provider.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/layout_preference_provider.dart';
import 'package:loan_ranger/src/features/help/presentation/screens/help_screen.dart';
import 'package:loan_ranger/src/features/loan_programs/application/providers/loan_programs_provider.dart';
import 'package:loan_ranger/src/features/nlp/application/providers/ai_skills_provider.dart';
import 'package:loan_ranger/src/features/nlp/application/providers/nlp_settings_provider.dart';
import 'package:loan_ranger/src/features/nlp/domain/models/ai_model_config.dart';
import 'package:loan_ranger/src/features/nlp/presentation/screens/ai_agent_screen.dart';
import 'package:loan_ranger/src/features/nlp/presentation/screens/ai_studio_screen.dart';
import 'package:loan_ranger/src/features/qualification/application/providers/qualifying_ratios_provider.dart';
import 'package:loan_ranger/src/features/settings/domain/providers/mlo_profile_provider.dart';
import 'package:loan_ranger/src/features/settings/domain/services/app_backup_service.dart';
import 'package:loan_ranger/src/features/settings/presentation/dialogs/backup_dialogs.dart';
import 'package:loan_ranger/src/features/share/application/providers/share_templates_provider.dart';
import 'package:loan_ranger/src/features/updater/application/providers/update_notifier.dart';
import 'package:loan_ranger/src/features/updater/presentation/widgets/update_dialog.dart';
import 'package:provider/provider.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          const _MloProfileSection(),
          const Divider(height: 32),
          const _DisclaimerSection(),
          const Divider(height: 32),
          const _CalculatorDefaultsSection(),
          const Divider(height: 32),
          const _AppearanceSection(),
          const Divider(height: 32),
          const _CalculatorLayoutSection(),
          const Divider(height: 32),
          const _AiVoiceSection(),
          const Divider(height: 32),
          const _BackupExportImportSection(),
          const Divider(height: 32),
          const _HelpSupportSection(),
          const Divider(height: 32),
          const _UpdateSection(),
          if (kDebugMode) ...[const Divider(height: 32), const _DevSection()],
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

// ─── Section header ────────────────────────────────────────────────────────

/// Returns an error message for a malformed NMLS# / email, or null if both are
/// blank or well-formed. Profile values are printed on shared quotes.
@visibleForTesting
String? validateMloProfile({required String nmls, required String email}) {
  final n = nmls.trim();
  final e = email.trim();
  if (n.isNotEmpty && !RegExp(r'^\d{1,10}$').hasMatch(n)) {
    return 'NMLS # must be digits only';
  }
  if (e.isNotEmpty && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e)) {
    return 'Enter a valid email address';
  }
  return null;
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title, {this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}

// ─── MLO Profile ───────────────────────────────────────────────────────────

class _MloProfileSection extends StatefulWidget {
  const _MloProfileSection();

  @override
  State<_MloProfileSection> createState() => _MloProfileSectionState();
}

class _MloProfileSectionState extends State<_MloProfileSection> {
  final _nameCtrl = TextEditingController();
  final _nmlsCtrl = TextEditingController();
  final _companyCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _applyCtrl = TextEditingController();
  final _logoUrlCtrl = TextEditingController();
  bool _dirty = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final p = context.watch<MloProfileProvider>();
    if (_dirty) return;
    _nameCtrl.text = p.mloName;
    _nmlsCtrl.text = p.mloNmls;
    _companyCtrl.text = p.mloCompany;
    _phoneCtrl.text = p.mloPhone;
    _emailCtrl.text = p.mloEmail;
    _applyCtrl.text = p.applyUrl;
    _logoUrlCtrl.text = p.logoUrl;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _nmlsCtrl.dispose();
    _companyCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _applyCtrl.dispose();
    _logoUrlCtrl.dispose();
    super.dispose();
  }

  void _markDirty() {
    if (!_dirty) setState(() => _dirty = true);
  }

  Future<void> _save() async {
    final error = validateMloProfile(
      nmls: _nmlsCtrl.text,
      email: _emailCtrl.text,
    );
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
        ),
      );
      return;
    }
    await context.read<MloProfileProvider>().saveProfile(
      name: _nameCtrl.text.trim(),
      nmls: _nmlsCtrl.text.trim(),
      company: _companyCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
    );
    if (!mounted) return;
    await context.read<MloProfileProvider>().saveBranding(
      applyUrl: _applyCtrl.text.trim(),
      logoUrl: _logoUrlCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() => _dirty = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Profile saved'),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 2),
      ),
    );
  }

  Future<void> _fetchLogo() async {
    final p = context.read<MloProfileProvider>();
    await p.saveBranding(
      applyUrl: _applyCtrl.text.trim(),
      logoUrl: _logoUrlCtrl.text.trim(),
    );
    final ok = await p.refreshLogo();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Logo updated'
              : 'Could not fetch logo (check the URL; max 500 KB)',
        ),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(
          'MLO Profile',
          subtitle:
              'Your info appears on shared quotes. NMLS# is required by federal law.',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            children: [
              _SettingsTextField(
                controller: _nameCtrl,
                label: 'Full Name',
                hint: 'Jane Smith',
                icon: Icons.person_outline,
                onChanged: (_) => _markDirty(),
              ),
              const SizedBox(height: 10),
              _SettingsTextField(
                controller: _nmlsCtrl,
                label: 'NMLS #',
                hint: '1234567',
                icon: Icons.badge_outlined,
                keyboardType: TextInputType.number,
                onChanged: (_) => _markDirty(),
              ),
              const SizedBox(height: 10),
              _SettingsTextField(
                controller: _companyCtrl,
                label: 'Company / Brokerage',
                hint: 'Acme Mortgage Co.',
                icon: Icons.business_outlined,
                onChanged: (_) => _markDirty(),
              ),
              const SizedBox(height: 10),
              _SettingsTextField(
                controller: _phoneCtrl,
                label: 'Phone',
                hint: '(555) 555-5555',
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
                onChanged: (_) => _markDirty(),
              ),
              const SizedBox(height: 10),
              _SettingsTextField(
                controller: _emailCtrl,
                label: 'Email',
                hint: 'jane@acmemortgage.com',
                icon: Icons.email_outlined,
                keyboardType: TextInputType.emailAddress,
                onChanged: (_) => _markDirty(),
              ),
              const SizedBox(height: 10),
              _SettingsTextField(
                controller: _applyCtrl,
                label: 'Apply link',
                hint: 'https://apply.acmemortgage.com',
                icon: Icons.link,
                keyboardType: TextInputType.url,
                onChanged: (_) => _markDirty(),
              ),
              const SizedBox(height: 10),
              _SettingsTextField(
                controller: _logoUrlCtrl,
                label: 'Logo URL',
                hint: 'https://acmemortgage.com/logo.png',
                icon: Icons.image_outlined,
                keyboardType: TextInputType.url,
                onChanged: (_) => _markDirty(),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: _fetchLogo,
                  icon: const Icon(Icons.download_outlined),
                  label: const Text('Fetch logo'),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _dirty ? _save : null,
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('Save Profile'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─── Disclaimer ────────────────────────────────────────────────────────────

class _DisclaimerSection extends StatefulWidget {
  const _DisclaimerSection();

  @override
  State<_DisclaimerSection> createState() => _DisclaimerSectionState();
}

class _DisclaimerSectionState extends State<_DisclaimerSection> {
  final _ctrl = TextEditingController();
  bool _dirty = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final p = context.watch<MloProfileProvider>();
    if (_dirty) return;
    _ctrl.text = p.disclaimerText;
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await context.read<MloProfileProvider>().saveDisclaimer(_ctrl.text.trim());
    if (!mounted) return;
    setState(() => _dirty = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Disclaimer saved'),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(
          'Disclaimer Text',
          subtitle:
              'Appended to every shared quote. Customize for your state/company requirements.',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            children: [
              TextField(
                controller: _ctrl,
                maxLines: 5,
                maxLength: 600,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                  labelText: 'Disclaimer',
                ),
                onChanged: (_) {
                  if (!_dirty) setState(() => _dirty = true);
                },
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _dirty ? _save : null,
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('Save Disclaimer'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─── Calculator Defaults ───────────────────────────────────────────────────

class _CalculatorDefaultsSection extends StatefulWidget {
  const _CalculatorDefaultsSection();

  @override
  State<_CalculatorDefaultsSection> createState() =>
      _CalculatorDefaultsSectionState();
}

class _CalculatorDefaultsSectionState
    extends State<_CalculatorDefaultsSection> {
  final _rateCtrl = TextEditingController();
  final _termCtrl = TextEditingController();
  final _downCtrl = TextEditingController();
  final _taxCtrl = TextEditingController();
  final _insCtrl = TextEditingController();
  bool _dirty = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final p = context.watch<MloProfileProvider>();
    if (_dirty) return;
    _rateCtrl.text = p.defaultInterestRate?.toString() ?? '';
    _termCtrl.text = p.defaultTermYears?.toString() ?? '';
    _downCtrl.text = p.defaultDownPaymentPct?.toString() ?? '';
    _taxCtrl.text = p.defaultPropertyTaxRate?.toString() ?? '';
    _insCtrl.text = p.defaultInsuranceRate?.toString() ?? '';
  }

  @override
  void dispose() {
    _rateCtrl.dispose();
    _termCtrl.dispose();
    _downCtrl.dispose();
    _taxCtrl.dispose();
    _insCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    double? parseOptional(String text) {
      final t = text.trim();
      if (t.isEmpty) return null;
      return double.tryParse(t) ?? double.nan;
    }

    final rate = parseOptional(_rateCtrl.text);
    final term = parseOptional(_termCtrl.text);
    final down = parseOptional(_downCtrl.text);
    final tax = parseOptional(_taxCtrl.text);
    final ins = parseOptional(_insCtrl.text);

    String? validationError;
    if (rate != null && (rate.isNaN || rate < 0 || rate > 100)) {
      validationError = 'Default interest rate must be between 0% and 100%.';
    } else if (term != null && (term.isNaN || term <= 0 || term > 50)) {
      validationError = 'Default term must be between 1 and 50 years.';
    } else if (down != null && (down.isNaN || down < 0 || down > 100)) {
      validationError = 'Default down payment must be between 0% and 100%.';
    } else if (tax != null && (tax.isNaN || tax < 0 || tax > 25)) {
      validationError = 'Default property tax rate must be between 0% and 25%.';
    } else if (ins != null && (ins.isNaN || ins < 0 || ins > 25)) {
      validationError = 'Default insurance rate must be between 0% and 25%.';
    }

    if (validationError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(validationError),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final calculator = Provider.of<CalculatorProvider?>(context, listen: false);
    await context.read<MloProfileProvider>().saveCalculatorDefaults(
      interestRate: rate,
      termYears: term,
      downPaymentPct: down,
      propertyTaxRate: tax,
      insuranceRate: ins,
    );
    calculator?.updateEscrowDefaults(propertyTaxRate: tax, insuranceRate: ins);
    if (!mounted) return;
    setState(() => _dirty = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Defaults saved — escrow rates updated for price edits'),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(
          'Calculator Defaults',
          subtitle:
              'Pre-fill these values when the calculator has no prior session.',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _SettingsTextField(
                      controller: _rateCtrl,
                      label: 'Interest Rate %',
                      hint: '6.875',
                      icon: Icons.percent,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => _markDirty(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _SettingsTextField(
                      controller: _termCtrl,
                      label: 'Term (years)',
                      hint: '30',
                      icon: Icons.calendar_today_outlined,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => _markDirty(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _SettingsTextField(
                      controller: _downCtrl,
                      label: 'Down Payment %',
                      hint: '20',
                      icon: Icons.arrow_downward,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => _markDirty(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _SettingsTextField(
                      controller: _taxCtrl,
                      label: 'Prop. Tax Rate %',
                      hint: '1.2',
                      icon: Icons.account_balance_outlined,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => _markDirty(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _SettingsTextField(
                      controller: _insCtrl,
                      label: 'Insurance Rate %',
                      hint: '0.5',
                      icon: Icons.shield_outlined,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => _markDirty(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(child: SizedBox()),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _dirty ? _save : null,
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('Save Defaults'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _markDirty() {
    if (!_dirty) setState(() => _dirty = true);
  }
}

// ─── Appearance ────────────────────────────────────────────────────────────

class _AppearanceSection extends StatelessWidget {
  const _AppearanceSection();

  static const _accentOptions = [
    (label: 'Teal', value: 0xFF0891B2),
    (label: 'Navy', value: 0xFF1A365D),
    (label: 'Indigo', value: 0xFF4F46E5),
    (label: 'Violet', value: 0xFF7C3AED),
    (label: 'Emerald', value: 0xFF059669),
    (label: 'Amber', value: 0xFFD97706),
    (label: 'Rose', value: 0xFFE11D48),
    (label: 'Slate', value: 0xFF475569),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final mlo = context.watch<MloProfileProvider>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader('Appearance'),
        SwitchListTile(
          title: const Text('Dark Mode'),
          secondary: Icon(
            theme.themeMode == ThemeMode.dark
                ? Icons.dark_mode
                : Icons.light_mode_outlined,
          ),
          value: theme.themeMode == ThemeMode.dark,
          onChanged: (_) => theme.toggleTheme(),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Accent Color',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: _accentOptions.map((opt) {
                  final selected = mlo.accentColorValue == opt.value;
                  return Tooltip(
                    message: opt.label,
                    child: InkWell(
                      onTap: () => context
                          .read<MloProfileProvider>()
                          .setAccentColor(opt.value),
                      borderRadius: BorderRadius.circular(24),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Color(opt.value),
                          shape: BoxShape.circle,
                          border: selected
                              ? Border.all(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurface,
                                  width: 3,
                                )
                              : null,
                          boxShadow: selected
                              ? [
                                  BoxShadow(
                                    color: Color(
                                      opt.value,
                                    ).withValues(alpha: 0.5),
                                    blurRadius: 8,
                                  ),
                                ]
                              : null,
                        ),
                        child: selected
                            ? const Icon(
                                Icons.check,
                                color: Colors.white,
                                size: 18,
                              )
                            : null,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─── Calculator Layout ─────────────────────────────────────────────────────

class _CalculatorLayoutSection extends StatelessWidget {
  const _CalculatorLayoutSection();

  @override
  Widget build(BuildContext context) {
    final pref = context.watch<LayoutPreferenceProvider>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(
          'Calculator Layout',
          subtitle:
              'Classic is the original button-based layout. '
              'Modern uses a form-based input.',
        ),
        // ignore: deprecated_member_use
        RadioListTile<CalculatorLayout>(
          title: const Text('Classic'),
          subtitle: const Text('Familiar calculator button pad'),
          value: CalculatorLayout.classic,
          // ignore: deprecated_member_use
          groupValue: pref.layout,
          // ignore: deprecated_member_use
          onChanged: (v) => pref.setLayout(v!),
        ),
        // ignore: deprecated_member_use
        RadioListTile<CalculatorLayout>(
          title: const Text('Modern'),
          subtitle: const Text('Form-based with labeled fields'),
          value: CalculatorLayout.modern,
          // ignore: deprecated_member_use
          groupValue: pref.layout,
          // ignore: deprecated_member_use
          onChanged: (v) => pref.setLayout(v!),
        ),
      ],
    );
  }
}

// ─── AI / Voice ────────────────────────────────────────────────────────────

class _AiVoiceSection extends StatelessWidget {
  const _AiVoiceSection();

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<NlpSettingsProvider>();
    final skillsProvider = Provider.of<AiSkillsProvider?>(
      context,
      listen: true,
    );
    final hasKey = settings.hasKey;
    final config = settings.modelConfig;
    final currentModel = AiModelCatalog.describe(
      config.modelId,
      settings.availableModels,
    );
    final totalSkills = skillsProvider?.allSkills.length ?? 6;
    final pinnedSkills = skillsProvider?.pinnedSkills.length ?? 3;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(
          'Gemini AI & Agent Skills',
          subtitle:
              'Configure models, reasoning features, and reusable MLO agent skills. Standard math and local parsing work 100% offline.',
        ),
        ListTile(
          leading: Icon(
            hasKey ? Icons.auto_awesome : Icons.key_outlined,
            color: hasKey ? Theme.of(context).colorScheme.primary : null,
          ),
          title: const Text('Gemini API Key'),
          subtitle: hasKey
              ? const Text(
                  'Configured & Active',
                  style: TextStyle(color: Colors.green),
                )
              : const Text('Not set (using offline calculation engine)'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _showApiKeySheet(context),
        ),
        ListTile(
          leading: const Icon(Icons.smart_toy_outlined),
          title: const Text('AI Model'),
          subtitle: Text('${currentModel.displayName} (${currentModel.id})'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _showModelPickerSheet(context),
        ),
        ListTile(
          leading: const Icon(Icons.auto_awesome_outlined),
          title: const Text('AI Agent Chat'),
          subtitle: const Text(
            'Upload rate-sheet images or chat to configure programs, templates, skills & settings',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const AiAgentScreen())),
        ),
        ListTile(
          leading: const Icon(Icons.psychology_alt_outlined),
          title: const Text('AI Studio & Agent Skills'),
          subtitle: Text(
            '$totalSkills skills ready ($pinnedSkills pinned) • Prompt Lab',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const AiStudioScreen())),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Reasoning / Thinking Budget',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: AiThinkingLevel.values.map((level) {
                  return ChoiceChip(
                    label: Text(level.label),
                    selected: config.thinkingLevel == level,
                    onSelected: (_) => settings.updateModelConfig(
                      config.copyWith(thinkingLevel: level),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.travel_explore),
          title: const Text('Google Search Grounding'),
          subtitle: const Text(
            'Allow live web search citations in general AI skills and prompts',
          ),
          value: config.enableGoogleSearch,
          onChanged: (value) => settings.updateModelConfig(
            config.copyWith(enableGoogleSearch: value),
          ),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.data_object),
          title: const Text('Structured JSON Mode'),
          subtitle: const Text(
            'Enforce strict JSON schema for calculator parameter extraction',
          ),
          value: config.enableStructuredJson,
          onChanged: (value) => settings.updateModelConfig(
            config.copyWith(enableStructuredJson: value),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Creativity (Temperature)',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    config.temperature.toStringAsFixed(1),
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ],
              ),
              Slider(
                min: 0.0,
                max: 1.5,
                divisions: 15,
                value: config.temperature.clamp(0.0, 1.5),
                onChanged: (value) => settings.updateModelConfig(
                  config.copyWith(
                    temperature: double.parse(value.toStringAsFixed(1)),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Max Output Tokens',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [512, 1024, 2048, 4096].map((tokens) {
                  return ChoiceChip(
                    label: Text('$tokens'),
                    selected: config.maxOutputTokens == tokens,
                    onSelected: (_) => settings.updateModelConfig(
                      config.copyWith(maxOutputTokens: tokens),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        ListTile(
          leading: const Icon(Icons.edit_note_outlined),
          title: const Text('Global System Prompt'),
          subtitle: Text(
            config.globalSystemPrompt.trim().isEmpty
                ? 'Not set (default MLO persona)'
                : config.globalSystemPrompt.trim(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _editGlobalPrompt(context, settings),
        ),
        ListTile(
          leading: const Icon(Icons.hub_outlined),
          title: const Text('AG-UI Server Endpoint (Optional)'),
          subtitle: Text(
            config.agUiEndpointUrl.trim().isEmpty
                ? 'Built-in Gemini AG-UI Runtime'
                : config.agUiEndpointUrl.trim(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _editAgUiEndpoint(context, settings),
        ),
        ExpansionTile(
          leading: const Icon(Icons.toggle_on_outlined),
          title: const Text('Enabled AI Features'),
          subtitle: const Text(
            'Toggle online AI per mortgage assistant workflow',
          ),
          children: [
            SwitchListTile(
              title: const Text('AG-UI Live Event Streaming'),
              value: config.enableAgUiStreaming,
              onChanged: (v) => settings.updateModelConfig(
                config.copyWith(enableAgUiStreaming: v),
              ),
            ),
            SwitchListTile(
              title: const Text('A2UI Interactive Surfaces'),
              value: config.enableA2UiSurfaces,
              onChanged: (v) => settings.updateModelConfig(
                config.copyWith(enableA2UiSurfaces: v),
              ),
            ),
            SwitchListTile(
              title: const Text('Voice & Natural Language Input'),
              value: config.enableVoiceNlp,
              onChanged: (v) => settings.updateModelConfig(
                config.copyWith(enableVoiceNlp: v),
              ),
            ),
            SwitchListTile(
              title: const Text('Client Quote Pitches'),
              value: config.enableClientPitch,
              onChanged: (v) => settings.updateModelConfig(
                config.copyWith(enableClientPitch: v),
              ),
            ),
            SwitchListTile(
              title: const Text('DTI Underwriting Advice'),
              value: config.enableDtiAdvice,
              onChanged: (v) => settings.updateModelConfig(
                config.copyWith(enableDtiAdvice: v),
              ),
            ),
            SwitchListTile(
              title: const Text('Points Break-Even Advice'),
              value: config.enablePointsAdvice,
              onChanged: (v) => settings.updateModelConfig(
                config.copyWith(enablePointsAdvice: v),
              ),
            ),
            SwitchListTile(
              title: const Text('Payoff Milestones'),
              value: config.enablePayoffMilestones,
              onChanged: (v) => settings.updateModelConfig(
                config.copyWith(enablePayoffMilestones: v),
              ),
            ),
            SwitchListTile(
              title: const Text('Rent vs Buy Memo'),
              value: config.enableRentVsBuyMemo,
              onChanged: (v) => settings.updateModelConfig(
                config.copyWith(enableRentVsBuyMemo: v),
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () async {
                await settings.resetModelConfig();
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('AI model & feature settings reset'),
                  ),
                );
              },
              icon: const Icon(Icons.restart_alt, size: 18),
              label: const Text('Reset AI Defaults'),
            ),
          ),
        ),
      ],
    );
  }

  void _showApiKeySheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => const _ApiKeySheet(),
    );
  }

  void _showModelPickerSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => const _AiModelPickerSheet(),
    );
  }

  Future<void> _editGlobalPrompt(
    BuildContext context,
    NlpSettingsProvider settings,
  ) async {
    final controller = TextEditingController(
      text: settings.modelConfig.globalSystemPrompt,
    );
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Global System Prompt'),
        content: TextField(
          controller: controller,
          maxLines: 5,
          decoration: const InputDecoration(
            hintText:
                'e.g. Always keep borrower quotes concise, warm, and NMLS-compliant.',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(''),
            child: const Text('Clear'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (saved == null) return;
    await settings.updateModelConfig(
      settings.modelConfig.copyWith(globalSystemPrompt: saved),
    );
  }

  Future<void> _editAgUiEndpoint(
    BuildContext context,
    NlpSettingsProvider settings,
  ) async {
    final controller = TextEditingController(
      text: settings.modelConfig.agUiEndpointUrl,
    );
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('AG-UI Server Endpoint'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
            hintText:
                'https://agent.example.com/ag-ui (leave blank for built-in)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(''),
            child: const Text('Use Built-In'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (saved == null) return;
    if (saved.isNotEmpty) {
      final parsed = Uri.tryParse(saved);
      if (parsed == null ||
          (!parsed.isScheme('http') && !parsed.isScheme('https')) ||
          parsed.host.isEmpty) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Enter a valid http:// or https:// endpoint URL.'),
          ),
        );
        return;
      }
    }
    await settings.updateModelConfig(
      settings.modelConfig.copyWith(agUiEndpointUrl: saved),
    );
  }
}

class _AiModelPickerSheet extends StatefulWidget {
  const _AiModelPickerSheet();

  @override
  State<_AiModelPickerSheet> createState() => _AiModelPickerSheetState();
}

class _AiModelPickerSheetState extends State<_AiModelPickerSheet> {
  final TextEditingController _customController = TextEditingController();

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<NlpSettingsProvider>();
    final models = settings.availableModels;
    final activeId = settings.modelConfig.modelId;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Select Gemini Model',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: settings.isFetchingModels
                        ? null
                        : () => settings.refreshAvailableModels(),
                    icon: settings.isFetchingModels
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh, size: 18),
                    label: const Text('Fetch Models'),
                  ),
                ],
              ),
              if (settings.modelFetchError != null) ...[
                const SizedBox(height: 6),
                Text(
                  settings.modelFetchError!,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              for (final model in models)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    model.id == activeId
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    color: model.id == activeId
                        ? Theme.of(context).colorScheme.primary
                        : null,
                  ),
                  title: Text(model.displayName),
                  subtitle: Text(
                    [
                      model.id,
                      if (model.supportsThinking) 'Thinking',
                      if (model.supportsSearchGrounding) 'Search',
                    ].join(' • '),
                  ),
                  onTap: () async {
                    final nav = Navigator.of(context);
                    await settings.updateModelConfig(
                      settings.modelConfig.copyWith(modelId: model.id),
                    );
                    if (!mounted) return;
                    nav.pop();
                  },
                ),
              const Divider(height: 20),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _customController,
                      decoration: const InputDecoration(
                        labelText: 'Custom Model ID',
                        hintText: 'e.g. gemini-2.5-pro-preview',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () async {
                      final customId = _customController.text.trim();
                      if (customId.isEmpty) return;
                      final nav = Navigator.of(context);
                      await settings.updateModelConfig(
                        settings.modelConfig.copyWith(modelId: customId),
                      );
                      if (!mounted) return;
                      nav.pop();
                    },
                    child: const Text('Use'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ApiKeySheet extends StatefulWidget {
  const _ApiKeySheet();

  @override
  State<_ApiKeySheet> createState() => _ApiKeySheetState();
}

class _ApiKeySheetState extends State<_ApiKeySheet> {
  late final TextEditingController _controller;
  bool _testing = false;
  String? _testResult;
  bool _testSuccess = false;

  @override
  void initState() {
    super.initState();
    final settings = context.read<NlpSettingsProvider>();
    _controller = TextEditingController(text: settings.apiKey ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _testKey() async {
    final key = _controller.text.trim();
    if (key.isEmpty) {
      setState(() {
        _testResult = 'Please enter an API key first.';
        _testSuccess = false;
      });
      return;
    }

    setState(() {
      _testing = true;
      _testResult = null;
    });

    try {
      final nlpSettings = context.read<NlpSettingsProvider>();
      final ok = await nlpSettings.calculatorService.testApiKey(
        key,
        modelId: nlpSettings.modelConfig.modelId,
      );
      if (!mounted) return;
      setState(() {
        _testSuccess = ok;
        _testResult = ok
            ? 'Key verified successfully! Gemini is active.'
            : 'Could not authenticate. Check key or permissions.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _testSuccess = false;
        _testResult = 'Validation failed: $e';
      });
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.read<NlpSettingsProvider>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 8,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.auto_awesome,
                color: Theme.of(context).colorScheme.primary,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                'Gemini API Key',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'An API key enables advanced conversational queries, client pitches, and underwriting insights. Free keys are available from Google AI Studio.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            decoration: const InputDecoration(
              labelText: 'API Key',
              hintText: 'AIzaSy...',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.password),
            ),
            autofocus: true,
            obscureText: true,
            onChanged: (_) {
              if (_testResult != null) {
                setState(() => _testResult = null);
              }
            },
          ),
          if (_testResult != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  _testSuccess ? Icons.check_circle : Icons.error_outline,
                  color: _testSuccess ? Colors.green : Colors.red,
                  size: 16,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _testResult!,
                    style: TextStyle(
                      fontSize: 12,
                      color: _testSuccess
                          ? Colors.green.shade800
                          : Colors.red.shade800,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: _testing ? null : _testKey,
                icon: _testing
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.network_check, size: 16),
                label: Text(_testing ? 'Testing...' : 'Test Key'),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    onPressed: () async {
                      _controller.clear();
                      await settings.setApiKey(null);
                      navigator.pop();
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text(
                            'API key removed. Running in offline mode.',
                          ),
                        ),
                      );
                    },
                    child: const Text('Clear'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: () async {
                      final key = _controller.text.trim();
                      await settings.setApiKey(key.isEmpty ? null : key);
                      navigator.pop();
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            key.isEmpty
                                ? 'Key cleared'
                                : 'API key saved securely',
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('Save'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Saved locally using hardware-backed secure storage.',
            style: TextStyle(
              fontSize: 11,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

// ─── Shared text field widget ──────────────────────────────────────────────

class _SettingsTextField extends StatelessWidget {
  const _SettingsTextField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    this.keyboardType,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon),
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 14,
        ),
      ),
    );
  }
}

// ─── Developer (debug only) ────────────────────────────────────────────────

class _DevSection extends StatefulWidget {
  const _DevSection();

  @override
  State<_DevSection> createState() => _DevSectionState();
}

class _DevSectionState extends State<_DevSection> {
  bool _seeded = false;

  @override
  Widget build(BuildContext context) {
    final calc = context.read<CalculatorProvider>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(
          'Developer',
          subtitle: 'Debug-only tools — not visible in production builds',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.dataset_outlined),
                title: const Text('Seed test history data'),
                subtitle: const Text(
                  'Replaces calculation history with 25 realistic entries'
                  ' spanning the past 90 days.',
                ),
                trailing: _seeded
                    ? const Icon(Icons.check_circle, color: Colors.green)
                    : null,
                onTap: () {
                  calc.seedDevData();
                  setState(() => _seeded = true);
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─── Backup, Export & Import ───────────────────────────────────────────────

class _BackupExportImportSection extends StatelessWidget {
  const _BackupExportImportSection();

  AppBackupService _buildService(BuildContext context) {
    return AppBackupService(
      mloProfile: context.read<MloProfileProvider>(),
      theme: context.read<ThemeProvider>(),
      layout: context.read<LayoutPreferenceProvider>(),
      units: context.read<UnitConversionProvider>(),
      ratios: context.read<QualifyingRatiosProvider>(),
      loanPrograms: context.read<LoanProgramsProvider>(),
      shareTemplates: context.read<ShareTemplatesProvider>(),
      nlpSettings: context.read<NlpSettingsProvider>(),
      aiSkills: context.read<AiSkillsProvider>(),
      calculator: context.read<CalculatorProvider>(),
      preferenceStore: serviceLocator<PreferenceStore>(),
      armPresetStorage: serviceLocator<ArmPresetStorage>(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(
          'Backup, Export & Import',
          subtitle:
              'Export or restore your MLO profile, settings, presets, and history in JSON or YAML.',
        ),
        ListTile(
          key: const Key('settings_export_backup_tile'),
          leading: Icon(
            Icons.download_outlined,
            color: Theme.of(context).colorScheme.primary,
          ),
          title: const Text('Export Settings & History (JSON / YAML)'),
          subtitle: const Text(
            'Download, save, share, or copy your profile, configurations, and history',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => ExportBackupDialog.show(
            context,
            backupService: _buildService(context),
          ),
        ),
        ListTile(
          key: const Key('settings_import_backup_tile'),
          leading: Icon(
            Icons.upload_file_outlined,
            color: Theme.of(context).colorScheme.primary,
          ),
          title: const Text('Import / Upload Backup'),
          subtitle: const Text(
            'Upload a .json or .yaml backup file or paste exported data to restore',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => ImportBackupDialog.show(
            context,
            backupService: _buildService(context),
          ),
        ),
      ],
    );
  }
}

// ─── Help & Support ────────────────────────────────────────────────────────

class _HelpSupportSection extends StatelessWidget {
  const _HelpSupportSection();

  void _openHelp(BuildContext context, int tabIndex) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HelpScreen(initialTabIndex: tabIndex),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(
          'Help & Reference',
          subtitle: 'Step-by-step feature guides, FAQs, and shortcuts',
        ),
        ListTile(
          leading: const Icon(Icons.menu_book_outlined),
          title: const Text('Feature How-To Guides'),
          subtitle: const Text(
            'Calculator, PITI/PMI units, AI Studio, Options, Refi, and more',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _openHelp(context, 0),
        ),
        ListTile(
          leading: const Icon(Icons.quiz_outlined),
          title: const Text('Frequently Asked Questions'),
          subtitle: const Text(
            'Answers on formulas, unit toggles, API keys, and Web storage privacy',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _openHelp(context, 1),
        ),
      ],
    );
  }
}

// ─── App Updates ───────────────────────────────────────────────────────────

class _UpdateSection extends StatelessWidget {
  const _UpdateSection();

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionHeader('App & Data Storage'),
          ListTile(
            leading: Icon(
              Icons.devices_outlined,
              color: Theme.of(context).colorScheme.primary,
            ),
            title: const Text('Web Edition (Local Device Storage)'),
            subtitle: const Text(
              'Your settings, calculator state, AI skills, and exported PDFs/images are stored strictly on this device — never on the web server.',
            ),
          ),
        ],
      );
    }

    return Consumer<UpdateNotifier>(
      builder: (context, notifier, _) {
        final isChecking = notifier.state == UpdateState.checking;
        final hasUpdate = notifier.state == UpdateState.updateAvailable;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _SectionHeader('App Updates'),
            ListTile(
              title: const Text('Check for Updates'),
              subtitle: hasUpdate
                  ? Text('Version ${notifier.releaseInfo!.version} available')
                  : const Text("You're on the latest version"),
              trailing: isChecking
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : hasUpdate
                  ? FilledButton(
                      onPressed: () {
                        notifier.resetDialogDismissed();
                        UpdateDialog.showIfNeeded(context);
                      },
                      child: const Text('Install'),
                    )
                  : OutlinedButton(
                      onPressed: () async {
                        await notifier.checkForUpdate();
                        if (!context.mounted) return;
                        if (notifier.state == UpdateState.updateAvailable) {
                          notifier.resetDialogDismissed();
                          await UpdateDialog.showIfNeeded(context);
                        } else if (notifier.state == UpdateState.error) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                notifier.errorMessage ??
                                    'Failed to check for updates. Check connection.',
                              ),
                              backgroundColor: Theme.of(
                                context,
                              ).colorScheme.error,
                            ),
                          );
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text("You're on the latest version"),
                            ),
                          );
                        }
                      },
                      child: const Text('Check Now'),
                    ),
            ),
          ],
        );
      },
    );
  }
}
