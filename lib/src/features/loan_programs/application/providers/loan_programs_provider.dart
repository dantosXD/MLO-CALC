import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:loan_ranger/src/core/persistence/preference_store.dart';
import 'package:uuid/uuid.dart';
import '../../domain/models/loan_program.dart';

class LoanProgramsProvider with ChangeNotifier {
  static const String _storageKey = 'loan_programs_custom';
  static const String _overridesKey = 'loan_programs_builtin_overrides';
  static const String _selectedKey = 'loan_program_selected';

  final Uuid _uuid = const Uuid();
  final PreferenceStore _preferences;

  Map<String, LoanProgram> _builtInOverrides = {};
  List<LoanProgram> _customPrograms = [];
  LoanProgram? _selectedProgram;
  bool _isLoading = true;

  LoanProgramsProvider({required PreferenceStore preferenceStore})
    : _preferences = preferenceStore;

  /// All available programs (built-in + custom)
  List<LoanProgram> get allPrograms => [...builtInPrograms, ..._customPrograms];

  /// Only built-in programs (with user customizations applied)
  List<LoanProgram> get builtInPrograms => DefaultLoanPrograms.programs
      .map((p) => _builtInOverrides[p.id] ?? p)
      .toList();

  /// Only custom programs
  List<LoanProgram> get customPrograms => _customPrograms;

  /// User-modified built-in program overrides
  List<LoanProgram> get builtInOverrides =>
      List<LoanProgram>.unmodifiable(_builtInOverrides.values);

  /// Whether a built-in program has user-modified figures
  bool isBuiltInModified(String id) => _builtInOverrides.containsKey(id);

  /// Look up a program by [id] across built-in and custom programs
  LoanProgram? getById(String id) {
    for (final p in allPrograms) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Currently selected program
  LoanProgram? get selectedProgram => _selectedProgram;

  /// Loading state
  bool get isLoading => _isLoading;

  /// Load programs from storage
  Future<void> load() async {
    try {
      await _preferences.load();

      final overridesJson = _preferences.getString(_overridesKey);
      if (overridesJson != null) {
        final decodedOverrides = jsonDecode(overridesJson);
        final parsedOverrides = <String, LoanProgram>{};
        if (decodedOverrides is List) {
          for (final item in decodedOverrides) {
            if (item is Map<String, dynamic>) {
              try {
                final program = LoanProgram.fromJson(item);
                if (DefaultLoanPrograms.findDefaultById(program.id) != null) {
                  parsedOverrides[program.id] = program.copyWith(
                    isBuiltIn: true,
                    updatedAt: program.updatedAt,
                  );
                }
              } catch (e) {
                debugPrint('Skipping corrupt built-in program override: $e');
              }
            }
          }
        } else if (decodedOverrides is Map<String, dynamic>) {
          for (final entry in decodedOverrides.entries) {
            if (entry.value is Map<String, dynamic>) {
              try {
                final program = LoanProgram.fromJson(
                  entry.value as Map<String, dynamic>,
                );
                if (DefaultLoanPrograms.findDefaultById(program.id) != null) {
                  parsedOverrides[program.id] = program.copyWith(
                    isBuiltIn: true,
                    updatedAt: program.updatedAt,
                  );
                }
              } catch (e) {
                debugPrint('Skipping corrupt built-in program override: $e');
              }
            }
          }
        }
        _builtInOverrides = parsedOverrides;
      }

      final customJson = _preferences.getString(_storageKey);
      if (customJson != null) {
        final decoded = jsonDecode(customJson);
        if (decoded is List) {
          final parsed = <LoanProgram>[];
          for (final item in decoded) {
            if (item is Map<String, dynamic>) {
              try {
                parsed.add(LoanProgram.fromJson(item));
              } catch (e) {
                debugPrint('Skipping corrupt loan program entry: $e');
              }
            }
          }
          _customPrograms = parsed;
        }
      }

      final selectedId = _preferences.getString(_selectedKey);
      if (selectedId != null) {
        _selectedProgram = allPrograms.firstWhere(
          (p) => p.id == selectedId,
          orElse: () => builtInPrograms.first,
        );
      } else {
        _selectedProgram = builtInPrograms.first;
      }
    } catch (e) {
      debugPrint('Error loading loan programs: $e');
      _selectedProgram ??= builtInPrograms.first;
    } finally {
      _selectedProgram ??= builtInPrograms.first;
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Save built-in program overrides to storage
  Future<void> _saveBuiltInOverrides() async {
    try {
      await _preferences.load();
      final json = jsonEncode(
        _builtInOverrides.values.map((p) => p.toJson()).toList(),
      );
      await _preferences.setString(_overridesKey, json);
    } catch (e) {
      debugPrint('Error saving built-in program overrides: $e');
    }
  }

  /// Save custom programs to storage
  Future<void> _savePrograms() async {
    try {
      await _preferences.load();
      final json = jsonEncode(_customPrograms.map((p) => p.toJson()).toList());
      await _preferences.setString(_storageKey, json);
    } catch (e) {
      debugPrint('Error saving loan programs: $e');
    }
  }

  /// Save selected program to storage
  Future<void> _saveSelectedProgram() async {
    try {
      await _preferences.load();
      if (_selectedProgram != null) {
        await _preferences.setString(_selectedKey, _selectedProgram!.id);
      } else {
        await _preferences.remove(_selectedKey);
      }
    } catch (e) {
      debugPrint('Error saving selected program: $e');
    }
  }

  /// Select a program
  void selectProgram(LoanProgram program) {
    _selectedProgram = program;
    _saveSelectedProgram();
    notifyListeners();
  }

  /// Add a new custom program
  Future<LoanProgram> addProgram({
    required String name,
    required String description,
    required LoanProgramType type,
    required double housingRatio,
    required double debtRatio,
    required double minDownPaymentPercent,
    double? maxLoanAmount,
    MortgageInsuranceConfig? miConfig,
  }) async {
    final now = DateTime.now();
    final program = LoanProgram(
      id: _uuid.v4(),
      name: name,
      description: description,
      type: type,
      housingRatio: housingRatio,
      debtRatio: debtRatio,
      minDownPaymentPercent: minDownPaymentPercent,
      maxLoanAmount: maxLoanAmount,
      miConfig: miConfig,
      isBuiltIn: false,
      createdAt: now,
      updatedAt: now,
    );

    _customPrograms.add(program);
    await _savePrograms();
    notifyListeners();
    return program;
  }

  /// Duplicate an existing program
  Future<LoanProgram> duplicateProgram(LoanProgram source) async {
    final now = DateTime.now();
    final program = source.copyWith(
      id: _uuid.v4(),
      name: '${source.name} (Copy)',
      isBuiltIn: false,
      createdAt: now,
      updatedAt: now,
    );

    _customPrograms.add(program);
    await _savePrograms();
    notifyListeners();
    return program;
  }

  /// Update an existing program (built-in override or custom)
  Future<void> updateProgram(LoanProgram program) async {
    if (DefaultLoanPrograms.findDefaultById(program.id) != null) {
      final updated = program.copyWith(
        isBuiltIn: true,
        updatedAt: DateTime.now(),
      );
      _builtInOverrides[program.id] = updated;
      if (_selectedProgram?.id == program.id) {
        _selectedProgram = updated;
      }
      await _saveBuiltInOverrides();
      notifyListeners();
      return;
    }

    final index = _customPrograms.indexWhere((p) => p.id == program.id);
    if (index == -1) {
      throw Exception('Program not found');
    }

    _customPrograms[index] = program.copyWith(updatedAt: DateTime.now());

    // Update selected if it was the one being edited
    if (_selectedProgram?.id == program.id) {
      _selectedProgram = _customPrograms[index];
    }

    await _savePrograms();
    notifyListeners();
  }

  /// Reset a built-in program back to factory defaults
  Future<LoanProgram> resetBuiltInProgram(String id) async {
    final defaultProgram = DefaultLoanPrograms.findDefaultById(id);
    if (defaultProgram == null) {
      throw Exception('Built-in program "$id" not found');
    }

    _builtInOverrides.remove(id);
    if (_selectedProgram?.id == id) {
      _selectedProgram = defaultProgram;
    }
    await _saveBuiltInOverrides();
    notifyListeners();
    return defaultProgram;
  }

  /// Reset all built-in program overrides back to factory defaults
  Future<void> resetAllBuiltInPrograms() async {
    _builtInOverrides.clear();
    if (_selectedProgram != null) {
      final def = DefaultLoanPrograms.findDefaultById(_selectedProgram!.id);
      if (def != null) {
        _selectedProgram = def;
      }
    }
    await _saveBuiltInOverrides();
    notifyListeners();
  }

  /// Delete a custom program
  Future<void> deleteProgram(String id) async {
    if (DefaultLoanPrograms.findDefaultById(id) != null) {
      throw Exception('Cannot delete built-in programs');
    }

    final program = _customPrograms.firstWhere(
      (p) => p.id == id,
      orElse: () => throw Exception('Program not found'),
    );

    if (program.isBuiltIn) {
      throw Exception('Cannot delete built-in programs');
    }

    _customPrograms.removeWhere((p) => p.id == id);

    // If deleted program was selected, select first built-in
    if (_selectedProgram?.id == id) {
      _selectedProgram = builtInPrograms.first;
      await _saveSelectedProgram();
    }

    await _savePrograms();
    notifyListeners();
  }

  /// Get programs by type
  List<LoanProgram> getProgramsByType(LoanProgramType type) {
    return allPrograms.where((p) => p.type == type).toList();
  }

  /// Search programs by name
  List<LoanProgram> searchPrograms(String query) {
    final q = query.toLowerCase();
    return allPrograms
        .where(
          (p) =>
              p.name.toLowerCase().contains(q) ||
              p.description.toLowerCase().contains(q),
        )
        .toList();
  }

  /// Imports built-in overrides, custom programs, and optional selection.
  Future<void> importPrograms({
    required List<LoanProgram> builtInOverrides,
    required List<LoanProgram> customPrograms,
    String? selectedProgramId,
    bool replace = false,
  }) async {
    if (replace) {
      _builtInOverrides = <String, LoanProgram>{};
      _customPrograms = <LoanProgram>[];
    }

    for (final p in builtInOverrides) {
      if (DefaultLoanPrograms.findDefaultById(p.id) != null) {
        _builtInOverrides[p.id] = p.copyWith(isBuiltIn: true);
      }
    }

    final customById = <String, LoanProgram>{
      for (final p in _customPrograms) p.id: p,
    };
    for (final p in customPrograms) {
      if (DefaultLoanPrograms.findDefaultById(p.id) == null) {
        customById[p.id] = p.copyWith(isBuiltIn: false);
      }
    }
    _customPrograms = customById.values.toList();

    await _saveBuiltInOverrides();
    await _savePrograms();

    if (selectedProgramId != null && selectedProgramId.isNotEmpty) {
      final target = getById(selectedProgramId);
      if (target != null) {
        _selectedProgram = target;
        await _saveSelectedProgram();
      }
    }
    _selectedProgram ??= builtInPrograms.first;
    notifyListeners();
  }
}
