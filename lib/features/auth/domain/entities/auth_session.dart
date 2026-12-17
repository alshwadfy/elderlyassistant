import 'package:equatable/equatable.dart';

enum UserRole { elder, family }

UserRole parseUserRole(String? raw, {UserRole fallback = UserRole.elder}) {
  return switch (raw?.trim().toLowerCase()) {
    'family' || 'caregiver' => UserRole.family,
    'elder' || 'senior' => UserRole.elder,
    _ => fallback,
  };
}

class AuthState extends Equatable {
  const AuthState({
    this.isAuthenticated = false,
    this.role = UserRole.elder,
    this.userId = 'elder_nadia',
    this.userName = 'الحجة نادية سعيد',
    this.userEmail = '',
    this.userPhone = '0100 123 4567',
    this.homeAddress = 'العجمي (البيطاش)، الإسكندرية',
    this.authToken,
    this.refreshToken,
    this.pairingCode = '482916',
    this.resetToken,
    this.pendingOtp = '',
    this.isLoading = false,
    this.error,
    this.codeSent = false,
    this.pendingPhone = '',
    this.pendingEmail = '',
  });

  final bool isAuthenticated;
  final UserRole role;
  final String userId;
  final String userName;
  final String userEmail;
  final String userPhone;
  final String homeAddress;
  final String? authToken;
  final String? refreshToken;
  final String pairingCode;
  final String? resetToken;
  final String pendingOtp;
  final bool isLoading;
  final String? error;
  final bool codeSent;
  final String pendingPhone;
  final String pendingEmail;

  String get firstName {
    final trimmed = userName.trim();
    if (trimmed.isEmpty) return 'نادية';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length >= 2 &&
        (parts.first == 'الحجة' || parts.first == 'الحاج')) {
      return parts[1];
    }
    return parts.first;
  }

  String get initials {
    final parts = userName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'ن';
    final startIdx =
        (parts.length >= 2 &&
            (parts.first == 'الحجة' || parts.first == 'الحاج'))
        ? 1
        : 0;
    final firstChar = String.fromCharCode(parts[startIdx].runes.first);
    if (parts.length <= startIdx + 1) return firstChar;
    final secondChar = String.fromCharCode(parts[startIdx + 1].runes.first);
    return '$firstChar.$secondChar';
  }

  AuthState copyWith({
    bool? isAuthenticated,
    UserRole? role,
    String? userId,
    String? userName,
    String? userEmail,
    String? userPhone,
    String? homeAddress,
    String? authToken,
    bool clearAuthToken = false,
    String? refreshToken,
    bool clearRefreshToken = false,
    String? pairingCode,
    String? resetToken,
    bool clearResetToken = false,
    String? pendingOtp,
    bool? isLoading,
    String? error,
    bool clearError = false,
    bool? codeSent,
    String? pendingPhone,
    String? pendingEmail,
  }) {
    return AuthState(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      role: role ?? this.role,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      userEmail: userEmail ?? this.userEmail,
      userPhone: userPhone ?? this.userPhone,
      homeAddress: homeAddress ?? this.homeAddress,
      authToken: clearAuthToken ? null : (authToken ?? this.authToken),
      refreshToken: clearRefreshToken
          ? null
          : (refreshToken ?? this.refreshToken),
      pairingCode: pairingCode ?? this.pairingCode,
      resetToken: clearResetToken ? null : (resetToken ?? this.resetToken),
      pendingOtp: pendingOtp ?? this.pendingOtp,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      codeSent: codeSent ?? this.codeSent,
      pendingPhone: pendingPhone ?? this.pendingPhone,
      pendingEmail: pendingEmail ?? this.pendingEmail,
    );
  }

  @override
  List<Object?> get props => [
    isAuthenticated,
    role,
    userId,
    userName,
    userEmail,
    userPhone,
    homeAddress,
    authToken,
    refreshToken,
    pairingCode,
    resetToken,
    pendingOtp,
    isLoading,
    error,
    codeSent,
    pendingPhone,
    pendingEmail,
  ];
}
