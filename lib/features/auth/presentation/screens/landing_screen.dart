import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/rafiq_logo.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../settings/presentation/cubit/app_settings_cubit.dart';
import 'intro_onboarding_screen.dart';
import 'login_form_screen.dart';
import 'onboarding_screen.dart';
import 'register_screen.dart';

/// Figma v4 (`223:4` & `223:1855`) Frosted-Sky Landing Screen.
class LandingScreen extends StatelessWidget {
  const LandingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final topPad = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: c.background,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (!c.isDark)
            Image.asset(
              'assets/images/rafiq_landing_day_sky.jpg',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const _FallbackDaySky(),
            )
          else
            const _NightLandingBackdrop(),
          SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(18, topPad > 0 ? 8 : 14, 18, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _LandingUtilityPill(
                        icon: Icons.language_rounded,
                        label: l10n.switchLanguageShort,
                        onTap: () =>
                            context.read<AppSettingsCubit>().toggleLocale(),
                      ),
                      _LandingUtilityPill(
                        icon: c.isDark
                            ? Icons.nightlight_round
                            : Icons.wb_sunny_rounded,
                        iconColor: c.isDark
                            ? const Color(0xFFF5E5AD)
                            : const Color(0xFFF59E0B),
                        label: '${l10n.digits(24)}°',
                        onTap: () =>
                            context.read<AppSettingsCubit>().toggleTheme(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),

                  const Center(child: RafiqHeroLogo(width: 158)),
                  const SizedBox(height: 14),

                  Text(
                    l10n.welcomeTitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      color: c.textPrimary,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Center(
                    child: SizedBox(
                      width: 196,
                      height: 10,
                      child: CustomPaint(
                        painter: _CurvedUnderlinePainter(
                          start: c.brandGradientStart,
                          end: c.brandGradientEnd,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  Text(
                    l10n.welcomeSubtitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: c.textSecondary,
                      height: 1.55,
                    ),
                  ),
                  const SizedBox(height: 16),

                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _FrostedFeatureTile(
                            icon: Icons.mic_none_rounded,
                            title: l10n.landingVoiceTitle,
                            subtitle: l10n.landingVoiceSub,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _FrostedFeatureTile(
                            icon: Icons.medication_outlined,
                            title: l10n.landingMedsTitle,
                            subtitle: l10n.landingMedsSub,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _FrostedFeatureTile(
                            icon: Icons.groups_outlined,
                            title: l10n.landingFamilyTitle,
                            subtitle: l10n.landingFamilySub,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),

                  RafiqGradientButton(
                    label: l10n.landingLoginCta,
                    icon: Icons.lock_outline_rounded,
                    height: 58,
                    borderRadius: 28,
                    onPressed: () =>
                        SafeNavigator.push(context, const LoginFormScreen()),
                  ),
                  const SizedBox(height: 12),

                  RafiqFrostedCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    borderRadius: 28,
                    borderColor: c.primary,
                    borderWidth: 1.8,
                    semanticLabel: l10n.landingRegisterCta,
                    onTap: () =>
                        SafeNavigator.push(context, const RegisterScreen()),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.person_add_alt_1_outlined,
                          size: 20,
                          color: c.primary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          l10n.landingRegisterCta,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),

                  Center(
                    child: TextButton.icon(
                      onPressed: () =>
                          SafeNavigator.push(context, const OnboardingScreen()),
                      icon: Icon(
                        Icons.record_voice_over_rounded,
                        size: 18,
                        color: c.primary,
                      ),
                      label: Text(
                        l10n.quickStartAssistant,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: c.primary,
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: SizedBox(
                      height: 48,
                      child: TextButton.icon(
                        key: const Key('landing_tour_btn'),
                        onPressed: () => SafeNavigator.push(
                          context,
                          const IntroOnboardingScreen(),
                        ),
                        icon: Icon(
                          Icons.explore_outlined,
                          size: 18,
                          color: c.textSecondary,
                        ),
                        label: Text(
                          l10n.isArabic ? 'تعرّف على رفيق' : 'Tour Rafiq',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: c.textSecondary,
                          ),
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

class _LandingUtilityPill extends StatelessWidget {
  const _LandingUtilityPill({
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    return SafeTap(
      minHeight: 48,
      borderRadius: BorderRadius.circular(24),
      semanticLabel: label,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 46),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: c.frostedSurface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: c.frostedBorder, width: 1.2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: iconColor ?? c.primary),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: c.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FrostedFeatureTile extends StatelessWidget {
  const _FrostedFeatureTile({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
      decoration: BoxDecoration(
        color: c.frostedSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.frostedBorder, width: 1.4),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: c.isDark ? 0.25 : 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: c.primary.withValues(alpha: c.isDark ? 0.22 : 0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              size: 22,
              color: c.isDark ? c.primaryLight : c.primary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: c.textPrimary,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: c.textSecondary,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }
}

class _CurvedUnderlinePainter extends CustomPainter {
  const _CurvedUnderlinePainter({required this.start, required this.end});

  final Color start;
  final Color end;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..shader = LinearGradient(
        colors: [start, end],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;

    final path = Path()
      ..moveTo(4, size.height * 0.72)
      ..quadraticBezierTo(
        size.width * 0.5,
        0,
        size.width - 4,
        size.height * 0.65,
      );
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _CurvedUnderlinePainter oldDelegate) =>
      oldDelegate.start != start || oldDelegate.end != end;
}

class _FallbackDaySky extends StatelessWidget {
  const _FallbackDaySky();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFA8D4FF), Color(0xFFE7F2FF), Color(0xFFF0F4FF)],
        ),
      ),
    );
  }
}

class _NightLandingBackdrop extends StatelessWidget {
  const _NightLandingBackdrop();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: const _NightWavesPainter(),
      child: const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0A1124), Color(0xFF0E1730), Color(0xFF15244A)],
          ),
        ),
      ),
    );
  }
}

class _NightWavesPainter extends CustomPainter {
  const _NightWavesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final starPaint = Paint()
      ..color = const Color(0xFFF5E5AD).withValues(alpha: 0.45);
    for (final offset in [
      Offset(size.width * 0.16, size.height * 0.14),
      Offset(size.width * 0.82, size.height * 0.18),
      Offset(size.width * 0.25, size.height * 0.28),
      Offset(size.width * 0.74, size.height * 0.30),
    ]) {
      canvas.drawCircle(offset, 1.8, starPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
