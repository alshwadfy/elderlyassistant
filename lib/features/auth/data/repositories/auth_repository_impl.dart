import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/auth_session.dart';
import '../../domain/repositories/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl({SharedPreferences? preferences}) : _prefs = preferences;

  final SharedPreferences? _prefs;
  AuthState? _inMemory;

  static const _kIsAuth = 'rafiq_auth_logged_in';
  static const _kRole = 'rafiq_auth_role';
  static const _kUserId = 'rafiq_auth_user_id';
  static const _kUserName = 'rafiq_auth_user_name';
  static const _kUserEmail = 'rafiq_auth_user_email';
  static const _kUserPhone = 'rafiq_auth_user_phone';
  static const _kHomeAddress = 'rafiq_auth_home_address';

  @override
  AuthState loadSync() {
    final prefs = _prefs;
    if (prefs == null) {
      return _inMemory ?? const AuthState();
    }
    final isAuth = prefs.getBool(_kIsAuth) ?? false;
    final roleStr = prefs.getString(_kRole) ?? 'elder';
    final role = roleStr == 'family' ? UserRole.family : UserRole.elder;

    return AuthState(
      isAuthenticated: isAuth,
      role: role,
      userId:
          prefs.getString(_kUserId) ??
          (role == UserRole.family ? 'caregiver_fatima' : 'elder_hassan'),
      userName:
          prefs.getString(_kUserName) ??
          (role == UserRole.family ? 'فاطمة أحمد' : 'حسن إبراهيم'),
      userEmail: prefs.getString(_kUserEmail) ?? '',
      userPhone: prefs.getString(_kUserPhone) ?? '+20 10 1234 5678',
      homeAddress:
          prefs.getString(_kHomeAddress) ??
          '14 شارع الجلاء، مصر الجديدة، القاهرة',
    );
  }

  @override
  Future<void> saveSession(AuthState state) async {
    _inMemory = state;
    final prefs = _prefs;
    if (prefs == null) return;
    await prefs.setBool(_kIsAuth, state.isAuthenticated);
    await prefs.setString(_kRole, state.role.name);
    await prefs.setString(_kUserId, state.userId);
    await prefs.setString(_kUserName, state.userName);
    await prefs.setString(_kUserEmail, state.userEmail);
    await prefs.setString(_kUserPhone, state.userPhone);
    await prefs.setString(_kHomeAddress, state.homeAddress);
  }

  @override
  Future<void> clearSession() async {
    _inMemory = const AuthState();
    final prefs = _prefs;
    if (prefs == null) return;
    await prefs.remove(_kIsAuth);
    await prefs.remove(_kRole);
    await prefs.remove(_kUserId);
    await prefs.remove(_kUserName);
    await prefs.remove(_kUserEmail);
    await prefs.remove(_kUserPhone);
    await prefs.remove(_kHomeAddress);
  }
}
