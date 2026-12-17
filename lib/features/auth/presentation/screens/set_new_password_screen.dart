import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/rafiq_sky_header.dart';
import '../../../family/presentation/screens/family_shell_screen.dart';
import '../../../home/presentation/screens/elder_shell_screen.dart';
import '../../domain/entities/auth_session.dart';
import '../cubit/auth_cubit.dart';

/// Set New Password Screen (Figma Final `1411:6504` `كلمة مرور جديدة`).
///
/// Reached after verifying the 6-digit recovery SMS OTP (`VerifyCodeScreen(isPasswordReset: true)`).
class SetNewPasswordScreen extends StatefulWidget {
  const SetNewPasswordScreen({super.key});

  @override
  State<SetNewPasswordScreen> createState() => _SetNewPasswordScreenState();
}

class _SetNewPasswordScreenState extends State<SetNewPasswordScreen> {
  final TextEditingController _newPasswordCtrl = TextEditingController();
  final TextEditingController _confirmCtrl = TextEditingController();
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  String? _localError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AuthCubit>().clearError();
    });
  }

  @override
  void dispose() {
    _newPasswordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = context.l10n;
    final newPass = _newPasswordCtrl.text;
    final confirmPass = _confirmCtrl.text;

    if (newPass.trim().length < 8) {
      setState(() {
        _localError = l10n.isArabic
            ? 'يجب أن تكون كلمة المرور 8 أحرف على الأقل'
            : 'Password must be at least 8 characters';
      });
      return;
    }
    if (newPass != confirmPass) {
      setState(() {
        _localError = l10n.isArabic
            ? 'كلمتا المرور غير متطابقتين'
            : 'Passwords do not match';
      });
      return;
    }
    setState(() => _localError = null);

    final cubit = context.read<AuthCubit>();
    final ok = await cubit.resetPassword(
      newPassword: newPass,
      confirmPassword: confirmPass,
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

    final role = cubit.state.role;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => role == UserRole.family
            ? const FamilyShellScreen()
            : const ElderShellScreen(),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final auth = context.watch<AuthCubit>().state;
    final displayError = _localError ?? auth.error;

    return RafiqMeshScaffold(
      body: Column(
        children: [
          RafiqSkyHeader(
            title: l10n.isArabic ? 'كلمة مرور جديدة' : 'Set New Password',
            showSosPill: false,
            height: 150,
            onBack: () => Navigator.of(context).maybePop(),
            backLabel: l10n.back,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: c.successSurface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: c.successBorder),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.verified_rounded,
                          size: 18,
                          color: c.success,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          l10n.isArabic
                              ? 'تم التحقق من الكود · جاهز للحفظ'
                              : 'Code verified · Ready to save',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: c.success,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  Text(
                    l10n.isArabic ? 'كلمة المرور الجديدة' : 'New Password',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const Key('new_password_field'),
                    controller: _newPasswordCtrl,
                    obscureText: _obscureNew,
                    textInputAction: TextInputAction.next,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: l10n.passwordPolicyHint,
                      prefixIcon: Icon(
                        Icons.lock_outline_rounded,
                        color: c.primary,
                      ),
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setState(() => _obscureNew = !_obscureNew),
                        icon: Icon(
                          _obscureNew
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: c.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  Text(
                    l10n.isArabic
                        ? 'تأكيد كلمة المرور'
                        : 'Confirm New Password',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const Key('confirm_password_field'),
                    controller: _confirmCtrl,
                    obscureText: _obscureConfirm,
                    onSubmitted: (_) => _submit(),
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: l10n.isArabic
                          ? 'أعد كتابة كلمة المرور'
                          : 'Re-enter password',
                      prefixIcon: Icon(
                        Icons.lock_reset_rounded,
                        color: c.primary,
                      ),
                      suffixIcon: IconButton(
                        onPressed: () => setState(
                          () => _obscureConfirm = !_obscureConfirm,
                        ),
                        icon: Icon(
                          _obscureConfirm
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: c.textSecondary,
                        ),
                      ),
                    ),
                  ),

                  if (displayError != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      displayError,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: c.emergency,
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),

                  RafiqGradientButton(
                    key: const Key('save_new_password_btn'),
                    label: l10n.isArabic
                        ? 'حفظ كلمة المرور والدخول'
                        : 'Save Password & Sign In',
                    icon: Icons.check_circle_outline_rounded,
                    height: 58,
                    isLoading: auth.isLoading,
                    haptic: HapticPattern.confirm,
                    onAsyncPressed: _submit,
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
