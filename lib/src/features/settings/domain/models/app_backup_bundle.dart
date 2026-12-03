import 'package:loan_ranger/src/core/utils/type_utils.dart';

enum BackupSection {
  profile(
    'MLO Profile & Branding',
    'Name, NMLS#, contact info, disclaimer, branding, logo, and calculator defaults.',
  ),
  preferences(
    'App Settings & Preferences',
    'Theme mode, Classic/Modern layout, and Monthly/Annual unit toggles.',
  ),
  configurations(
    'Configurations & Presets',
    'Custom qualifying ratios, loan programs, share templates, AI model & skills, rate sheet, and ARM preset.',
  ),
  history(
    'Calculation History & Session',
    'Saved calculation history entries and active calculator scenario.',
  );

  const BackupSection(this.label, this.description);

  final String label;
  final String description;
}

enum BackupImportMode {
  merge('Merge', 'Keep existing items and add or update imported items.'),
  replace('Replace', 'Overwrite selected sections with the backup contents.');

  const BackupImportMode(this.label, this.description);

  final String label;
  final String description;
}

class AppBackupBundle {
  const AppBackupBundle({
    this.schemaVersion = currentSchemaVersion,
    required this.exportedAt,
    this.appVersion = '',
    this.profile,
    this.preferences,
    this.configurations,
    this.history,
  });

  static const int currentSchemaVersion = 1;
  static const String appIdentifier = 'mlo_calc';

  final int schemaVersion;
  final DateTime exportedAt;
  final String appVersion;
  final Map<String, dynamic>? profile;
  final Map<String, dynamic>? preferences;
  final Map<String, dynamic>? configurations;
  final Map<String, dynamic>? history;

  Set<BackupSection> get availableSections => <BackupSection>{
    if (profile != null) BackupSection.profile,
    if (preferences != null) BackupSection.preferences,
    if (configurations != null) BackupSection.configurations,
    if (history != null) BackupSection.history,
  };

  String summaryFor(BackupSection section) {
    switch (section) {
      case BackupSection.profile:
        final p = profile;
        if (p == null) return 'Not included';
        final name = (p['mloName'] as String? ?? '').trim();
        final nmls = (p['mloNmls'] as String? ?? '').trim();
        if (name.isEmpty && nmls.isEmpty) {
          return 'Branding & calculator defaults';
        }
        return [
          if (name.isNotEmpty) name,
          if (nmls.isNotEmpty) 'NMLS# $nmls',
        ].join(' • ');
      case BackupSection.preferences:
        final prefs = preferences;
        if (prefs == null) return 'Not included';
        final theme = prefs['themeMode'] as String? ?? 'light';
        final layout = prefs['calculatorLayout'] as String? ?? 'classic';
        return 'Theme: $theme • Layout: $layout';
      case BackupSection.configurations:
        final cfg = configurations;
        if (cfg == null) return 'Not included';
        final ratios = (cfg['qualifyingRatios'] is Map)
            ? ((cfg['qualifyingRatios']['custom'] as List?)?.length ?? 0)
            : 0;
        final programs = (cfg['loanPrograms'] is Map)
            ? ((cfg['loanPrograms']['custom'] as List?)?.length ?? 0)
            : 0;
        final templates = (cfg['shareTemplates'] is Map)
            ? ((cfg['shareTemplates']['custom'] as List?)?.length ?? 0)
            : 0;
        final skills = (cfg['aiSkills'] is Map)
            ? ((cfg['aiSkills']['custom'] as List?)?.length ?? 0)
            : 0;
        return '$ratios ratios, $programs programs, $templates templates, $skills AI skills';
      case BackupSection.history:
        final h = history;
        if (h == null) return 'Not included';
        final count = (h['entries'] as List?)?.length ?? 0;
        final hasSession =
            h['currentSession'] is Map &&
            (h['currentSession'] as Map).isNotEmpty;
        return '$count history ${count == 1 ? 'entry' : 'entries'}'
            '${hasSession ? ' + active scenario' : ''}';
    }
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'app': appIdentifier,
      'schemaVersion': schemaVersion,
      'exportedAt': exportedAt.toUtc().toIso8601String(),
      if (appVersion.isNotEmpty) 'appVersion': appVersion,
      if (profile != null) 'profile': profile,
      if (preferences != null) 'preferences': preferences,
      if (configurations != null) 'configurations': configurations,
      if (history != null) 'history': history,
    };
  }

  factory AppBackupBundle.fromJson(Map<String, dynamic> json) {
    final rawApp = json['app'];
    if (rawApp is String && rawApp.isNotEmpty && rawApp != appIdentifier) {
      throw FormatException('Unsupported backup app "$rawApp".');
    }

    final rawVersion = json['schemaVersion'];
    final version = rawVersion is num
        ? rawVersion.toInt()
        : TypeUtils.toDouble(rawVersion)?.toInt() ?? currentSchemaVersion;
    if (version < 1 || version > currentSchemaVersion) {
      throw FormatException('Unsupported backup schemaVersion $version.');
    }

    DateTime exportedAt = DateTime.now().toUtc();
    final rawDate = json['exportedAt'];
    if (rawDate is String && rawDate.isNotEmpty) {
      exportedAt = DateTime.tryParse(rawDate) ?? exportedAt;
    }

    Map<String, dynamic>? readSection(String key) {
      final raw = json[key];
      if (raw is Map) {
        return Map<String, dynamic>.from(raw);
      }
      return null;
    }

    final profile = readSection('profile');
    final preferences = readSection('preferences');
    final configurations = readSection('configurations');
    final history = readSection('history');

    if (profile == null &&
        preferences == null &&
        configurations == null &&
        history == null) {
      throw const FormatException(
        'Backup contains none of profile, preferences, configurations, or history.',
      );
    }

    return AppBackupBundle(
      schemaVersion: version,
      exportedAt: exportedAt,
      appVersion: (json['appVersion'] as String?) ?? '',
      profile: profile,
      preferences: preferences,
      configurations: configurations,
      history: history,
    );
  }
}
