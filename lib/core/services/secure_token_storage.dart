import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Secure persistence wrapper for JWT tokens (`access_token`, `refresh_token`),
/// elder 6-digit `pairing_code`, and registered push `device_id`.
///
/// Uses `FlutterSecureStorage` on native platforms and degrades gracefully to
/// `SharedPreferences` + in-memory cache when running in headless `flutter test`
/// (preventing `MissingPluginException`).
class SecureTokenStorage {
  SecureTokenStorage({
    FlutterSecureStorage? secureStorage,
    SharedPreferences? preferences,
    bool useSecureStorage = true,
  }) : _secureStorage = useSecureStorage
           ? (secureStorage ?? const FlutterSecureStorage())
           : null,
       _prefs = preferences;

  static const _kAccessToken = 'rafiq_secure_access_token';
  static const _kRefreshToken = 'rafiq_secure_refresh_token';
  static const _kPairingCode = 'rafiq_secure_pairing_code';
  static const _kDeviceId = 'rafiq_secure_device_id';

  final FlutterSecureStorage? _secureStorage;
  final SharedPreferences? _prefs;
  final Map<String, String> _memory = {};
  bool _pluginUnavailable = false;

  String? get cachedAccessToken => _memory[_kAccessToken] ?? _prefs?.getString(_kAccessToken);
  String? get cachedRefreshToken => _memory[_kRefreshToken] ?? _prefs?.getString(_kRefreshToken);
  String? get cachedPairingCode => _memory[_kPairingCode] ?? _prefs?.getString(_kPairingCode);
  String? get cachedDeviceId => _memory[_kDeviceId] ?? _prefs?.getString(_kDeviceId);

  Future<void> hydrate() async {
    for (final key in const [
      _kAccessToken,
      _kRefreshToken,
      _kPairingCode,
      _kDeviceId,
    ]) {
      final val = await _read(key);
      if (val != null && val.isNotEmpty) {
        _memory[key] = val;
      }
    }
  }

  Future<void> saveTokens({
    String? accessToken,
    String? refreshToken,
    String? pairingCode,
  }) async {
    if (accessToken != null && accessToken.isNotEmpty) {
      await _write(_kAccessToken, accessToken);
    }
    if (refreshToken != null && refreshToken.isNotEmpty) {
      await _write(_kRefreshToken, refreshToken);
    }
    if (pairingCode != null && pairingCode.isNotEmpty) {
      await _write(_kPairingCode, pairingCode);
    }
  }

  Future<void> saveDeviceId(String? deviceId) async {
    if (deviceId == null || deviceId.isEmpty) {
      await _delete(_kDeviceId);
      return;
    }
    await _write(_kDeviceId, deviceId);
  }

  Future<void> clearAll() async {
    _memory.clear();
    for (final key in const [
      _kAccessToken,
      _kRefreshToken,
      _kPairingCode,
      _kDeviceId,
    ]) {
      await _delete(key);
    }
  }

  Future<String?> _read(String key) async {
    if (_memory.containsKey(key)) return _memory[key];
    final secure = _secureStorage;
    if (secure != null && !_pluginUnavailable) {
      try {
        final v = await secure.read(key: key);
        if (v != null && v.isNotEmpty) {
          _memory[key] = v;
          return v;
        }
      } on MissingPluginException {
        _pluginUnavailable = true;
      } on PlatformException {
        _pluginUnavailable = true;
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[SecureTokenStorage] read fallback ($key): $e');
        }
      }
    }
    final fallback = _prefs?.getString(key);
    if (fallback != null && fallback.isNotEmpty) {
      _memory[key] = fallback;
    }
    return fallback;
  }

  Future<void> _write(String key, String value) async {
    _memory[key] = value;
    final secure = _secureStorage;
    var writtenSecurely = false;
    if (secure != null && !_pluginUnavailable) {
      try {
        await secure.write(key: key, value: value);
        writtenSecurely = true;
      } on MissingPluginException {
        _pluginUnavailable = true;
      } on PlatformException {
        _pluginUnavailable = true;
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[SecureTokenStorage] write fallback ($key): $e');
        }
      }
    }
    if (!writtenSecurely) {
      await _prefs?.setString(key, value);
    }
  }

  Future<void> _delete(String key) async {
    _memory.remove(key);
    final secure = _secureStorage;
    if (secure != null && !_pluginUnavailable) {
      try {
        await secure.delete(key: key);
      } on MissingPluginException {
        _pluginUnavailable = true;
      } on PlatformException {
        _pluginUnavailable = true;
      } catch (_) {}
    }
    await _prefs?.remove(key);
  }
}
