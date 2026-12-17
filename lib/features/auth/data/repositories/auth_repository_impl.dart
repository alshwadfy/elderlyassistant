import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/services/secure_token_storage.dart';
import '../../domain/entities/auth_session.dart';
import '../../domain/repositories/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl({
    SharedPreferences? preferences,
    SecureTokenStorage? tokenStorage,
  }) : _prefs = preferences,
       _tokenStorage = tokenStorage;

  final SharedPreferences? _prefs;
  final SecureTokenStorage? _tokenStorage;
  AuthState? _inMemory;

  static const _kIsAuth = 'rafiq_auth_logged_in';
  static const _kRole = 'rafiq_auth_role';
  static const _kUserId = 'rafiq_auth_user_id';
  static const _kUserName = 'rafiq_auth_user_name';
  static const _kUserEmail = 'rafiq_auth_user_email';
  static const _kUserPhone = 'rafiq_auth_user_phone';
  static const _kHomeAddress = 'rafiq_auth_home_address';
  static const _kPairingCode = 'rafiq_auth_pairing_code';

  @override
  AuthState loadSync() {
    final prefs = _prefs;
    if (prefs == null) {
      return _inMemory ?? const AuthState();
    }
    final isAuth = prefs.getBool(_kIsAuth) ?? false;
    final role = parseUserRole(prefs.getString(_kRole));

    return AuthState(
      isAuthenticated: isAuth,
      role: role,
      userId:
          prefs.getString(_kUserId) ??
          (role == UserRole.family ? 'caregiver_fatima' : 'elder_nadia'),
      userName:
          prefs.getString(_kUserName) ??
          (role == UserRole.family ? 'فاطمة حسن' : 'الحجة نادية سعيد'),
      userEmail: prefs.getString(_kUserEmail) ?? '',
      userPhone: prefs.getString(_kUserPhone) ?? '+20 10 1234 5678',
      homeAddress:
          prefs.getString(_kHomeAddress) ?? 'العجمي (البيطاش)، الإسكندرية',
      authToken: _tokenStorage?.cachedAccessToken,
      refreshToken: _tokenStorage?.cachedRefreshToken,
      pairingCode:
          _tokenStorage?.cachedPairingCode ??
          prefs.getString(_kPairingCode) ??
          '482916',
    );
  }

  /// Hydrates securely stored JWT tokens and pairing code asynchronously.
  Future<AuthState> hydrateSecureSession(AuthState current) async {
    final storage = _tokenStorage;
    if (storage == null) return current;
    await storage.hydrate();
    return current.copyWith(
      authToken: storage.cachedAccessToken ?? current.authToken,
      refreshToken: storage.cachedRefreshToken ?? current.refreshToken,
      pairingCode: storage.cachedPairingCode ?? current.pairingCode,
    );
  }

  @override
  Future<void> saveSession(AuthState state) async {
    _inMemory = state;
    await _tokenStorage?.saveTokens(
      accessToken: state.authToken,
      refreshToken: state.refreshToken,
      pairingCode: state.pairingCode,
    );
    final prefs = _prefs;
    if (prefs == null) return;
    await prefs.setBool(_kIsAuth, state.isAuthenticated);
    await prefs.setString(_kRole, state.role.name);
    await prefs.setString(_kUserId, state.userId);
    await prefs.setString(_kUserName, state.userName);
    await prefs.setString(_kUserEmail, state.userEmail);
    await prefs.setString(_kUserPhone, state.userPhone);
    await prefs.setString(_kHomeAddress, state.homeAddress);
    await prefs.setString(_kPairingCode, state.pairingCode);
  }

  @override
  Future<void> clearSession() async {
    _inMemory = const AuthState();
    await _tokenStorage?.clearAll();
    final prefs = _prefs;
    if (prefs == null) return;
    await prefs.remove(_kIsAuth);
    await prefs.remove(_kRole);
    await prefs.remove(_kUserId);
    await prefs.remove(_kUserName);
    await prefs.remove(_kUserEmail);
    await prefs.remove(_kUserPhone);
    await prefs.remove(_kHomeAddress);
    await prefs.remove(_kPairingCode);
  }
}
