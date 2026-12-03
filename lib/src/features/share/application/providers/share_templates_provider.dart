import 'package:flutter/foundation.dart';
import 'package:loan_ranger/src/core/persistence/preference_store.dart';

import '../../domain/models/share_template.dart';

enum ShareChannel { sms, email, shareSheet, copy, screenshot }

class ShareTemplatesProvider with ChangeNotifier {
  ShareTemplatesProvider({required PreferenceStore preferenceStore})
    : _preferences = preferenceStore;

  static const String _customTemplatesKey = 'shareCustomTemplates';
  static const String _selectedTemplateKeyPrefix = 'shareSelectedTemplate_';
  final PreferenceStore _preferences;

  final List<ShareTemplate> _customTemplates = <ShareTemplate>[];
  final Map<ShareChannel, String> _selectedTemplateIds =
      <ShareChannel, String>{};

  List<ShareTemplate> get defaultTemplates => _defaultTemplates;

  List<ShareTemplate> get customTemplates =>
      List<ShareTemplate>.unmodifiable(_customTemplates);

  Map<ShareChannel, String> get selectedTemplateIds =>
      Map<ShareChannel, String>.unmodifiable(_selectedTemplateIds);

  List<ShareTemplate> get allTemplates {
    return List<ShareTemplate>.unmodifiable(<ShareTemplate>[
      ..._defaultTemplates,
      ..._customTemplates,
    ]);
  }

  ShareTemplate templateForChannel(ShareChannel channel) {
    final selectedId = _selectedTemplateIds[channel];
    if (selectedId != null) {
      final t = allTemplates.where((t) => t.id == selectedId).toList();
      if (t.isNotEmpty) return t.first;
    }

    return switch (channel) {
      ShareChannel.sms => allTemplates.firstWhere(
        (t) => t.id == 'default_sms_short',
      ),
      ShareChannel.email => allTemplates.firstWhere(
        (t) => t.id == 'default_email_full',
      ),
      ShareChannel.shareSheet || ShareChannel.copy || ShareChannel.screenshot =>
        allTemplates.firstWhere((t) => t.id == 'default_share_full'),
    };
  }

  Future<void> setTemplateForChannel(
    ShareChannel channel,
    ShareTemplate template,
  ) async {
    _selectedTemplateIds[channel] = template.id;
    notifyListeners();

    await _preferences.setString(
      '$_selectedTemplateKeyPrefix${channel.name}',
      template.id,
    );
  }

  Future<ShareTemplate> upsertCustomTemplate({
    String? existingId,
    required String name,
    String? subject,
    required String body,
  }) async {
    final String id;
    if (existingId != null && _customTemplates.any((t) => t.id == existingId)) {
      id = existingId;
    } else {
      final base = _makeCustomId(name);
      if (existingId != null || !_customTemplates.any((t) => t.id == base)) {
        id = base;
      } else {
        var suffix = 2;
        while (_customTemplates.any((t) => t.id == '${base}_$suffix')) {
          suffix++;
        }
        id = '${base}_$suffix';
      }
    }
    final idx = _customTemplates.indexWhere((t) => t.id == id);
    final template = ShareTemplate(
      id: id,
      name: name,
      subject: subject,
      body: body,
      isDefault: false,
    );

    if (idx >= 0) {
      _customTemplates[idx] = template;
    } else {
      _customTemplates.add(template);
    }

    await _persistCustomTemplates();
    notifyListeners();
    return template;
  }

  Future<void> deleteCustomTemplate(String id) async {
    _customTemplates.removeWhere((t) => t.id == id);

    for (final entry in _selectedTemplateIds.entries.toList()) {
      if (entry.value == id) {
        _selectedTemplateIds.remove(entry.key);
      }
    }

    await _persistCustomTemplates();

    await _preferences.load();
    for (final channel in ShareChannel.values) {
      final key = '$_selectedTemplateKeyPrefix${channel.name}';
      if (_preferences.getString(key) == id) {
        await _preferences.remove(key);
      }
    }

    notifyListeners();
  }

  String _makeCustomId(String name) {
    final slug = name
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    if (slug.isEmpty) {
      return 'custom_${DateTime.now().millisecondsSinceEpoch}';
    }
    return 'custom_$slug';
  }

  Future<void> load() async {
    try {
      await _preferences.load();

      final raw = _preferences.getString(_customTemplatesKey);
      if (raw != null && raw.isNotEmpty) {
        _customTemplates
          ..clear()
          ..addAll(ShareTemplate.decodeList(raw));
      }

      for (final channel in ShareChannel.values) {
        final selected = _preferences.getString(
          '$_selectedTemplateKeyPrefix${channel.name}',
        );
        if (selected != null && selected.isNotEmpty) {
          _selectedTemplateIds[channel] = selected;
        }
      }

      notifyListeners();
    } catch (_) {}
  }

  Future<void> importTemplates({
    required List<ShareTemplate> customTemplates,
    required Map<ShareChannel, String> selectedByChannel,
    bool replace = false,
  }) async {
    if (replace) {
      _customTemplates.clear();
      _selectedTemplateIds.clear();
    }

    final byId = <String, ShareTemplate>{
      for (final t in _customTemplates) t.id: t,
    };
    for (final t in customTemplates) {
      byId[t.id] = t.copyWith(isDefault: false);
    }
    _customTemplates
      ..clear()
      ..addAll(byId.values);

    await _persistCustomTemplates();
    await _preferences.load();

    if (replace) {
      for (final channel in ShareChannel.values) {
        await _preferences.remove('$_selectedTemplateKeyPrefix${channel.name}');
      }
    }

    for (final entry in selectedByChannel.entries) {
      if (allTemplates.any((t) => t.id == entry.value)) {
        _selectedTemplateIds[entry.key] = entry.value;
        await _preferences.setString(
          '$_selectedTemplateKeyPrefix${entry.key.name}',
          entry.value,
        );
      }
    }

    notifyListeners();
  }

  Future<void> _persistCustomTemplates() async {
    await _preferences.load();
    if (_customTemplates.isEmpty) {
      await _preferences.remove(_customTemplatesKey);
      return;
    }

    await _preferences.setString(
      _customTemplatesKey,
      ShareTemplate.encodeList(_customTemplates),
    );
  }
}

const List<ShareTemplate> _defaultTemplates = <ShareTemplate>[
  ShareTemplate(
    id: 'default_sms_short',
    name: 'SMS - Short Quote',
    subject: null,
    body:
        'Estimate: {{loan_amount}} at {{interest_rate}} for {{term_years}}. P&I {{pi_payment}} | PITI {{piti_payment}}. — {{mlo_name}} {{mlo_nmls}} {{disclaimer}}',
    isDefault: true,
  ),
  ShareTemplate(
    id: 'default_sms_breakdown',
    name: 'SMS - With Breakdown',
    subject: null,
    body:
        'Estimate: {{loan_amount}} @ {{interest_rate}} ({{term_years}})\nP&I: {{pi_payment}}\nTax: {{monthly_tax}} Ins: {{monthly_insurance}} MI: {{monthly_mi}} HOA: {{monthly_hoa}}\nPITI: {{piti_payment}}\n{{mlo_name}} {{mlo_nmls}}\n{{apply_line}}\n{{disclaimer}}',
    isDefault: true,
  ),
  ShareTemplate(
    id: 'default_email_full',
    name: 'Email - Detailed Quote',
    subject: 'Mortgage estimate - {{scenario_name}}',
    body:
        'Hi {{borrower_name}},\n\nHere is an estimated mortgage quote based on the details below:\n\nScenario: {{scenario_name}}\nLoan: {{loan_amount}}\nRate: {{interest_rate}}\nTerm: {{term_years}}\n\nP&I: {{pi_payment}}\nEstimated PITI: {{piti_payment}}\n\nEstimated cash to close: {{cash_to_close}}\n\n{{mlo_name}}\n{{mlo_nmls}}\n{{mlo_company}}\n{{mlo_phone}}\n{{mlo_email}}\n{{apply_line}}\n\n{{disclaimer}}',
    isDefault: true,
  ),
  ShareTemplate(
    id: 'default_share_full',
    name: 'Share/Copy - Standard Quote',
    subject: 'Mortgage estimate',
    body:
        'Scenario: {{scenario_name}}\nLoan: {{loan_amount}} | Rate: {{interest_rate}} | Term: {{term_years}}\nP&I: {{pi_payment}} | Est PITI: {{piti_payment}}\nCash to close (est): {{cash_to_close}}\n\n{{mlo_name}} | {{mlo_nmls}} | {{mlo_phone}}\n{{apply_line}}\n\n{{disclaimer}}',
    isDefault: true,
  ),
];
