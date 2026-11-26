import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../services/vibration_service.dart';
import '../theme/rafiq_colors.dart';
import 'safe_tap.dart';

/// Figma v4 (`223:2`) Frosted-Glass Pastel Mesh Scaffold.
///
/// Renders the soft sky-mint-lavender gradient (`#DCEEFF` -> `#E4F3F1` -> `#EAE8FF`)
/// in Day mode, deep moonlit navy (`#0A1329` -> `#0E1730` -> `#162447`) in Night mode,
/// and crisp solid background in WCAG High-Contrast mode.
class RafiqMeshScaffold extends StatelessWidget {
  const RafiqMeshScaffold({
    super.key,
    required this.body,
    this.bottomNavigationBar,
  });

  final Widget body;
  final Widget? bottomNavigationBar;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;

    return Scaffold(
      backgroundColor: c.background,
      extendBody: false,
      bottomNavigationBar: bottomNavigationBar,
      body: Stack(
        children: [
          if (!c.isHighContrast)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: c.isDark
                        ? const [
                            Color(0xFF0A1329),
                            Color(0xFF0E1730),
                            Color(0xFF152244),
                          ]
                        : const [
                            Color(0xFFDCEEFF),
                            Color(0xFFE4F3F1),
                            Color(0xFFEAE8FF),
                          ],
                  ),
                ),
                child: CustomPaint(
                  painter: _AmbientMeshPainter(isDark: c.isDark),
                ),
              ),
            ),
          Positioned.fill(child: body),
        ],
      ),
    );
  }
}

class _AmbientMeshPainter extends CustomPainter {
  const _AmbientMeshPainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final topBlob = Paint()
      ..shader =
          RadialGradient(
            colors: isDark
                ? [
                    const Color(0xFF2563EB).withValues(alpha: 0.16),
                    Colors.transparent,
                  ]
                : [
                    const Color(0xFFBFDBFE).withValues(alpha: 0.55),
                    Colors.transparent,
                  ],
          ).createShader(
            Rect.fromCircle(
              center: Offset(size.width * 0.15, size.height * 0.10),
              radius: size.width * 0.65,
            ),
          );
    canvas.drawCircle(
      Offset(size.width * 0.15, size.height * 0.10),
      size.width * 0.65,
      topBlob,
    );

    final bottomBlob = Paint()
      ..shader =
          RadialGradient(
            colors: isDark
                ? [
                    const Color(0xFF4F46E5).withValues(alpha: 0.14),
                    Colors.transparent,
                  ]
                : [
                    const Color(0xFFDDD6FE).withValues(alpha: 0.45),
                    Colors.transparent,
                  ],
          ).createShader(
            Rect.fromCircle(
              center: Offset(size.width * 0.85, size.height * 0.78),
              radius: size.width * 0.60,
            ),
          );
    canvas.drawCircle(
      Offset(size.width * 0.85, size.height * 0.78),
      size.width * 0.60,
      bottomBlob,
    );
  }

  @override
  bool shouldRepaint(covariant _AmbientMeshPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

/// Figma v4 (`223:2`) Frosted Glass Card with optional `SafeTap` tremor guard.
class RafiqFrostedCard extends StatelessWidget {
  const RafiqFrostedCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.borderRadius = 24,
    this.backgroundColor,
    this.borderColor,
    this.borderWidth,
    this.onTap,
    this.onAsyncTap,
    this.semanticLabel,
    this.haptic = HapticPattern.tap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final Color? backgroundColor;
  final Color? borderColor;
  final double? borderWidth;
  final VoidCallback? onTap;
  final Future<void> Function()? onAsyncTap;
  final String? semanticLabel;
  final HapticPattern haptic;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final radius = BorderRadius.circular(borderRadius);

    final fill =
        backgroundColor ??
        (c.isHighContrast
            ? c.surface
            : (c.isDark ? const Color(0xD6182442) : const Color(0xBDFFFFFF)));
    final stroke =
        borderColor ??
        (c.isHighContrast
            ? c.cardBorder
            : (c.isDark ? const Color(0xFF2F4372) : const Color(0xE0FFFFFF)));

    final decorated = Container(
      margin: margin,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: radius,
        border: Border.all(color: stroke, width: borderWidth ?? c.borderWidth),
        boxShadow: c.isHighContrast
            ? const []
            : [
                BoxShadow(
                  color: c.isDark
                      ? Colors.black.withValues(alpha: 0.28)
                      : const Color(0xFF334580).withValues(alpha: 0.08),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
      ),
      child: onTap != null || onAsyncTap != null
          ? SafeTap(
              borderRadius: radius,
              onTap: onTap,
              onAsyncTap: onAsyncTap,
              semanticLabel: semanticLabel,
              haptic: haptic,
              child: Padding(padding: padding, child: child),
            )
          : Padding(padding: padding, child: child),
    );

    return decorated;
  }
}

enum RafiqGradientTone { primary, success, emergency }

/// Figma v4 Primary Gradient Pill CTA with built-in double-tap & async lock.
class RafiqGradientButton extends StatefulWidget {
  const RafiqGradientButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.onAsyncPressed,
    this.tone = RafiqGradientTone.primary,
    this.gradientColors,
    this.height = 56,
    this.borderRadius = 22,
    this.haptic = HapticPattern.confirm,
    this.isLoading = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final Future<void> Function()? onAsyncPressed;
  final RafiqGradientTone tone;
  final List<Color>? gradientColors;
  final double height;
  final double borderRadius;
  final HapticPattern haptic;
  final bool isLoading;

  @override
  State<RafiqGradientButton> createState() => _RafiqGradientButtonState();
}

class _RafiqGradientButtonState extends State<RafiqGradientButton> {
  final TapThrottle _throttle = TapThrottle();
  bool _busy = false;

  Future<void> _handlePress() async {
    if (widget.isLoading || _busy) return;
    if (!_throttle.tryAcquire()) return;

    try {
      final svc = context.read<VibrationService>();
      unawaited(svc.trigger(widget.haptic));
    } catch (_) {}

    if (widget.onAsyncPressed != null) {
      setState(() => _busy = true);
      try {
        await widget.onAsyncPressed!();
      } finally {
        if (mounted) {
          setState(() => _busy = false);
        }
      }
      return;
    }

    widget.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final activeBusy = widget.isLoading || _busy;
    final enabled =
        !activeBusy &&
        (widget.onPressed != null || widget.onAsyncPressed != null);

    final (List<Color> toneColors, Color shadowColor) = switch (widget.tone) {
      RafiqGradientTone.success => (
        const [Color(0xFF22C55E), Color(0xFF15803D)],
        const Color(0xFF16A34A),
      ),
      RafiqGradientTone.emergency => (
        const [Color(0xFFF43F5E), Color(0xFFE11D48)],
        const Color(0xFFE11D48),
      ),
      RafiqGradientTone.primary =>
        c.isHighContrast
            ? ([c.primary, c.primaryDark], c.primary)
            : (
                const [Color(0xFF3B82F6), Color(0xFF2563EB)],
                const Color(0xFF2563EB),
              ),
    };
    final colors = widget.gradientColors ?? toneColors;

    final radius = BorderRadius.circular(widget.borderRadius);

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: widget.height < 48 ? 48 : widget.height,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: enabled
                  ? colors
                  : colors.map((col) => col.withValues(alpha: 0.55)).toList(),
            ),
            borderRadius: radius,
            boxShadow: c.isHighContrast || !enabled
                ? const []
                : [
                    BoxShadow(
                      color: shadowColor.withValues(alpha: 0.30),
                      blurRadius: 16,
                      offset: const Offset(0, 7),
                    ),
                  ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: radius,
              onTap: enabled ? _handlePress : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (activeBusy) ...[
                      const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 10),
                    ] else if (widget.icon != null) ...[
                      Icon(widget.icon, color: Colors.white, size: 22),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Figma v4 Frosted Segmented Control (`الكل | الأدوية | الطوارئ | اليومي`, etc.).
class RafiqSegmentedControl<T> extends StatelessWidget {
  const RafiqSegmentedControl({
    super.key,
    this.segments,
    this.items,
    required this.selected,
    required this.onChanged,
  });

  final List<(T value, String label, IconData? icon)>? segments;
  final List<({T value, String label})>? items;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final resolvedSegments =
        segments ??
        [
          for (final it in (items ?? <({T value, String label})>[]))
            (it.value, it.label, null),
        ];

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: c.isDark
            ? const Color(0xCC182442)
            : Colors.white.withValues(alpha: 0.68),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: c.isDark ? c.cardBorder : Colors.white.withValues(alpha: 0.9),
          width: c.borderWidth,
        ),
      ),
      child: Row(
        children: [
          for (final seg in resolvedSegments)
            Expanded(
              child: _SegmentPill(
                label: seg.$2,
                icon: seg.$3,
                isSelected: seg.$1 == selected,
                onTap: () {
                  if (seg.$1 != selected) {
                    onChanged(seg.$1);
                  }
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _SegmentPill extends StatelessWidget {
  const _SegmentPill({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final IconData? icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    return SafeTap(
      minHeight: 44,
      minWidth: 44,
      cooldown: const Duration(milliseconds: 220),
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          gradient: isSelected
              ? const LinearGradient(
                  colors: [Color(0xFF3B82F6), Color(0xFF2563EB)],
                )
              : null,
          borderRadius: BorderRadius.circular(22),
          boxShadow: isSelected && !c.isHighContrast
              ? [
                  BoxShadow(
                    color: const Color(0xFF2563EB).withValues(alpha: 0.28),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : const [],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 16,
                color: isSelected ? Colors.white : c.textPrimary,
              ),
              const SizedBox(width: 5),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: isSelected ? Colors.white : c.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Figma v4 Circular Progress Ring (`2/4 جرعات`, `88%`, `12`s SOS escalation).
class RafiqCircularRing extends StatelessWidget {
  const RafiqCircularRing({
    super.key,
    required this.progress,
    this.centerTitle,
    this.centerSubtitle,
    this.center,
    this.size = 92,
    this.strokeWidth = 9,
    Color? activeColor,
    Color? color,
    this.trackColor,
  }) : activeColor = activeColor ?? color;

  final double progress;
  final String? centerTitle;
  final String? centerSubtitle;
  final Widget? center;
  final double size;
  final double strokeWidth;
  final Color? activeColor;
  final Color? trackColor;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final fg = activeColor ?? c.primary;
    final bg = trackColor ?? fg.withValues(alpha: 0.16);

    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _CircularRingPainter(
          progress: progress.clamp(0.0, 1.0),
          activeColor: fg,
          trackColor: bg,
          strokeWidth: strokeWidth,
        ),
        child: Center(
          child:
              center ??
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (centerTitle != null)
                    Text(
                      centerTitle!,
                      style: TextStyle(
                        fontSize: size >= 84 ? 22 : 19,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                        height: 1.05,
                      ),
                    ),
                  if (centerSubtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      centerSubtitle!,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: c.textSecondary,
                        height: 1.1,
                      ),
                    ),
                  ],
                ],
              ),
        ),
      ),
    );
  }
}

class _CircularRingPainter extends CustomPainter {
  const _CircularRingPainter({
    required this.progress,
    required this.activeColor,
    required this.trackColor,
    required this.strokeWidth,
  });

  final double progress;
  final Color activeColor;
  final Color trackColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress > 0) {
      final arcPaint = Paint()
        ..color = activeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        arcPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CircularRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.activeColor != activeColor ||
        oldDelegate.trackColor != trackColor;
  }
}
