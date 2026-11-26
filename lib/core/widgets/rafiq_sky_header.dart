import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../features/emergency/presentation/screens/emergency_screen.dart';
import '../../features/settings/presentation/cubit/app_settings_cubit.dart';
import '../l10n/app_localizations.dart';
import '../services/vibration_service.dart';
import '../theme/rafiq_colors.dart';
import 'safe_tap.dart';

/// Unified Signature Sky Header matching Figma v4 (`223:2`):
/// - Day: soft sunlit sky gradient + subtle clouds (`#CBE4FF` -> transparent)
/// - Night: deep moonlit navy sky + stars (`#0A1329` -> `#1D3363`)
/// - Emergency: red SOS gradient (`#E11D48` -> `#BE123C`), NO weather/SOS pill
/// - Top bar: Weather (`24° ☀`) or Back (`رجوع >`) on start + Red SOS pill
///   (`أحتاج مساعدة (!)`) on end across Elder screens (`showSosPill: true`).
class RafiqSkyHeader extends StatelessWidget {
  const RafiqSkyHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onBack,
    this.backLabel,
    this.trailingAction,
    this.isEmergency = false,
    this.showSosPill = true,
    this.onSosTap,
    this.height = 172,
    this.bottomChild,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final String? backLabel;
  final Widget? trailingAction;
  final bool isEmergency;
  final bool showSosPill;
  final VoidCallback? onSosTap;
  final double height;
  final Widget? bottomChild;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final isDark = c.isDark;
    context.select<AppSettingsCubit, ThemeMode>(
      (cubit) => cubit.state.themeMode,
    );

    final Gradient skyGradient;
    if (isEmergency) {
      skyGradient = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? const [Color(0xFFBE123C), Color(0xFF881337)]
            : const [Color(0xFFE11D48), Color(0xFFF43F5E)],
      );
    } else {
      skyGradient = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: isDark
            ? [c.skyTop, c.skyMid, c.skyBottom.withValues(alpha: 0.0)]
            : [
                const Color(0xFFCBE4FF),
                const Color(0xFFDCEEFF),
                const Color(0x00DCEEFF),
              ],
      );
    }

    final titleColor = (isEmergency || isDark) ? Colors.white : c.textPrimary;
    final subtitleColor = (isEmergency || isDark)
        ? Colors.white.withValues(alpha: 0.90)
        : c.textSecondary;

    return Container(
      width: double.infinity,
      constraints: BoxConstraints(minHeight: height),
      decoration: BoxDecoration(
        gradient: skyGradient,
        borderRadius: isEmergency
            ? const BorderRadius.only(
                bottomLeft: Radius.circular(34),
                bottomRight: Radius.circular(34),
              )
            : null,
        boxShadow: isEmergency
            ? [
                BoxShadow(
                  color: const Color(0xFFE11D48).withValues(alpha: 0.28),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                ),
              ]
            : const [],
      ),
      child: ClipRRect(
        borderRadius: isEmergency
            ? const BorderRadius.only(
                bottomLeft: Radius.circular(34),
                bottomRight: Radius.circular(34),
              )
            : BorderRadius.zero,
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _SkyScenePainter(
                  isDark: isDark,
                  isEmergency: isEmergency,
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  12,
                  20,
                  bottomChild != null ? 14 : 16,
                ),
                child: Column(
                  crossAxisAlignment: isEmergency
                      ? CrossAxisAlignment.center
                      : CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isEmergency) ...[
                      if (onBack != null)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: _HeaderPillButton(
                            icon: Icons.arrow_back_ios_new_rounded,
                            label: backLabel ?? l10n.back,
                            isDarkOverlay: true,
                            onTap: onBack!,
                          ),
                        ),
                      const SizedBox(height: 6),
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.22),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.error_outline_rounded,
                          color: Colors.white,
                          size: 30,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 27,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          height: 1.2,
                        ),
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitle!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: subtitleColor,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ] else ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (onBack != null)
                            _HeaderPillButton(
                              icon: Icons.arrow_back_ios_new_rounded,
                              label: backLabel ?? l10n.homeTab,
                              isDarkOverlay: isDark,
                              onTap: onBack!,
                            )
                          else
                            _WeatherThemePill(isDark: isDark, l10n: l10n),
                          if (trailingAction != null)
                            trailingAction!
                          else if (showSosPill)
                            _TopSosPill(
                              label: l10n.emergencyButton,
                              onTap:
                                  onSosTap ??
                                  () => SafeNavigator.push(
                                    context,
                                    const EmergencyScreen(),
                                  ),
                            )
                          else if (onBack != null)
                            _WeatherThemePill(isDark: isDark, l10n: l10n)
                          else
                            const SizedBox(width: 48),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 27,
                          fontWeight: FontWeight.w800,
                          color: titleColor,
                          height: 1.2,
                        ),
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitle!,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: subtitleColor,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ],
                    if (bottomChild != null) ...[
                      const SizedBox(height: 12),
                      bottomChild!,
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopSosPill extends StatelessWidget {
  const _TopSosPill({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SafeTap(
      minHeight: 48,
      minWidth: 112,
      borderRadius: BorderRadius.circular(24),
      haptic: HapticPattern.sosTick,
      semanticLabel: label,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFE11D48),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFE11D48).withValues(alpha: 0.28),
              blurRadius: 12,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 20,
              color: Colors.white,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeatherThemePill extends StatelessWidget {
  const _WeatherThemePill({required this.isDark, required this.l10n});

  final bool isDark;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    return SafeTap(
      minHeight: 48,
      minWidth: 84,
      borderRadius: BorderRadius.circular(24),
      semanticLabel: isDark ? 'Switch to Day theme' : 'Switch to Night theme',
      onTap: () => context.read<AppSettingsCubit>().toggleTheme(),
      child: Container(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 82),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: 0.16)
              : Colors.white.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isDark ? Colors.white.withValues(alpha: 0.25) : Colors.white,
            width: 1.2,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isDark ? Icons.nightlight_round : Icons.wb_sunny_rounded,
              size: 19,
              color: isDark ? const Color(0xFFF5E5AD) : const Color(0xFFF59E0B),
            ),
            const SizedBox(width: 6),
            Text(
              '${l10n.digits(24)}°',
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : c.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderPillButton extends StatelessWidget {
  const _HeaderPillButton({
    required this.icon,
    required this.label,
    required this.isDarkOverlay,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isDarkOverlay;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    return SafeTap(
      minHeight: 48,
      minWidth: 84,
      borderRadius: BorderRadius.circular(24),
      semanticLabel: label,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 84),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isDarkOverlay
              ? Colors.white.withValues(alpha: 0.18)
              : Colors.white.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isDarkOverlay
                ? Colors.white.withValues(alpha: 0.28)
                : Colors.white,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color: isDarkOverlay ? Colors.white : c.textPrimary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: isDarkOverlay ? Colors.white : c.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SkyScenePainter extends CustomPainter {
  const _SkyScenePainter({required this.isDark, required this.isEmergency});

  final bool isDark;
  final bool isEmergency;

  @override
  void paint(Canvas canvas, Size size) {
    if (isEmergency) return;

    if (isDark) {
      final starPaint = Paint()
        ..color = const Color(0xFFF5E5AD).withValues(alpha: 0.60);
      final stars = <Offset>[
        Offset(size.width * 0.15, size.height * 0.28),
        Offset(size.width * 0.34, size.height * 0.20),
        Offset(size.width * 0.56, size.height * 0.34),
        Offset(size.width * 0.78, size.height * 0.24),
        Offset(size.width * 0.88, size.height * 0.44),
      ];
      for (final s in stars) {
        canvas.drawCircle(s, 2.0, starPaint);
      }
      return;
    }

    // Soft Figma v4 white cloud silhouettes
    final cloudPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.76)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.04, size.height * 0.62, 92, 22),
        const Radius.circular(14),
      ),
      cloudPaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.04 + 28, size.height * 0.62),
      16,
      cloudPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.70, size.height * 0.54, 88, 20),
        const Radius.circular(14),
      ),
      cloudPaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.70 + 30, size.height * 0.54),
      14,
      cloudPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _SkyScenePainter oldDelegate) {
    return oldDelegate.isDark != isDark ||
        oldDelegate.isEmergency != isEmergency;
  }
}
