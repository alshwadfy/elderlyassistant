import 'package:equatable/equatable.dart';

enum UserRole { elder, family }

class AuthState extends Equatable {
  const AuthState({
    this.isAuthenticated = false,
    this.role = UserRole.elder,
    this.userId = 'elder_hassan',
    this.userName = 'حسن إبراهيم',
    this.userEmail = '',
    this.userPhone = '0100 123 4567',
    this.homeAddress = '14 شارع الجلاء، مصر الجديدة، القاهرة',
    this.authToken,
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
  final bool isLoading;
  final String? error;
  final bool codeSent;
  final String pendingPhone;
  final String pendingEmail;

  String get firstName {
    final trimmed = userName.trim();
    if (trimmed.isEmpty) return 'حسن';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  String get initials {
    final parts = userName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'ح';
    final firstChar = String.fromCharCode(parts.first.runes.first);
    if (parts.length == 1) return firstChar;
    final secondChar = String.fromCharCode(parts[1].runes.first);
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
    isLoading,
    error,
    codeSent,
    pendingPhone,
    pendingEmail,
  ];
}
