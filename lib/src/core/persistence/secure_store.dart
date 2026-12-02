import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:loan_ranger/src/core/persistence/preference_store.dart';

abstract class SecureStore {
  Future<String?> read(String key);

  Future<void> write({required String key, required String value});

  Future<void> delete(String key);

  Future<void> deleteAll();
}

class FlutterSecureStoreBackend implements SecureStore {
  FlutterSecureStoreBackend({
    FlutterSecureStorage? storage,
    PreferenceStore? fallbackStore,
  }) : _storage =
           storage ??
           const FlutterSecureStorage(
             iOptions: IOSOptions(
               accessibility: KeychainAccessibility.first_unlock_this_device,
             ),
             aOptions: AndroidOptions(encryptedSharedPreferences: true),
             webOptions: WebOptions(
               dbName: 'mlo_calc_secure',
               publicKey: 'mlo_calc_v1',
             ),
           ),
       _fallbackStore = fallbackStore;

  static const String _fallbackPrefix = '_secure_fallback_';

  final FlutterSecureStorage _storage;
  final PreferenceStore? _fallbackStore;

  @override
  Future<String?> read(String key) async {
    try {
      final value = await _storage.read(key: key);
      if (value != null) {
        return value;
      }
    } catch (_) {
      // Fall back to browser/local preference storage if WebCrypto or platform storage fails.
    }
    return _readFallback(key);
  }

  @override
  Future<void> write({required String key, required String value}) async {
    try {
      await _storage.write(key: key, value: value);
      await _deleteFallback(key);
      return;
    } catch (_) {
      // Fallback to local device preferences when WebCrypto is unavailable.
    }
    await _writeFallback(key, value);
  }

  @override
  Future<void> delete(String key) async {
    try {
      await _storage.delete(key: key);
    } catch (_) {}
    await _deleteFallback(key);
  }

  @override
  Future<void> deleteAll() async {
    try {
      await _storage.deleteAll();
    } catch (_) {}
    final store = _fallbackStore;
    if (store == null) return;
    try {
      await store.load();
      await store.clear();
    } catch (_) {}
  }

  Future<String?> _readFallback(String key) async {
    final store = _fallbackStore;
    if (store == null) return null;
    try {
      await store.load();
      return store.getString('$_fallbackPrefix$key');
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeFallback(String key, String value) async {
    final store = _fallbackStore;
    if (store == null) return;
    try {
      await store.load();
      await store.setString('$_fallbackPrefix$key', value);
    } catch (_) {}
  }

  Future<void> _deleteFallback(String key) async {
    final store = _fallbackStore;
    if (store == null) return;
    try {
      await store.load();
      await store.remove('$_fallbackPrefix$key');
    } catch (_) {}
  }
}

class InMemorySecureStore implements SecureStore {
  final Map<String, String> _values = <String, String>{};

  @override
  Future<void> delete(String key) async {
    _values.remove(key);
  }

  @override
  Future<void> deleteAll() async {
    _values.clear();
  }

  @override
  Future<String?> read(String key) async {
    return _values[key];
  }

  @override
  Future<void> write({required String key, required String value}) async {
    _values[key] = value;
  }
}
