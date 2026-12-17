import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/rafiq_sky_header.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../cubit/auth_cubit.dart';
import 'verify_code_screen.dart';

/// Figma v4 (`223:134`) Phone SMS Password Recovery Screen (`استعادة كلمة المرور`).
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final TextEditingController _phoneController = TextEditingController();
  bool _sent = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AuthCubit>().clearError();
    });
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _sendRecoveryCode() async {
    final l10n = context.l10n;
    final ok = await context.read<AuthCubit>().sendPasswordReset(
      _phoneController.text,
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
    setState(() => _sent = true);
    await SafeNavigator.push(
      context,
      const VerifyCodeScreen(isPasswordReset: true),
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
            title: l10n.forgotPasswordTitle,
            showSosPill: false,
            height: 150,
            onBack: () => Navigator.of(context).maybePop(),
            backLabel: l10n.back,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.forgotPasswordSub,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: c.textSecondary,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 18),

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
                    key: const Key('forgot_phone_field'),
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    onSubmitted: (_) => _sendRecoveryCode(),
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

                  if (auth.error != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      auth.error!,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: c.emergency,
                      ),
                    ),
                  ],

                  if (_sent) ...[
                    const SizedBox(height: 14),
                    RafiqFrostedCard(
                      padding: const EdgeInsets.all(14),
                      backgroundColor: c.successSurface,
                      borderColor: c.successBorder,
                      onTap: () => SafeNavigator.push(
                        context,
                        const VerifyCodeScreen(isPasswordReset: true),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.sms_outlined, color: c.success),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              l10n.resetLinkSentMsg,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: c.textPrimary,
                              ),
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded, color: c.success),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),

                  RafiqGradientButton(
                    label: l10n.sendResetCodeBtn,
                    icon: Icons.send_rounded,
                    isLoading: auth.isLoading,
                    haptic: HapticPattern.tap,
                    onAsyncPressed: _sendRecoveryCode,
                  ),
                  const SizedBox(height: 10),

                  SizedBox(
                    height: 52,
                    child: TextButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      child: Text(
                        l10n.backToLogin,
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: c.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  RafiqFrostedCard(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(Icons.shield_outlined, color: c.primary, size: 26),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.openResetSelfTitle,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  color: c.textPrimary,
                                ),
                              ),
                              Text(
                                l10n.openResetSelfDesc,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: c.textSecondary,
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
