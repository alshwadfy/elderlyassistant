import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../theme/rafiq_colors.dart';

/// Full Rafiq (رفيق) Hero Emblem matching Figma `01_landing_day.png` & `02_landing_night.png`.
///
/// Day mode displays the transparent `rafiq_logo_day.png` lockup directly.
/// Night mode composes the transparent `rafiq_bird_mark.webp` with crisp luminous
/// `رفيق · RAFIQ · معك في كل مرحلة` typography so it sits cleanly on dark navy
/// with zero opaque cream box.
class RafiqHeroLogo extends StatelessWidget {
  const RafiqHeroLogo({super.key, this.width = 165});

  final double width;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;

    if (!c.isDark) {
      return Semantics(
        image: true,
        label: '${l10n.brandName} — ${l10n.brandTagline}',
        child: Image.asset(
          'assets/images/rafiq_logo_day.png',
          width: width,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => _NightComposedLogo(width: width),
        ),
      );
    }

    return Semantics(
      image: true,
      label: '${l10n.brandName} — ${l10n.brandTagline}',
      child: _NightComposedLogo(width: width),
    );
  }
}

class _NightComposedLogo extends StatelessWidget {
  const _NightComposedLogo({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          'assets/images/rafiq_bird_mark.webp',
          width: width * 0.72,
          height: width * 0.56,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => Icon(
            Icons.shield_moon_rounded,
            size: width * 0.45,
            color: c.primaryLight,
          ),
        ),
        const SizedBox(height: 6),
        ShaderMask(
          shaderCallback: (bounds) => LinearGradient(
            colors: c.isDark
                ? const [Color(0xFF60A5FA), Color(0xFFA78BFA)]
                : [c.brandGradientStart, c.brandGradientEnd],
          ).createShader(bounds),
          child: const Text(
            'رفيق',
            style: TextStyle(
              fontSize: 38,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              height: 1.05,
            ),
          ),
        ),
        Text(
          'R A F I Q',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            letterSpacing: 3.5,
            color: c.isDark ? const Color(0xFF93C5FD) : c.primary,
          ),
        ),
        const SizedBox(height: 2),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 24,
              height: 1.5,
              color: c.isDark ? const Color(0xFF60A5FA) : c.primary,
            ),
            const SizedBox(width: 8),
            Text(
              l10n.brandTagline,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: c.textSecondary,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 24,
              height: 1.5,
              color: c.isDark ? const Color(0xFF60A5FA) : c.primary,
            ),
          ],
        ),
      ],
    );
  }
}

/// Compact transparent bird emblem used inside headers & assistant chat avatars.
class RafiqBirdBadge extends StatelessWidget {
  const RafiqBirdBadge({super.key, this.size = 34});

  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    return Image.asset(
      'assets/images/rafiq_bird_mark.webp',
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) =>
          Icon(Icons.auto_awesome_rounded, size: size * 0.78, color: c.primary),
    );
  }
}
