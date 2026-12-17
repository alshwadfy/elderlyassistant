import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/utils/arabic_digits.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/rafiq_sky_header.dart';
import '../cubit/auth_cubit.dart';
import 'permissions_privacy_screen.dart';
import 'set_new_password_screen.dart';

/// Figma v4 (`223:238`) 6-Digit SMS Phone Verification Screen (`تأكيد رقم الهاتف`).
///
/// Renders the 6 frosted LTR digit boxes from Figma while driving input through
/// a single accessible `TextField` so paste, screen readers, and widget tests
/// work reliably without focus-jumping race conditions.
class VerifyCodeScreen extends StatefulWidget {
  const VerifyCodeScreen({super.key, this.isPasswordReset = false});

  final bool isPasswordReset;

  @override
  State<VerifyCodeScreen> createState() => _VerifyCodeScreenState();
}

class _VerifyCodeScreenState extends State<VerifyCodeScreen> {
  final TextEditingController _codeController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  Timer? _resendTimer;
  int _secondsLeft = 42;

  @override
  void initState() {
    super.initState();
    _startResendCountdown();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AuthCubit>().clearError();
    });
  }

  void _startResendCountdown() {
    _resendTimer?.cancel();
    setState(() => _secondsLeft = 42);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsLeft > 0) {
        setState(() => _secondsLeft--);
      } else {
        timer.cancel();
      }
    });
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _codeController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final l10n = context.l10n;
    final ok = await context.read<AuthCubit>().verifyCode(
      _codeController.text,
      isArabic: l10n.isArabic,
      isPasswordReset: widget.isPasswordReset,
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
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => widget.isPasswordReset
            ? const SetNewPasswordScreen()
            : const PermissionsPrivacyScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final auth = context.watch<AuthCubit>().state;
    final rawPhone = auth.pendingPhone.isNotEmpty
        ? auth.pendingPhone
        : auth.userPhone;
    final maskedTarget = Validators.maskPhoneForDisplay(rawPhone);
    final mmSs = '00:${_secondsLeft.toString().padLeft(2, '0')}';

    return RafiqMeshScaffold(
      body: Column(
        children: [
          RafiqSkyHeader(
            title: l10n.verifyPhoneTitle,
            showSosPill: false,
            height: 150,
            onBack: () => Navigator.of(context).maybePop(),
            backLabel: l10n.back,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: c.isDark
                            ? c.primaryContainer
                            : const Color(0xFFE0F2FE),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.phone_android_rounded,
                        size: 34,
                        color: c.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    l10n.verifyCodeSentSub(l10n.digits(maskedTarget)),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 18),

                  // 6 Frosted OTP Boxes + Accessible Backing TextField
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _codeController,
                    builder: (context, value, _) {
                      final ascii = ArabicDigits.toWesternDigits(
                        value.text.trim(),
                      );
                      return Column(
                        children: [
                          GestureDetector(
                            onTap: _focusNode.requestFocus,
                            child: Directionality(
                              textDirection: TextDirection.ltr,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: List.generate(6, (idx) {
                                  final char = idx < ascii.length
                                      ? ascii[idx]
                                      : '';
                                  final isActive =
                                      idx == ascii.length ||
                                      (ascii.length == 6 && idx == 5);
                                  return Container(
                                    width: 46,
                                    height: 58,
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: isActive
                                          ? c.primaryContainer
                                          : (c.isDark
                                                ? c.surface
                                                : Colors.white.withValues(
                                                    alpha: 0.72,
                                                  )),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: isActive
                                            ? c.primary
                                            : c.cardBorder,
                                        width: isActive ? 2.0 : 1.4,
                                      ),
                                    ),
                                    child: Text(
                                      char.isEmpty ? '' : l10n.digits(char),
                                      style: TextStyle(
                                        fontSize: 24,
                                        fontWeight: FontWeight.w800,
                                        color: c.primary,
                                      ),
                                    ),
                                  );
                                }),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: 220,
                            child: TextField(
                              key: const Key('otp_code_field'),
                              controller: _codeController,
                              focusNode: _focusNode,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'[0-9٠-٩]'),
                                ),
                              ],
                              textAlign: TextAlign.center,
                              maxLength: 6,
                              onSubmitted: (_) => _verify(),
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: c.textPrimary,
                              ),
                              decoration: InputDecoration(
                                hintText: l10n.verifyCodeHint,
                                counterText: '',
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),

                  if (auth.error != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      auth.error!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: c.emergency,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),

                  if (_secondsLeft > 0)
                    Text(
                      l10n.resendInSeconds(l10n.digits(mmSs)),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: c.textSecondary,
                      ),
                    )
                  else
                    Center(
                      child: TextButton.icon(
                        onPressed: () async {
                          final ok = await context
                              .read<AuthCubit>()
                              .resendVerificationCode(
                                isPasswordReset: widget.isPasswordReset,
                                isArabic: l10n.isArabic,
                              );
                          if (!context.mounted) return;
                          if (ok) {
                            _startResendCountdown();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(l10n.codeResentSnack)),
                            );
                          }
                        },
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: Text(l10n.resendCode),
                      ),
                    ),
                  const SizedBox(height: 16),

                  RafiqGradientButton(
                    label: auth.isLoading ? l10n.verifying : l10n.verifySubmit,
                    icon: Icons.check_rounded,
                    isLoading: auth.isLoading,
                    haptic: HapticPattern.tap,
                    onAsyncPressed: _verify,
                  ),
                  const SizedBox(height: 10),

                  SizedBox(
                    height: 52,
                    child: TextButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      child: Text(
                        l10n.changePhoneNumber,
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: c.textSecondary,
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
