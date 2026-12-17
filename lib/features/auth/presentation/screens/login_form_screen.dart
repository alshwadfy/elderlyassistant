import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/rafiq_sky_header.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../family/presentation/screens/family_shell_screen.dart';
import '../../../home/presentation/screens/elder_shell_screen.dart';
import '../../domain/entities/auth_session.dart';
import '../cubit/auth_cubit.dart';
import 'forgot_password_screen.dart';
import 'register_screen.dart';

/// Figma v4 (`223:52`) Phone-First Sign-In Screen (`تسجيل الدخول`).
class LoginFormScreen extends StatefulWidget {
  const LoginFormScreen({super.key});

  @override
  State<LoginFormScreen> createState() => _LoginFormScreenState();
}

class _LoginFormScreenState extends State<LoginFormScreen> {
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;
  late UserRole _selectedRole;

  @override
  void initState() {
    super.initState();
    final cubit = context.read<AuthCubit>();
    _selectedRole = cubit.state.role;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) cubit.clearError();
    });
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _fillDemoForRole(UserRole role) {
    _phoneController.text = role == UserRole.family
        ? '0100 234 5678'
        : '0100 123 4567';
    _passwordController.text = 'Rafiq2026!';
    context.read<AuthCubit>().clearError();
  }

  Future<void> _submitLogin() async {
    final l10n = context.l10n;
    final ok = await context.read<AuthCubit>().loginWithPhone(
      phone: _phoneController.text,
      password: _passwordController.text,
      role: _selectedRole,
      isArabic: l10n.isArabic,
    );
    if (!mounted) return;
    if (!ok) {
      try {
        unawaited(context.read<VibrationService>().warning());
      } catch (_) {}
      return;
    }
    try {
      unawaited(context.read<VibrationService>().confirm());
    } catch (_) {}

    final resolvedRole = context.read<AuthCubit>().state.role;
    final Widget target = resolvedRole == UserRole.family
        ? const FamilyShellScreen()
        : const ElderShellScreen();

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => target),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final auth = context.watch<AuthCubit>().state;

    return RafiqMeshScaffold(
      body: Column(
        children: [
          RafiqSkyHeader(
            title: l10n.landingLoginCta,
            subtitle: l10n.loginSubtitle,
            showSosPill: false,
            height: 156,
            onBack: () => Navigator.of(context).maybePop(),
            backLabel: l10n.back,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Role selector (`كبير السن` | `فرد من العائلة`)
                  RafiqSegmentedControl<UserRole>(
                    selected: _selectedRole,
                    segments: [
                      (UserRole.elder, l10n.roleElder, Icons.person_rounded),
                      (UserRole.family, l10n.roleFamily, Icons.groups_rounded),
                    ],
                    onChanged: (role) {
                      setState(() => _selectedRole = role);
                      context.read<AuthCubit>().selectRole(role);
                    },
                  ),
                  const SizedBox(height: 18),

                  // Field 1: Phone Number (`رقم الهاتف`)
                  Text(
                    l10n.phoneLabel,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const Key('login_phone_field'),
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: l10n.phoneHint,
                      prefixIcon: Icon(Icons.phone_outlined, color: c.primary),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Field 2: Password (`كلمة المرور`)
                  Text(
                    l10n.passwordLabel,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const Key('login_password_field'),
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submitLogin(),
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: l10n.passwordHint,
                      prefixIcon: Icon(
                        Icons.lock_outline_rounded,
                        color: c.primary,
                      ),
                      suffixIcon: IconButton(
                        tooltip: _obscurePassword
                            ? l10n.showPassword
                            : l10n.hidePassword,
                        onPressed: () {
                          setState(() => _obscurePassword = !_obscurePassword);
                        },
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          color: c.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(
                        onPressed: () => SafeNavigator.push(
                          context,
                          const ForgotPasswordScreen(),
                        ),
                        child: Text(
                          l10n.forgotPassword,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: c.primary,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => _fillDemoForRole(_selectedRole),
                        icon: const Icon(Icons.auto_fix_high_rounded, size: 16),
                        label: Text(
                          l10n.fillDemoAccount,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),

                  if (auth.error != null) ...[
                    const SizedBox(height: 6),
                    RafiqFrostedCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      backgroundColor: c.emergencySurface,
                      borderColor: c.emergencyBorder,
                      borderRadius: 16,
                      child: Row(
                        children: [
                          Icon(
                            Icons.error_outline_rounded,
                            color: c.emergency,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              auth.error!,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: c.emergency,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ] else
                    const SizedBox(height: 8),

                  // Primary Gradient CTA (`تسجيل الدخول`)
                  RafiqGradientButton(
                    label: auth.isLoading ? l10n.signingIn : l10n.signInButton,
                    isLoading: auth.isLoading,
                    haptic: HapticPattern.tap,
                    onAsyncPressed: _submitLogin,
                  ),
                  const SizedBox(height: 14),

                  Center(
                    child: TextButton(
                      onPressed: () {
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute(
                            builder: (_) => const RegisterScreen(),
                          ),
                        );
                      },
                      child: Text(
                        l10n.newHereRegister,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: c.primary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  RafiqFrostedCard(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.verified_user_outlined,
                          color: c.primary,
                          size: 26,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.noPasswordShareTitle,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  color: c.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                l10n.noPasswordShareDesc,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: c.textSecondary,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
