import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/rafiq_sky_header.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../domain/entities/auth_session.dart';
import '../cubit/auth_cubit.dart';
import 'login_form_screen.dart';
import 'verify_code_screen.dart';

/// Figma v4 (`223:166`) Dual-Role Phone Registration Screen (`إنشاء حساب`).
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _agreedToTerms = true;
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
    _nameController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submitRegister() async {
    final l10n = context.l10n;
    if (!_agreedToTerms) {
      try {
        unawaited(context.read<VibrationService>().warning());
      } catch (_) {}
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.mustAcceptPrivacy)));
      return;
    }

    final ok = await context.read<AuthCubit>().register(
      name: _nameController.text,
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

    await SafeNavigator.push(context, const VerifyCodeScreen());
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
            title: l10n.createAccountTitle,
            subtitle: l10n.createAccountSub,
            showSosPill: false,
            height: 152,
            onBack: () => Navigator.of(context).maybePop(),
            backLabel: l10n.back,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.whoIsAccountFor,
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Figma v4 Dual Account Type Cards (`223:186` & `223:196`)
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _AccountTypeCard(
                            title: l10n.roleElder,
                            subtitle: l10n.roleElderSub,
                            icon: Icons.person_outline_rounded,
                            isSelected: _selectedRole == UserRole.elder,
                            onTap: () =>
                                setState(() => _selectedRole = UserRole.elder),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _AccountTypeCard(
                            title: l10n.roleFamily,
                            subtitle: l10n.roleFamilySub,
                            icon: Icons.groups_outlined,
                            isSelected: _selectedRole == UserRole.family,
                            onTap: () =>
                                setState(() => _selectedRole = UserRole.family),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  _FieldLabel(text: l10n.fullNameLabel),
                  const SizedBox(height: 6),
                  TextField(
                    key: const Key('register_name_field'),
                    controller: _nameController,
                    textInputAction: TextInputAction.next,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: _selectedRole == UserRole.family
                          ? (l10n.isArabic ? 'فاطمة أحمد' : 'Fatima Ahmed')
                          : l10n.fullNameHint,
                      prefixIcon: Icon(
                        Icons.person_outline_rounded,
                        color: c.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  _FieldLabel(text: l10n.phoneLabel),
                  const SizedBox(height: 6),
                  TextField(
                    key: const Key('register_phone_field'),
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
                  const SizedBox(height: 14),

                  _FieldLabel(text: l10n.passwordLabel),
                  const SizedBox(height: 6),
                  TextField(
                    key: const Key('register_password_field'),
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submitRegister(),
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: l10n.passwordMinEightHint,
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

                  Material(
                    type: MaterialType.transparency,
                    child: CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _agreedToTerms,
                      activeColor: c.primary,
                      onChanged: (val) {
                        setState(() => _agreedToTerms = val ?? false);
                      },
                      title: Text(
                        l10n.agreePrivacyTerms,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                  ),

                  if (auth.error != null) ...[
                    RafiqFrostedCard(
                      padding: const EdgeInsets.all(12),
                      backgroundColor: c.emergencySurface,
                      borderColor: c.emergencyBorder,
                      borderRadius: 16,
                      child: Text(
                        auth.error!,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: c.emergency,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  RafiqGradientButton(
                    label: auth.isLoading
                        ? l10n.creatingAccount
                        : l10n.createAccountButton,
                    icon: Icons.person_add_alt_1_rounded,
                    isLoading: auth.isLoading,
                    haptic: HapticPattern.tap,
                    onAsyncPressed: _submitRegister,
                  ),
                  const SizedBox(height: 10),

                  Center(
                    child: TextButton(
                      onPressed: () {
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute(
                            builder: (_) => const LoginFormScreen(),
                          ),
                        );
                      },
                      child: Text(
                        l10n.alreadyHaveAccount,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: c.primary,
                        ),
                      ),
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

class _AccountTypeCard extends StatelessWidget {
  const _AccountTypeCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;

    return RafiqFrostedCard(
      padding: const EdgeInsets.all(14),
      backgroundColor: isSelected
          ? (c.isDark
                ? c.primaryContainer
                : const Color(0xFFDCE8FF).withValues(alpha: 0.82))
          : null,
      borderColor: isSelected ? c.primary : null,
      borderWidth: isSelected ? 2.0 : null,
      onTap: onTap,
      semanticLabel: '$title · $subtitle',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: c.isDark ? c.surfaceVariant : const Color(0xFFEDE9FE),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  color: c.isDark ? c.primaryLight : const Color(0xFF5B21B6),
                  size: 22,
                ),
              ),
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: isSelected
                      ? c.primary
                      : c.primary.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: isSelected
                    ? const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 16,
                      )
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: c.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w800,
        color: context.rafiqColors.textPrimary,
      ),
    );
  }
}
