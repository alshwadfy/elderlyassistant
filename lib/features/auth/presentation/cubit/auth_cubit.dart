import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/network/rafiq_api_client.dart';
import '../../../../core/realtime/socket_cubit.dart';
import '../../../../core/services/push_device_service.dart';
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
    PushDeviceService? pushDeviceService,
    Future<void> Function(AuthState session)? onSessionAuthenticated,
    Future<void> Function()? onSessionCleared,
  }) : _repository = repository ?? AuthRepositoryImpl(),
       _socketCubit = socketCubit,
       _apiClient = apiClient,
       _pushDeviceService = pushDeviceService,
       _onSessionAuthenticated = onSessionAuthenticated,
       _onSessionCleared = onSessionCleared,
       super((repository ?? AuthRepositoryImpl()).loadSync()) {
    _hydrateSecureTokens();
  }

  final AuthRepository _repository;
  final SocketCubit? _socketCubit;
  final RafiqApiClient? _apiClient;
  final PushDeviceService? _pushDeviceService;
  Future<void> Function(AuthState session)? _onSessionAuthenticated;
  Future<void> Function()? _onSessionCleared;
  String _pendingRegisterPassword = '';

  void bindSessionLifecycle({
    Future<void> Function(AuthState session)? onSessionAuthenticated,
    Future<void> Function()? onSessionCleared,
  }) {
    if (onSessionAuthenticated != null) {
      _onSessionAuthenticated = onSessionAuthenticated;
    }
    if (onSessionCleared != null) {
      _onSessionCleared = onSessionCleared;
    }
  }

  Future<void> _hydrateSecureTokens() async {
    final repo = _repository;
    if (repo is AuthRepositoryImpl) {
      final initialState = state;
      final hydrated = await repo.hydrateSecureSession(initialState);
      if (isClosed) return;
      // Only apply hydrated storage if no newer login/register/verify mutation
      // has already superseded the initial constructor state.
      if (state == initialState && hydrated != initialState) {
        emit(hydrated);
      }
      if (!isClosed && state.isAuthenticated) {
        unawaited(_onSessionAuthenticated?.call(state));
      }
    }
  }

  void clearError() {
    if (state.error != null) {
      emit(state.copyWith(clearError: true));
    }
  }

  void selectRole(UserRole role) {
    final defaultName = role == UserRole.family
        ? 'فاطمة حسن'
        : 'الحجة نادية سعيد';
    final defaultId = role == UserRole.family
        ? 'caregiver_fatima'
        : 'elder_nadia';
    final defaultPhone = role == UserRole.family
        ? '0100 234 5678'
        : '0100 123 4567';
    final next = state.copyWith(
      role: role,
      userId: state.isAuthenticated ? state.userId : defaultId,
      userName: state.isAuthenticated ? state.userName : defaultName,
      userPhone: state.isAuthenticated ? state.userPhone : defaultPhone,
      clearError: true,
    );
    emit(next);
    if (next.isAuthenticated) {
      unawaited(_repository.saveSession(next));
    }
  }

  /// Updates JWT pair in place when `RafiqApiClient` succeeds on `POST /api/auth/refresh`.
  Future<void> updateRefreshedTokens(
    String accessToken,
    String? refreshToken,
  ) async {
    if (isClosed) return;
    final next = state.copyWith(
      authToken: accessToken,
      refreshToken: refreshToken ?? state.refreshToken,
    );
    emit(next);
    await _repository.saveSession(next);
    _socketCubit?.reconnectWithToken();
  }

  AuthState _parseRemoteSession(
    Map<String, dynamic> json, {
    required UserRole fallbackRole,
    required String fallbackPhone,
    required bool markAuthenticated,
  }) {
    final userObj = json['user'] is Map
        ? (json['user'] as Map).map((k, v) => MapEntry(k.toString(), v))
        : json;
    final rawRole = (userObj['role'] ?? json['role'])?.toString();
    final parsedRole = parseUserRole(rawRole, fallback: fallbackRole);
    final rawUserId =
        (userObj['user_id'] ??
                userObj['id'] ??
                json['user_id'] ??
                (parsedRole == UserRole.family
                    ? 'caregiver_fatima'
                    : 'elder_nadia'))
            .toString();
    final rawName =
        (userObj['name'] ??
                userObj['full_name'] ??
                json['name'] ??
                state.userName)
            .toString();
    final rawPhone = (userObj['phone'] ?? json['phone'] ?? fallbackPhone)
        .toString();
    final rawAddress =
        (userObj['home_address'] ?? json['home_address'] ?? state.homeAddress)
            .toString();
    final accessToken =
        (json['access_token'] ?? json['token'] ?? state.authToken)?.toString();
    final refreshToken = (json['refresh_token'] ?? state.refreshToken)
        ?.toString();
    final pairingCode =
        (userObj['pairing_code'] ?? json['pairing_code'] ?? state.pairingCode)
            .toString();

    return state.copyWith(
      isAuthenticated: markAuthenticated,
      role: parsedRole,
      userId: rawUserId,
      userName: rawName.isEmpty
          ? (parsedRole == UserRole.family ? 'فاطمة حسن' : 'الحجة نادية سعيد')
          : rawName,
      userPhone: rawPhone,
      homeAddress: rawAddress,
      authToken: accessToken,
      refreshToken: refreshToken,
      pairingCode: pairingCode,
      resetToken: json['reset_token']?.toString(),
      isLoading: false,
      codeSent: false,
      clearError: true,
    );
  }

  Future<void> _activateAuthenticatedSession(AuthState session) async {
    emit(session);
    await _repository.saveSession(session);
    _socketCubit?.reconnectWithToken();
    unawaited(_pushDeviceService?.registerIfAvailable());
    unawaited(_onSessionAuthenticated?.call(session));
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
      final remote = await _apiClient.loginRemote(
        phone: normalizedDigits,
        password: password,
        role: effectiveRole.name,
        isArabic: isArabic,
      );
      if (isClosed) return false;
      var failed = false;
      AuthState? remoteSession;
      remote.fold(
        onSuccess: (json) {
          remoteSession = _parseRemoteSession(
            json,
            fallbackRole: effectiveRole,
            fallbackPhone: trimmedPhone,
            markAuthenticated: true,
          );
        },
        onFailure: (failure) {
          failed = true;
          emit(state.copyWith(isLoading: false, error: failure.message));
        },
      );
      if (failed) return false;
      if (remoteSession != null) {
        await _activateAuthenticatedSession(remoteSession!);
        return true;
      }
    }

    await Future<void>.delayed(const Duration(milliseconds: 160));
    if (isClosed) return false;

    final resolvedName = effectiveRole == UserRole.family
        ? 'فاطمة حسن'
        : 'الحجة نادية سعيد';
    final resolvedId = effectiveRole == UserRole.family
        ? 'caregiver_fatima'
        : 'elder_nadia';

    final next = state.copyWith(
      isAuthenticated: true,
      role: effectiveRole,
      userId: resolvedId,
      userName: resolvedName,
      userPhone: trimmedPhone,
      isLoading: false,
      clearError: true,
    );
    await _activateAuthenticatedSession(next);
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
        userId: role == UserRole.family ? 'caregiver_fatima' : 'elder_nadia',
        userName: role == UserRole.family ? 'فاطمة حسن' : 'الحجة نادية سعيد',
        userEmail: identifier,
        isLoading: false,
        clearError: true,
      );
      await _activateAuthenticatedSession(next);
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
          : 'elder_nadia',
      userName: effectiveRole == UserRole.family
          ? 'فاطمة حسن'
          : 'الحجة نادية سعيد',
      isLoading: false,
      clearError: true,
    );
    await _activateAuthenticatedSession(next);
    return true;
  }

  /// Figma v4 Phone Registration (`POST /api/auth/register`).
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
    final effectiveRole = role ?? state.role;
    final normalizedDigits = Validators.normalizePhoneDigits(trimmedPhone);
    _pendingRegisterPassword = password;

    if (_apiClient != null && _apiClient.isLiveConfigured) {
      final res = await _apiClient.registerRemote(
        name: trimmedName,
        phone: normalizedDigits,
        password: password,
        role: effectiveRole.name,
        email: trimmedEmail,
        isArabic: isArabic,
      );
      if (isClosed) return false;
      var failed = false;
      String? pairingCode;
      String? userId;
      res.fold(
        onSuccess: (json) {
          final userObj = json['user'] is Map ? json['user'] as Map : json;
          pairingCode = (userObj['pairing_code'] ?? json['pairing_code'])
              ?.toString();
          userId = (userObj['user_id'] ?? userObj['id'] ?? json['user_id'])
              ?.toString();
        },
        onFailure: (failure) {
          failed = true;
          emit(state.copyWith(isLoading: false, error: failure.message));
        },
      );
      if (failed) return false;
      emit(
        state.copyWith(
          isLoading: false,
          isAuthenticated: false,
          role: effectiveRole,
          userId: userId ?? state.userId,
          userName: trimmedName,
          userEmail: trimmedEmail,
          userPhone: trimmedPhone,
          pendingPhone: normalizedDigits,
          pendingEmail: trimmedEmail,
          pairingCode: pairingCode ?? state.pairingCode,
          codeSent: true,
          clearError: true,
        ),
      );
      return true;
    }

    await Future<void>.delayed(const Duration(milliseconds: 160));
    if (isClosed) return false;

    emit(
      state.copyWith(
        isLoading: false,
        isAuthenticated: false,
        role: effectiveRole,
        userId: effectiveRole == UserRole.family
            ? 'caregiver_fatima'
            : 'elder_nadia',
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

  /// Phone SMS Password Recovery (`POST /api/auth/forgot-password`).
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

    final normalizedDigits = isEmail
        ? trimmed
        : Validators.normalizePhoneDigits(trimmed);

    if (_apiClient != null && _apiClient.isLiveConfigured && !isEmail) {
      final res = await _apiClient.forgotPasswordRemote(
        phone: normalizedDigits,
        isArabic: isArabic,
      );
      if (isClosed) return false;
      var failed = false;
      res.fold(
        onSuccess: (_) {},
        onFailure: (failure) {
          failed = true;
          emit(state.copyWith(isLoading: false, error: failure.message));
        },
      );
      if (failed) return false;
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 160));
      if (isClosed) return false;
    }

    emit(
      state.copyWith(
        isLoading: false,
        codeSent: true,
        pendingPhone: isEmail ? state.pendingPhone : normalizedDigits,
        pendingEmail: isEmail ? trimmed : state.pendingEmail,
        clearError: true,
      ),
    );
    return true;
  }

  /// Resends OTP for either registration or password reset.
  Future<bool> resendVerificationCode({
    required bool isPasswordReset,
    bool isArabic = true,
  }) async {
    final phone = state.pendingPhone.isNotEmpty
        ? state.pendingPhone
        : state.userPhone;
    if (isPasswordReset) {
      return sendPasswordReset(phone, isArabic: isArabic);
    }
    if (_apiClient != null &&
        _apiClient.isLiveConfigured &&
        _pendingRegisterPassword.isNotEmpty) {
      final res = await _apiClient.registerRemote(
        name: state.userName,
        phone: Validators.normalizePhoneDigits(phone),
        password: _pendingRegisterPassword,
        role: state.role.name,
        email: state.userEmail,
        isArabic: isArabic,
      );
      return res.isSuccess;
    }
    return true;
  }

  /// Verifies 6-digit SMS OTP (`POST /api/auth/verify-otp`).
  ///
  /// Does NOT prematurely set `isAuthenticated: true` so `MyApp` never swaps
  /// out the navigation stack before `PermissionsPrivacyScreen` /
  /// `SetNewPasswordScreen` complete.
  Future<bool> verifyCode(
    String code, {
    bool isArabic = true,
    bool isPasswordReset = false,
  }) async {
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
    final phone = Validators.normalizePhoneDigits(
      state.pendingPhone.isNotEmpty ? state.pendingPhone : state.userPhone,
    );
    final purpose = isPasswordReset ? 'password_reset' : 'register';

    if (_apiClient != null && _apiClient.isLiveConfigured) {
      final res = await _apiClient.verifyOtpRemote(
        phone: phone,
        code: normalized,
        purpose: purpose,
        isArabic: isArabic,
      );
      if (isClosed) return false;
      var failed = false;
      AuthState? verifiedState;
      res.fold(
        onSuccess: (json) {
          verifiedState = _parseRemoteSession(
            json,
            fallbackRole: state.role,
            fallbackPhone: state.pendingPhone.isNotEmpty
                ? state.pendingPhone
                : state.userPhone,
            markAuthenticated: false,
          ).copyWith(pendingOtp: normalized);
        },
        onFailure: (failure) {
          failed = true;
          emit(state.copyWith(isLoading: false, error: failure.message));
        },
      );
      if (failed) return false;
      if (verifiedState != null) {
        emit(verifiedState!);
        await _repository.saveSession(verifiedState!);
        return true;
      }
    }

    await Future<void>.delayed(const Duration(milliseconds: 160));
    if (isClosed) return false;

    final next = state.copyWith(
      isAuthenticated: false,
      isLoading: false,
      codeSent: false,
      pendingOtp: normalized,
      clearError: true,
    );
    emit(next);
    return true;
  }

  /// Finalizes authentication after `PermissionsPrivacyScreen` / `OnboardingScreen`.
  Future<void> completeOnboardingAuthentication({UserRole? role}) async {
    if (isClosed) return;
    final next = state.copyWith(
      isAuthenticated: true,
      role: role ?? state.role,
      clearError: true,
    );
    await _activateAuthenticatedSession(next);
  }

  void switchActiveRole(UserRole targetRole) {
    final switchedName = targetRole == UserRole.family
        ? 'فاطمة حسن'
        : 'الحجة نادية سعيد';
    final switchedId = targetRole == UserRole.family
        ? 'caregiver_fatima'
        : 'elder_nadia';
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
      _socketCubit?.reconnectWithToken();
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

  /// Resets password via `POST /api/auth/reset-password` (using `reset_token` / OTP).
  Future<bool> resetPassword({
    required String newPassword,
    required String confirmPassword,
    bool isArabic = true,
  }) async {
    if (state.isLoading) return false;
    if (!Validators.isValidPassword(newPassword, minLength: 8)) {
      emit(
        state.copyWith(
          error: isArabic
              ? 'يجب أن تكون كلمة المرور ٨ أحرف على الأقل'
              : 'Password must be at least 8 characters',
        ),
      );
      return false;
    }
    if (newPassword != confirmPassword) {
      emit(
        state.copyWith(
          error: isArabic
              ? 'كلمتا المرور غير متطابقتين'
              : 'Passwords do not match',
        ),
      );
      return false;
    }
    emit(state.copyWith(isLoading: true, clearError: true));

    final phone = Validators.normalizePhoneDigits(
      state.pendingPhone.isNotEmpty ? state.pendingPhone : state.userPhone,
    );

    if (_apiClient != null && _apiClient.isLiveConfigured) {
      final res = await _apiClient.resetPasswordRemote(
        phone: phone,
        newPassword: newPassword,
        resetToken: state.resetToken,
        otp: state.pendingOtp.isNotEmpty ? state.pendingOtp : null,
        isArabic: isArabic,
      );
      if (isClosed) return false;
      var failed = false;
      AuthState? updatedSession;
      res.fold(
        onSuccess: (json) {
          updatedSession = _parseRemoteSession(
            json,
            fallbackRole: state.role,
            fallbackPhone: state.pendingPhone.isNotEmpty
                ? state.pendingPhone
                : state.userPhone,
            markAuthenticated: true,
          ).copyWith(clearResetToken: true, pendingOtp: '');
        },
        onFailure: (failure) {
          failed = true;
          emit(state.copyWith(isLoading: false, error: failure.message));
        },
      );
      if (failed) return false;
      if (updatedSession != null) {
        await _activateAuthenticatedSession(updatedSession!);
        return true;
      }
    }

    await Future<void>.delayed(const Duration(milliseconds: 160));
    if (isClosed) return false;
    final next = state.copyWith(
      isAuthenticated: true,
      isLoading: false,
      codeSent: false,
      clearResetToken: true,
      pendingOtp: '',
      clearError: true,
    );
    await _activateAuthenticatedSession(next);
    return true;
  }

  /// Ordered logout: API `POST /api/auth/logout` with JWT FIRST ->
  /// unregister push device -> disconnect socket -> reset all repositories ->
  /// clear secure storage & session -> emit unauthenticated `AuthState`.
  Future<void> logout() async {
    if (_apiClient != null && _apiClient.isLiveConfigured) {
      try {
        await _apiClient.logoutRemote(refreshToken: state.refreshToken);
      } catch (_) {}
    }
    try {
      await _pushDeviceService?.unregisterCurrentDevice();
    } catch (_) {}
    _socketCubit?.disconnect();
    try {
      await _onSessionCleared?.call();
    } catch (_) {}
    await _repository.clearSession();
    _pendingRegisterPassword = '';
    if (!isClosed) {
      emit(const AuthState());
    }
  }
}
