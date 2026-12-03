import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:loan_ranger/src/core/persistence/preference_store.dart';
import 'package:loan_ranger/src/features/nlp/domain/models/ai_model_config.dart';
import 'package:loan_ranger/src/features/nlp/domain/models/ai_skill.dart';
import 'package:uuid/uuid.dart';

/// Persists built-in skill customizations, custom Agent Skills, and run history.
class AiSkillsProvider with ChangeNotifier {
  static const String _builtInOverridesKey = 'ai_skills_builtin_overrides_v1';
  static const String _customSkillsKey = 'ai_skills_custom_v1';
  static const String _recentRunsKey = 'ai_skills_recent_runs_v1';
  static const int _maxRecentRuns = 30;

  AiSkillsProvider({PreferenceStore? preferenceStore})
    : _preferences = preferenceStore ?? PreferenceStore();

  final PreferenceStore _preferences;
  final Uuid _uuid = const Uuid();

  Map<String, AiSkill> _builtInOverrides = <String, AiSkill>{};
  List<AiSkill> _customSkills = <AiSkill>[];
  List<AiSkillRunRecord> _recentRuns = <AiSkillRunRecord>[];
  bool _loaded = false;
  Future<void>? _loadFuture;

  bool get isLoaded => _loaded;

  List<AiSkill> get builtInSkills => DefaultAiSkills.all()
      .map((skill) => _builtInOverrides[skill.id] ?? skill)
      .toList(growable: false);

  List<AiSkill> get customSkills => List<AiSkill>.unmodifiable(_customSkills);

  List<AiSkill> get builtInOverrides =>
      List<AiSkill>.unmodifiable(_builtInOverrides.values);

  List<AiSkill> get allSkills {
    final combined = <AiSkill>[...builtInSkills, ..._customSkills];
    combined.sort((a, b) {
      if (a.isPinned != b.isPinned) {
        return a.isPinned ? -1 : 1;
      }
      final byUpdated = b.updatedAt.compareTo(a.updatedAt);
      if (byUpdated != 0) {
        return byUpdated;
      }
      if (a.isBuiltIn != b.isBuiltIn) {
        return a.isBuiltIn ? -1 : 1;
      }
      return 0;
    });
    return combined;
  }

  List<AiSkill> get pinnedSkills =>
      allSkills.where((s) => s.isPinned).toList(growable: false);

  List<AiSkillRunRecord> get recentRuns =>
      List<AiSkillRunRecord>.unmodifiable(_recentRuns);

  List<AiSkillRunRecord> get workedRuns =>
      _recentRuns.where((r) => r.worked).toList(growable: false);

  bool isBuiltInModified(String id) => _builtInOverrides.containsKey(id);

  AiSkill? getById(String id) {
    for (final skill in allSkills) {
      if (skill.id == id) return skill;
    }
    return null;
  }

  Future<void> load() {
    return _loadFuture ??= _initialize();
  }

  Future<void> _initialize() async {
    try {
      await _preferences.load();

      final rawOverrides = _preferences.getString(_builtInOverridesKey);
      if (rawOverrides != null && rawOverrides.isNotEmpty) {
        final decoded = jsonDecode(rawOverrides);
        final parsed = <String, AiSkill>{};
        if (decoded is Map<String, dynamic>) {
          for (final entry in decoded.entries) {
            if (entry.value is Map<String, dynamic>) {
              try {
                final skill = AiSkill.fromJson(
                  entry.value as Map<String, dynamic>,
                );
                if (DefaultAiSkills.findDefaultById(skill.id) != null) {
                  parsed[skill.id] = skill.copyWith(isBuiltIn: true);
                }
              } catch (e) {
                debugPrint('Skipping corrupt built-in skill override: $e');
              }
            }
          }
        }
        _builtInOverrides = parsed;
      }

      final rawCustom = _preferences.getString(_customSkillsKey);
      if (rawCustom != null && rawCustom.isNotEmpty) {
        final decoded = jsonDecode(rawCustom);
        final parsedCustom = <AiSkill>[];
        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map<String, dynamic>) {
              try {
                parsedCustom.add(
                  AiSkill.fromJson(item).copyWith(isBuiltIn: false),
                );
              } catch (e) {
                debugPrint('Skipping corrupt custom skill: $e');
              }
            }
          }
        }
        _customSkills = parsedCustom;
      }

      final rawRuns = _preferences.getString(_recentRunsKey);
      if (rawRuns != null && rawRuns.isNotEmpty) {
        final decoded = jsonDecode(rawRuns);
        final parsedRuns = <AiSkillRunRecord>[];
        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map<String, dynamic>) {
              try {
                parsedRuns.add(AiSkillRunRecord.fromJson(item));
              } catch (e) {
                debugPrint('Skipping corrupt AI skill run: $e');
              }
            }
          }
        }
        _recentRuns = parsedRuns.take(_maxRecentRuns).toList();
      }
    } catch (e) {
      debugPrint('AiSkillsProvider.load error: $e');
    } finally {
      _loaded = true;
      notifyListeners();
    }
  }

  Future<AiSkill> addSkill({
    required String name,
    String description = '',
    AiSkillCategory category = AiSkillCategory.custom,
    String systemPrompt = '',
    required String promptTemplate,
    bool canApplyToCalculator = false,
    String? modelIdOverride,
    double? temperatureOverride,
    AiThinkingLevel? thinkingLevelOverride,
    bool? enableGoogleSearchOverride,
    bool isPinned = false,
    int initialSuccessCount = 0,
  }) async {
    final now = DateTime.now();
    final skill = AiSkill(
      id: _uuid.v4(),
      name: name.trim().isEmpty ? 'Untitled Skill' : name.trim(),
      description: description.trim(),
      category: category,
      systemPrompt: systemPrompt.trim(),
      promptTemplate: promptTemplate.trim(),
      canApplyToCalculator: canApplyToCalculator,
      modelIdOverride:
          (modelIdOverride != null && modelIdOverride.trim().isNotEmpty)
          ? modelIdOverride.trim()
          : null,
      temperatureOverride: temperatureOverride,
      thinkingLevelOverride: thinkingLevelOverride,
      enableGoogleSearchOverride: enableGoogleSearchOverride,
      isBuiltIn: false,
      isPinned: isPinned,
      successCount: initialSuccessCount,
      createdAt: now,
      updatedAt: now,
    );
    _customSkills = [skill, ..._customSkills];
    await _persistCustomSkills();
    notifyListeners();
    return skill;
  }

  Future<void> updateSkill(AiSkill skill) async {
    final updated = skill.copyWith(updatedAt: DateTime.now());
    if (updated.isBuiltIn ||
        DefaultAiSkills.findDefaultById(updated.id) != null) {
      _builtInOverrides[updated.id] = updated.copyWith(isBuiltIn: true);
      await _persistBuiltInOverrides();
    } else {
      final idx = _customSkills.indexWhere((s) => s.id == updated.id);
      if (idx != -1) {
        _customSkills = List<AiSkill>.from(_customSkills)..[idx] = updated;
        await _persistCustomSkills();
      }
    }
    notifyListeners();
  }

  Future<AiSkill> duplicateSkill(AiSkill source) {
    return addSkill(
      name: '${source.name} (Copy)',
      description: source.description,
      category: source.isBuiltIn ? AiSkillCategory.custom : source.category,
      systemPrompt: source.systemPrompt,
      promptTemplate: source.promptTemplate,
      canApplyToCalculator: source.canApplyToCalculator,
      modelIdOverride: source.modelIdOverride,
      temperatureOverride: source.temperatureOverride,
      thinkingLevelOverride: source.thinkingLevelOverride,
      enableGoogleSearchOverride: source.enableGoogleSearchOverride,
      isPinned: false,
    );
  }

  Future<void> deleteSkill(String id) async {
    final before = _customSkills.length;
    _customSkills = _customSkills.where((s) => s.id != id).toList();
    if (_customSkills.length != before) {
      await _persistCustomSkills();
      notifyListeners();
    }
  }

  Future<void> resetBuiltInSkill(String id) async {
    if (_builtInOverrides.remove(id) != null) {
      await _persistBuiltInOverrides();
      notifyListeners();
    }
  }

  Future<void> togglePin(String id) async {
    final skill = getById(id);
    if (skill == null) return;
    await updateSkill(skill.copyWith(isPinned: !skill.isPinned));
  }

  Future<void> recordRun(AiSkillRunRecord run) async {
    _recentRuns = [run, ..._recentRuns].take(_maxRecentRuns).toList();
    if (run.skillId != null) {
      final skill = getById(run.skillId!);
      if (skill != null) {
        final nextSkill = skill.copyWith(
          lastRunAt: run.timestamp,
          successCount: run.worked
              ? skill.successCount + 1
              : skill.successCount,
        );
        if (nextSkill.isBuiltIn) {
          _builtInOverrides[nextSkill.id] = nextSkill;
          await _persistBuiltInOverrides();
        } else {
          final idx = _customSkills.indexWhere((s) => s.id == nextSkill.id);
          if (idx != -1) {
            _customSkills = List<AiSkill>.from(_customSkills)
              ..[idx] = nextSkill;
            await _persistCustomSkills();
          }
        }
      }
    }
    await _persistRuns();
    notifyListeners();
  }

  Future<void> markRunWorked(String runId, {bool worked = true}) async {
    final idx = _recentRuns.indexWhere((r) => r.id == runId);
    if (idx == -1) return;

    final existing = _recentRuns[idx];
    if (existing.worked == worked) return;

    final updatedRun = existing.copyWith(worked: worked);
    _recentRuns = List<AiSkillRunRecord>.from(_recentRuns)..[idx] = updatedRun;

    final skillId = existing.skillId;
    if (skillId != null) {
      final skill = getById(skillId);
      if (skill != null) {
        final delta = worked ? 1 : -1;
        final nextCount = (skill.successCount + delta).clamp(0, 999999);
        final updatedSkill = skill.copyWith(successCount: nextCount);
        if (updatedSkill.isBuiltIn) {
          _builtInOverrides[updatedSkill.id] = updatedSkill;
          await _persistBuiltInOverrides();
        } else {
          final sIdx = _customSkills.indexWhere((s) => s.id == updatedSkill.id);
          if (sIdx != -1) {
            _customSkills = List<AiSkill>.from(_customSkills)
              ..[sIdx] = updatedSkill;
            await _persistCustomSkills();
          }
        }
      }
    }

    await _persistRuns();
    notifyListeners();
  }

  /// Promotes a working Prompt Lab run or skill variation into a saved custom Agent Skill.
  Future<AiSkill> promoteRunToSkill(
    AiSkillRunRecord run, {
    required String name,
    String? description,
    AiSkillCategory category = AiSkillCategory.custom,
    bool pin = true,
  }) async {
    final created = await addSkill(
      name: name,
      description: (description != null && description.trim().isNotEmpty)
          ? description.trim()
          : 'Saved from ${run.skillName} (${run.modelId})',
      category: category,
      systemPrompt: run.systemPromptUsed,
      promptTemplate: run.promptUsed,
      canApplyToCalculator:
          run.canApplyToCalculator || run.extractedCalculation != null,
      modelIdOverride: run.modelId == 'offline-local' ? null : run.modelId,
      temperatureOverride: run.temperatureUsed,
      thinkingLevelOverride: run.thinkingLevelUsed,
      enableGoogleSearchOverride: run.googleSearchUsed,
      isPinned: pin,
      initialSuccessCount: 1,
    );

    final runIdx = _recentRuns.indexWhere((r) => r.id == run.id);
    if (runIdx != -1) {
      _recentRuns = List<AiSkillRunRecord>.from(_recentRuns)
        ..[runIdx] = _recentRuns[runIdx].copyWith(
          worked: true,
          skillId: created.id,
          skillName: created.name,
        );
      await _persistRuns();
      notifyListeners();
    }

    return created;
  }

  Future<void> clearRunHistory() async {
    _recentRuns = <AiSkillRunRecord>[];
    await _persistRuns();
    notifyListeners();
  }

  Future<void> importSkills({
    required List<AiSkill> builtInOverrides,
    required List<AiSkill> customSkills,
    List<AiSkillRunRecord>? recentRuns,
    bool replace = false,
  }) async {
    if (replace) {
      _builtInOverrides = <String, AiSkill>{};
      _customSkills = <AiSkill>[];
      if (recentRuns != null) {
        _recentRuns = <AiSkillRunRecord>[];
      }
    }

    for (final skill in builtInOverrides) {
      if (DefaultAiSkills.findDefaultById(skill.id) != null) {
        _builtInOverrides[skill.id] = skill.copyWith(isBuiltIn: true);
      }
    }

    final customById = <String, AiSkill>{
      for (final s in _customSkills) s.id: s,
    };
    for (final skill in customSkills) {
      if (DefaultAiSkills.findDefaultById(skill.id) == null) {
        customById[skill.id] = skill.copyWith(isBuiltIn: false);
      }
    }
    _customSkills = customById.values.toList();

    if (recentRuns != null) {
      final runsById = <String, AiSkillRunRecord>{
        for (final r in _recentRuns) r.id: r,
      };
      for (final run in recentRuns) {
        runsById[run.id] = run;
      }
      final mergedRuns = runsById.values.toList()
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
      _recentRuns = mergedRuns.take(_maxRecentRuns).toList();
      await _persistRuns();
    }

    await _persistBuiltInOverrides();
    await _persistCustomSkills();
    notifyListeners();
  }

  Future<void> _persistBuiltInOverrides() async {
    try {
      await _preferences.load();
      final encoded = jsonEncode({
        for (final entry in _builtInOverrides.entries)
          entry.key: entry.value.toJson(),
      });
      await _preferences.setString(_builtInOverridesKey, encoded);
    } catch (e) {
      debugPrint('Error persisting built-in AI skill overrides: $e');
    }
  }

  Future<void> _persistCustomSkills() async {
    try {
      await _preferences.load();
      final encoded = jsonEncode(
        _customSkills.map((s) => s.toJson()).toList(growable: false),
      );
      await _preferences.setString(_customSkillsKey, encoded);
    } catch (e) {
      debugPrint('Error persisting custom AI skills: $e');
    }
  }

  Future<void> _persistRuns() async {
    try {
      await _preferences.load();
      final encoded = jsonEncode(
        _recentRuns.map((r) => r.toJson()).toList(growable: false),
      );
      await _preferences.setString(_recentRunsKey, encoded);
    } catch (e) {
      debugPrint('Error persisting AI skill runs: $e');
    }
  }
}
