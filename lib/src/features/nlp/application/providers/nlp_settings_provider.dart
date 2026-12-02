import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:loan_ranger/src/core/persistence/preference_store.dart';
import 'package:loan_ranger/src/core/persistence/secure_store.dart';
import 'package:loan_ranger/src/core/services/connectivity_service.dart';
import 'package:loan_ranger/src/features/nlp/domain/models/ai_model_config.dart';
import 'package:loan_ranger/src/features/nlp/domain/services/nlp_cache_service.dart';
import 'package:loan_ranger/src/features/nlp/domain/services/nlp_calculator_service.dart';

class NlpSettingsProvider with ChangeNotifier {
  static const _keyName = 'geminiApiKey';
  static const _modelConfigKey = 'ai_model_config_v1';

  NlpSettingsProvider({
    required ConnectivityService connectivity,
    required NlpCacheService cache,
    required NLPCalculatorService calculatorService,
    required SecureStore secureStore,
    required PreferenceStore preferenceStore,
  }) : _connectivity = connectivity,
       _cache = cache,
       _calculatorService = calculatorService,
       _secureStore = secureStore,
       _legacyStore = preferenceStore;

  final ConnectivityService _connectivity;
  final NlpCacheService _cache;
  final NLPCalculatorService _calculatorService;
  final SecureStore _secureStore;
  final PreferenceStore _legacyStore;

  String? _apiKey;
  AiModelConfig _modelConfig = const AiModelConfig();
  List<AiModelOption> _fetchedModels = const <AiModelOption>[];
  bool _isFetchingModels = false;
  String? _modelFetchError;
  bool _loaded = false;
  Future<void>? _loadFuture;

  String? get apiKey => _apiKey;
  AiModelConfig get modelConfig => _modelConfig;
  bool get isFetchingModels => _isFetchingModels;
  String? get modelFetchError => _modelFetchError;
  bool get isLoaded => _loaded;
  bool get hasKey => _apiKey != null && _apiKey!.isNotEmpty;

  bool get isOnline => _connectivity.isOnline;
  bool get isOffline => _connectivity.isOffline;

  NlpCacheService get cache => _cache;
  NLPCalculatorService get calculatorService => _calculatorService;
  int get pendingRequestCount => _cache.pendingCount;
  bool get hasPendingRequests => _cache.hasPendingRequests;

  /// Merged list of preset, live-fetched, and active custom model options.
  List<AiModelOption> get availableModels {
    final byId = <String, AiModelOption>{
      for (final preset in AiModelCatalog.presets) preset.id: preset,
    };
    for (final fetched in _fetchedModels) {
      byId.putIfAbsent(fetched.id, () => fetched);
    }
    if (!byId.containsKey(_modelConfig.modelId)) {
      byId[_modelConfig.modelId] = AiModelCatalog.describe(
        _modelConfig.modelId,
      );
    }
    return byId.values.toList(growable: false);
  }

  Future<void> load() {
    return _loadFuture ??= _initialize();
  }

  Future<void> _initialize() async {
    await _connectivity.initialize();
    _connectivity.addListener(_onConnectivityChanged);

    try {
      await _cache.load();
      await _legacyStore.load();

      final rawConfig = _legacyStore.getString(_modelConfigKey);
      if (rawConfig != null && rawConfig.isNotEmpty) {
        try {
          final decoded = jsonDecode(rawConfig);
          if (decoded is Map<String, dynamic>) {
            _modelConfig = AiModelConfig.fromJson(decoded);
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint('Error decoding AI model config: $e');
          }
        }
      }

      _calculatorService.configure(_modelConfig);

      _apiKey = await _secureStore.read(_keyName);
      if (_apiKey == null || _apiKey!.isEmpty) {
        final oldKey = _legacyStore.getString(_keyName);
        if (oldKey != null && oldKey.isNotEmpty) {
          _apiKey = oldKey;
          await _secureStore.write(key: _keyName, value: oldKey);
          await _legacyStore.remove(_keyName);
        }
      }

      if (_apiKey != null && _apiKey!.isNotEmpty) {
        await _calculatorService.initialize(_apiKey!, config: _modelConfig);
      } else {
        await _calculatorService.initialize('', config: _modelConfig);
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error loading AI settings: $e');
      }
      _apiKey = null;
      await _calculatorService.initialize('', config: _modelConfig);
    } finally {
      _loaded = true;
      notifyListeners();
    }
  }

  void _onConnectivityChanged() {
    notifyListeners();
  }

  Future<void> setApiKey(String? value) async {
    _apiKey = value?.trim();
    await _calculatorService.initialize(_apiKey ?? '', config: _modelConfig);
    notifyListeners();

    try {
      if (_apiKey == null || _apiKey!.isEmpty) {
        await _secureStore.delete(_keyName);
        await _legacyStore.load();
        await _legacyStore.remove(_keyName);
        _fetchedModels = const <AiModelOption>[];
        _modelFetchError = null;
      } else {
        await _secureStore.write(key: _keyName, value: _apiKey!);
        await _legacyStore.load();
        await _legacyStore.remove(_keyName);
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error saving API key: $e');
      }
    }
  }

  Future<void> updateModelConfig(AiModelConfig config) async {
    _modelConfig = config;
    if (hasKey) {
      await _calculatorService.initialize(_apiKey!, config: _modelConfig);
    } else {
      _calculatorService.configure(_modelConfig);
    }
    notifyListeners();

    try {
      await _legacyStore.load();
      await _legacyStore.setString(
        _modelConfigKey,
        jsonEncode(_modelConfig.toJson()),
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error saving AI model config: $e');
      }
    }
  }

  Future<void> resetModelConfig() {
    return updateModelConfig(const AiModelConfig());
  }

  Future<List<AiModelOption>> refreshAvailableModels() async {
    if (!hasKey) {
      _modelFetchError = 'Add a Gemini API key first to fetch live models.';
      notifyListeners();
      return availableModels;
    }

    _isFetchingModels = true;
    _modelFetchError = null;
    notifyListeners();

    try {
      final fetched = await _calculatorService.fetchAvailableModels(_apiKey!);
      _fetchedModels = fetched;
      return availableModels;
    } catch (e) {
      _modelFetchError = 'Could not fetch models: $e';
      return availableModels;
    } finally {
      _isFetchingModels = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _connectivity.removeListener(_onConnectivityChanged);
    super.dispose();
  }
}
