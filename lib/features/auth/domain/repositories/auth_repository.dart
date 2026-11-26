import '../entities/auth_session.dart';

/// Persistence contract for user session, role selection, and profile details.
abstract interface class AuthRepository {
  AuthState loadSync();
  Future<void> saveSession(AuthState state);
  Future<void> clearSession();
}
