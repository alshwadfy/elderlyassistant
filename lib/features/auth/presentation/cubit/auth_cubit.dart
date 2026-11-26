import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/network/rafiq_api_client.dart';
import '../../../../core/realtime/socket_cubit.dart';
import '../../../../core/utils/arabic_digits.dart';
import '../../../../core/utils/validators.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../domain/entities/auth_session.dart';
import '../../domain/repositories/auth_repository.dart';

/// Authentication, Dual-Role switching, and Profile session Cubit (Figma v4 Phone-First).
class AuthCubit extends Cubit<AuthState> {
  AuthCubit({
    AuthRepository? repository,
    SocketCubit? socketCubit,
    RafiqApiClient? apiClient,
  }) : _repository = repository ?? AuthRepositoryImpl(),
       _socketCubit = socketCubit,
       _apiClient = apiClient,
       super((repository ?? AuthRepositoryImpl()).loadSync());

  final AuthRepository _repository;
  final SocketCubit? _socketCubit;
  final RafiqApiClient? _apiClient;

  void clearError() {
    if (state.error != null) {
      emit(state.copyWith(clearError: true));
    }
  }

  void selectRole(UserRole role) {
    final defaultName = role == UserRole.family ? 'فاطمة أحمد' : 'حسن إبراهيم';
    final defaultId = role == UserRole.family
        ? 'caregiver_fatima'
        : 'elder_hassan';
    final defaultPhone = role == UserRole.family
        ? '0100 234 5678'
        : '0100 123 4567';
    final next = state.copyWith(
      role: role,
      userId: defaultId,
      userName: state.isAuthenticated ? state.userName : defaultName,
      userPhone: state.isAuthenticated ? state.userPhone : defaultPhone,
      clearError: true,
    );
    emit(next);
    if (next.isAuthenticated) {
      unawaited(_repository.saveSession(next));
    }
  }

  /// Primary v4 phone-number login (`POST /api/auth/login`).
  Future<bool> loginWithPhone({
    required String phone,
    required String password,
    UserRole? role,
    bool isArabic = true,
  }) async {
    if (state.isLoading) return false;

    final trimmedPhone = phone.trim();
    if (trimmedPhone.isEmpty) {
      emit(
        state.copyWith(
          error: isArabic
              ? 'يرجى إدخال رقم الهاتف'
              : 'Please enter your phone number',
        ),
      );
      return false;
    }
    if (!Validators.isValidPhone(trimmedPhone)) {
      emit(
        state.copyWith(
          error: isArabic
              ? 'يرجى إدخال رقم هاتف صحيح (مثال: 01001234567)'
              : 'Please enter a valid phone number (e.g. 01001234567)',
        ),
      );
      return false;
    }
    if (!Validators.isValidPassword(password, minLength: 6)) {
      emit(
        state.copyWith(
          error: isArabic
              ? 'يرجى إدخال كلمة مرور لا تقل عن ٦ أحرف'
              : 'Password must be at least 6 characters',
        ),
      );
      return false;
    }

    emit(state.copyWith(isLoading: true, clearError: true));

    final normalizedDigits = Validators.normalizePhoneDigits(trimmedPhone);
    final effectiveRole =
        role ??
        (normalizedDigits.endsWith('5678') && normalizedDigits.contains('234')
            ? UserRole.family
            : state.role);

    if (_apiClient != null && _apiClient.isLiveConfigured) {
      final remote = await _apiClient.postJson(
        '${_apiClient.apiBaseUrl}/api/auth/login',
        {
          'phone': normalizedDigits,
          'password': password,
          'role': effectiveRole.name,
        },
      );
      if (isClosed) return false;
      var failed = false;
      AuthState? remoteSession;
      remote.fold(
        onSuccess: (json) {
          remoteSession = state.copyWith(
            isAuthenticated: true,
            role: (json['role']?.toString() == 'family')
                ? UserRole.family
                : effectiveRole,
            userId:
                (json['user_id'] ??
                        (effectiveRole == UserRole.family
                            ? 'caregiver_fatima'
                            : 'elder_hassan'))
                    .toString(),
            userName:
                (json['name'] ??
                        (effectiveRole == UserRole.family
                            ? 'فاطمة أحمد'
                            : 'حسن إبراهيم'))
                    .toString(),
            userPhone: (json['phone'] ?? trimmedPhone).toString(),
            homeAddress: (json['home_address'] ?? state.homeAddress).toString(),
            authToken: json['access_token']?.toString(),
            isLoading: false,
            clearError: true,
          );
        },
        onFailure: (failure) {
          failed = true;
          emit(state.copyWith(isLoading: false, error: failure.message));
        },
      );
      if (failed) return false;
      if (remoteSession != null) {
        emit(remoteSession!);
        await _repository.saveSession(remoteSession!);
        return true;
      }
    }

    await Future<void>.delayed(const Duration(milliseconds: 160));
    if (isClosed) return false;

    final resolvedName = effectiveRole == UserRole.family
        ? 'فاطمة أحمد'
        : 'حسن إبراهيم';
    final resolvedId = effectiveRole == UserRole.family
        ? 'caregiver_fatima'
        : 'elder_hassan';

    final next = state.copyWith(
      isAuthenticated: true,
      role: effectiveRole,
      userId: resolvedId,
      userName: resolvedName,
      userPhone: trimmedPhone,
      isLoading: false,
      clearError: true,
    );
    emit(next);
    await _repository.saveSession(next);
    return true;
  }

  /// Legacy compatibility wrapper accepting either phone OR email in `login()`.
  Future<bool> login({
    String? phone,
    String? email,
    required String password,
    required UserRole role,
    bool isArabic = true,
  }) async {
    final identifier = (phone != null && phone.trim().isNotEmpty)
        ? phone.trim()
        : (email ?? '').trim();
    if (identifier.contains('@')) {
      if (state.isLoading) return false;
      if (!Validators.isValidEmail(identifier)) {
        emit(
          state.copyWith(
            error: isArabic
                ? 'صيغة البريد الإلكتروني غير صحيحة'
                : 'Please enter a valid email address',
          ),
        );
        return false;
      }
      if (!Validators.isValidPassword(password, minLength: 6)) {
        emit(
          state.copyWith(
            error: isArabic
                ? 'يرجى إدخال كلمة مرور لا تقل عن ٦ أحرف'
                : 'Password must be at least 6 characters',
          ),
        );
        return false;
      }
      emit(state.copyWith(isLoading: true, clearError: true));
      await Future<void>.delayed(const Duration(milliseconds: 160));
      if (isClosed) return false;
      final next = state.copyWith(
        isAuthenticated: true,
        role: role,
        userId: role == UserRole.family ? 'caregiver_fatima' : 'elder_hassan',
        userName: role == UserRole.family ? 'فاطمة أحمد' : 'حسن إبراهيم',
        userEmail: identifier,
        isLoading: false,
        clearError: true,
      );
      emit(next);
      await _repository.saveSession(next);
      return true;
    }
    return loginWithPhone(
      phone: identifier,
      password: password,
      role: role,
      isArabic: isArabic,
    );
  }

  Future<bool> loginWithGoogle({UserRole? role}) async {
    if (state.isLoading) return false;
    emit(state.copyWith(isLoading: true, clearError: true));
    await Future<void>.delayed(const Duration(milliseconds: 160));
    if (isClosed) return false;

    final effectiveRole = role ?? state.role;
    final next = state.copyWith(
      isAuthenticated: true,
      role: effectiveRole,
      userId: effectiveRole == UserRole.family
          ? 'caregiver_fatima'
          : 'elder_hassan',
      userName: effectiveRole == UserRole.family ? 'فاطمة أحمد' : 'حسن إبراهيم',
      isLoading: false,
      clearError: true,
    );
    emit(next);
    await _repository.saveSession(next);
    return true;
  }

  /// Figma v4 Phone Registration (`223:166`: Name + Phone + Password + Role).
  Future<bool> register({
    required String name,
    required String phone,
    required String password,
    String email = '',
    UserRole? role,
    bool isArabic = true,
  }) async {
    if (state.isLoading) return false;

    final trimmedName = name.trim();
    final trimmedPhone = phone.trim();
    final trimmedEmail = email.trim();

    if (trimmedName.isEmpty) {
      emit(
        state.copyWith(
          error: isArabic
              ? 'يرجى إدخال الاسم الكامل'
              : 'Please enter your full name',
        ),
      );
      return false;
    }
    if (!Validators.isValidPhone(trimmedPhone)) {
      emit(
        state.copyWith(
          error: isArabic
              ? 'يرجى إدخال رقم هاتف صحيح (مثال: 01001234567)'
              : 'Please enter a valid phone number (e.g. 01001234567)',
        ),
      );
      return false;
    }
    if (!Validators.isValidPassword(password, minLength: 8)) {
      emit(
        state.copyWith(
          error: isArabic
              ? 'يجب أن تكون كلمة المرور ٨ أحرف على الأقل'
              : 'Password must be at least 8 characters',
        ),
      );
      return false;
    }

    emit(state.copyWith(isLoading: true, clearError: true));
    await Future<void>.delayed(const Duration(milliseconds: 160));
    if (isClosed) return false;

    final effectiveRole = role ?? state.role;
    emit(
      state.copyWith(
        isLoading: false,
        role: effectiveRole,
        userId: effectiveRole == UserRole.family
            ? 'caregiver_fatima'
            : 'elder_hassan',
        userName: trimmedName,
        userEmail: trimmedEmail,
        userPhone: trimmedPhone,
        pendingPhone: trimmedPhone,
        pendingEmail: trimmedEmail,
        codeSent: true,
        clearError: true,
      ),
    );
    return true;
  }

  /// Figma v4 Phone Password Recovery (`223:134`: sends 6-digit SMS code).
  Future<bool> sendPasswordReset(
    String phoneOrEmail, {
    bool isArabic = true,
  }) async {
    if (state.isLoading) return false;
    final trimmed = phoneOrEmail.trim();
    final isEmail = trimmed.contains('@');
    if (isEmail) {
      if (!Validators.isValidEmail(trimmed)) {
        emit(
          state.copyWith(
            error: isArabic
                ? 'يرجى إدخال بريد إلكتروني صحيح'
                : 'Please enter a valid email address',
          ),
        );
        return false;
      }
    } else if (!Validators.isValidPhone(trimmed)) {
      emit(
        state.copyWith(
          error: isArabic
              ? 'يرجى إدخال رقم هاتف صحيح (مثال: 01001234567)'
              : 'Please enter a valid phone number (e.g. 01001234567)',
        ),
      );
      return false;
    }

    emit(state.copyWith(isLoading: true, clearError: true));
    await Future<void>.delayed(const Duration(milliseconds: 160));
    if (isClosed) return false;

    emit(
      state.copyWith(
        isLoading: false,
        codeSent: true,
        pendingPhone: isEmail ? state.pendingPhone : trimmed,
        pendingEmail: isEmail ? trimmed : state.pendingEmail,
        clearError: true,
      ),
    );
    return true;
  }

  Future<bool> verifyCode(String code, {bool isArabic = true}) async {
    if (state.isLoading) return false;
    final normalized = ArabicDigits.toWesternDigits(
      code.trim(),
    ).replaceAll(RegExp(r'\s+'), '');
    if (!Validators.isValidSixDigitCode(normalized)) {
      emit(
        state.copyWith(
          error: isArabic
              ? 'يرجى إدخال رمز التحقق المكوّن من ٦ أرقام'
              : 'Please enter the 6-digit numeric verification code',
        ),
      );
      return false;
    }

    emit(state.copyWith(isLoading: true, clearError: true));
    await Future<void>.delayed(const Duration(milliseconds: 160));
    if (isClosed) return false;

    final next = state.copyWith(
      isAuthenticated: true,
      isLoading: false,
      codeSent: false,
      clearError: true,
    );
    emit(next);
    await _repository.saveSession(next);
    return true;
  }

  void switchActiveRole(UserRole targetRole) {
    final switchedName = targetRole == UserRole.family
        ? 'فاطمة أحمد'
        : 'حسن إبراهيم';
    final switchedId = targetRole == UserRole.family
        ? 'caregiver_fatima'
        : 'elder_hassan';
    final switchedPhone = targetRole == UserRole.family
        ? '0100 234 5678'
        : '0100 123 4567';

    final next = state.copyWith(
      role: targetRole,
      userId: switchedId,
      userName: switchedName,
      userPhone: switchedPhone,
      clearError: true,
    );
    emit(next);
    if (next.isAuthenticated) {
      unawaited(_repository.saveSession(next));
    }
  }

  void updateProfile({
    required String name,
    required String phone,
    String? email,
    String? homeAddress,
  }) {
    final next = state.copyWith(
      userName: name.trim().isEmpty ? state.userName : name.trim(),
      userPhone: phone.trim().isEmpty ? state.userPhone : phone.trim(),
      userEmail: (email != null && email.trim().isNotEmpty)
          ? email.trim()
          : state.userEmail,
      homeAddress: (homeAddress != null && homeAddress.trim().isNotEmpty)
          ? homeAddress.trim()
          : state.homeAddress,
      clearError: true,
    );
    emit(next);
    unawaited(_repository.saveSession(next));
  }

  Future<void> logout() async {
    _socketCubit?.disconnect();
    await _repository.clearSession();
    if (!isClosed) {
      emit(const AuthState());
    }
  }
}
