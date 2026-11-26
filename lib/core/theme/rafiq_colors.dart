import 'package:flutter/material.dart';

/// Design-system `ThemeExtension` carrying every semantic color token across
/// Day, Night, Day High-Contrast, and Night High-Contrast modes.
@immutable
class RafiqColors extends ThemeExtension<RafiqColors> {
  const RafiqColors({
    required this.brightness,
    required this.isHighContrast,
    required this.primary,
    required this.primaryLight,
    required this.primaryDark,
    required this.primaryContainer,
    required this.brandGradientStart,
    required this.brandGradientEnd,
    required this.background,
    required this.surface,
    required this.surfaceVariant,
    required this.cardBorder,
    required this.borderWidth,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.textOnPrimary,
    required this.success,
    required this.successSurface,
    required this.successBorder,
    required this.warning,
    required this.warningSurface,
    required this.warningBorder,
    required this.emergency,
    required this.emergencyDark,
    required this.emergencySurface,
    required this.emergencyBorder,
    required this.skyTop,
    required this.skyMid,
    required this.skyBottom,
    required this.authGradientTop,
    required this.authGradientMid,
    required this.navSurface,
    required this.navInactive,
    required this.frostedSurface,
    required this.frostedBorder,
  });

  final Brightness brightness;
  final bool isHighContrast;
  final Color primary;
  final Color primaryLight;
  final Color primaryDark;
  final Color primaryContainer;
  final Color brandGradientStart;
  final Color brandGradientEnd;
  final Color background;
  final Color surface;
  final Color surfaceVariant;
  final Color cardBorder;
  final double borderWidth;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color textOnPrimary;
  final Color success;
  final Color successSurface;
  final Color successBorder;
  final Color warning;
  final Color warningSurface;
  final Color warningBorder;
  final Color emergency;
  final Color emergencyDark;
  final Color emergencySurface;
  final Color emergencyBorder;
  final Color skyTop;
  final Color skyMid;
  final Color skyBottom;
  final Color authGradientTop;
  final Color authGradientMid;
  final Color navSurface;
  final Color navInactive;
  final Color frostedSurface;
  final Color frostedBorder;

  bool get isDark => brightness == Brightness.dark;

  LinearGradient get brandGradient => LinearGradient(
    begin: AlignmentDirectional.centerStart,
    end: AlignmentDirectional.centerEnd,
    colors: [brandGradientStart, brandGradientEnd],
  );

  static const RafiqColors day = RafiqColors(
    brightness: Brightness.light,
    isHighContrast: false,
    primary: Color(0xFF3B5BDB),
    primaryLight: Color(0xFF5C7CFA),
    primaryDark: Color(0xFF1647AD),
    primaryContainer: Color(0xFFEEF2FF),
    brandGradientStart: Color(0xFF3B5BDB),
    brandGradientEnd: Color(0xFF6C47FF),
    background: Color(0xFFF0F4FF),
    surface: Color(0xFFFFFFFF),
    surfaceVariant: Color(0xFFF5F8FF),
    cardBorder: Color(0xFFDDE4F5),
    borderWidth: 1.5,
    textPrimary: Color(0xFF1A2B4A),
    textSecondary: Color(0xFF42526E),
    textMuted: Color(0xFF5A6B88),
    textOnPrimary: Color(0xFFFFFFFF),
    success: Color(0xFF15803D),
    successSurface: Color(0xFFDCFCE7),
    successBorder: Color(0xFF86EFAC),
    warning: Color(0xFFB45309),
    warningSurface: Color(0xFFFEF3C7),
    warningBorder: Color(0xFFFCD34D),
    emergency: Color(0xFFD32F2F),
    emergencyDark: Color(0xFF991B1B),
    emergencySurface: Color(0xFFFEE2E2),
    emergencyBorder: Color(0xFFFCA5A5),
    skyTop: Color(0xFFA8D4FF),
    skyMid: Color(0xFFCDE7FF),
    skyBottom: Color(0xFFE7F2FF),
    authGradientTop: Color(0xFFC7E1FF),
    authGradientMid: Color(0xFFE3EFFF),
    navSurface: Color(0xFFFFFFFF),
    navInactive: Color(0xFF42526E),
    frostedSurface: Color(0xEBF8FBFF),
    frostedBorder: Color(0xB3FFFFFF),
  );

  static const RafiqColors night = RafiqColors(
    brightness: Brightness.dark,
    isHighContrast: false,
    primary: Color(0xFF516BEA),
    primaryLight: Color(0xFF7396FF),
    primaryDark: Color(0xFF3B5BDB),
    primaryContainer: Color(0xFF263555),
    brandGradientStart: Color(0xFF4E67EC),
    brandGradientEnd: Color(0xFF7552FA),
    background: Color(0xFF0E1730),
    surface: Color(0xFF182442),
    surfaceVariant: Color(0xFF223156),
    cardBorder: Color(0xFF2F416B),
    borderWidth: 1.5,
    textPrimary: Color(0xFFEDF2FF),
    textSecondary: Color(0xFFAFBCD4),
    textMuted: Color(0xFF94A3B8),
    textOnPrimary: Color(0xFFFFFFFF),
    success: Color(0xFF4ADE80),
    successSurface: Color(0xFF16382C),
    successBorder: Color(0xFF22C55E),
    warning: Color(0xFFFBBF24),
    warningSurface: Color(0xFF3B2A14),
    warningBorder: Color(0xFFD97706),
    emergency: Color(0xFFDC2626),
    emergencyDark: Color(0xFF7F1D1D),
    emergencySurface: Color(0xFF3B1A26),
    emergencyBorder: Color(0xFFDC2626),
    skyTop: Color(0xFF0A1329),
    skyMid: Color(0xFF162850),
    skyBottom: Color(0xFF1D3363),
    authGradientTop: Color(0xFF1A2D59),
    authGradientMid: Color(0xFF132142),
    navSurface: Color(0xFF182442),
    navInactive: Color(0xFFAFBCD4),
    frostedSurface: Color(0xEB1A2848),
    frostedBorder: Color(0x477396FF),
  );

  static const RafiqColors dayHighContrast = RafiqColors(
    brightness: Brightness.light,
    isHighContrast: true,
    primary: Color(0xFF0E3484),
    primaryLight: Color(0xFF1647AD),
    primaryDark: Color(0xFF09225C),
    primaryContainer: Color(0xFFDCE8FF),
    brandGradientStart: Color(0xFF0E3484),
    brandGradientEnd: Color(0xFF2F1FA8),
    background: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    surfaceVariant: Color(0xFFF0F4FF),
    cardBorder: Color(0xFF1A2B4A),
    borderWidth: 2.5,
    textPrimary: Color(0xFF000000),
    textSecondary: Color(0xFF1A2B4A),
    textMuted: Color(0xFF1A2B4A),
    textOnPrimary: Color(0xFFFFFFFF),
    success: Color(0xFF0F6B32),
    successSurface: Color(0xFFDDFBE7),
    successBorder: Color(0xFF0F6B32),
    warning: Color(0xFF8A3C00),
    warningSurface: Color(0xFFFEF3C7),
    warningBorder: Color(0xFF8A3C00),
    emergency: Color(0xFFB91C1C),
    emergencyDark: Color(0xFF7F1D1D),
    emergencySurface: Color(0xFFFEE2E2),
    emergencyBorder: Color(0xFFB91C1C),
    skyTop: Color(0xFF9AC9FF),
    skyMid: Color(0xFFC7E4FF),
    skyBottom: Color(0xFFE6F2FF),
    authGradientTop: Color(0xFFBDD9FF),
    authGradientMid: Color(0xFFE2EEFF),
    navSurface: Color(0xFFFFFFFF),
    navInactive: Color(0xFF000000),
    frostedSurface: Color(0xFFFFFFFF),
    frostedBorder: Color(0xFF0E3484),
  );

  static const RafiqColors nightHighContrast = RafiqColors(
    brightness: Brightness.dark,
    isHighContrast: true,
    primary: Color(0xFF7396FF),
    primaryLight: Color(0xFFA5BFFF),
    primaryDark: Color(0xFF3B5BDB),
    primaryContainer: Color(0xFF1B2B4B),
    brandGradientStart: Color(0xFF5B7BFF),
    brandGradientEnd: Color(0xFF8C6EFF),
    background: Color(0xFF060B17),
    surface: Color(0xFF0E1730),
    surfaceVariant: Color(0xFF182548),
    cardBorder: Color(0xFFCBD8F5),
    borderWidth: 2.5,
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xFFE2EAFF),
    textMuted: Color(0xFFD1DDF7),
    textOnPrimary: Color(0xFF060B17),
    success: Color(0xFF4ADE80),
    successSurface: Color(0xFF0F2D21),
    successBorder: Color(0xFF4ADE80),
    warning: Color(0xFFFCD34D),
    warningSurface: Color(0xFF33220B),
    warningBorder: Color(0xFFFCD34D),
    emergency: Color(0xFFEF4444),
    emergencyDark: Color(0xFF991B1B),
    emergencySurface: Color(0xFF3D111C),
    emergencyBorder: Color(0xFFEF4444),
    skyTop: Color(0xFF060B17),
    skyMid: Color(0xFF112042),
    skyBottom: Color(0xFF182C59),
    authGradientTop: Color(0xFF192B55),
    authGradientMid: Color(0xFF0E1730),
    navSurface: Color(0xFF0E1730),
    navInactive: Color(0xFFFFFFFF),
    frostedSurface: Color(0xFF0E1730),
    frostedBorder: Color(0xFF7396FF),
  );

  @override
  RafiqColors copyWith({
    Brightness? brightness,
    bool? isHighContrast,
    Color? primary,
    Color? primaryLight,
    Color? primaryDark,
    Color? primaryContainer,
    Color? brandGradientStart,
    Color? brandGradientEnd,
    Color? background,
    Color? surface,
    Color? surfaceVariant,
    Color? cardBorder,
    double? borderWidth,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? textOnPrimary,
    Color? success,
    Color? successSurface,
    Color? successBorder,
    Color? warning,
    Color? warningSurface,
    Color? warningBorder,
    Color? emergency,
    Color? emergencyDark,
    Color? emergencySurface,
    Color? emergencyBorder,
    Color? skyTop,
    Color? skyMid,
    Color? skyBottom,
    Color? authGradientTop,
    Color? authGradientMid,
    Color? navSurface,
    Color? navInactive,
    Color? frostedSurface,
    Color? frostedBorder,
  }) {
    return RafiqColors(
      brightness: brightness ?? this.brightness,
      isHighContrast: isHighContrast ?? this.isHighContrast,
      primary: primary ?? this.primary,
      primaryLight: primaryLight ?? this.primaryLight,
      primaryDark: primaryDark ?? this.primaryDark,
      primaryContainer: primaryContainer ?? this.primaryContainer,
      brandGradientStart: brandGradientStart ?? this.brandGradientStart,
      brandGradientEnd: brandGradientEnd ?? this.brandGradientEnd,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceVariant: surfaceVariant ?? this.surfaceVariant,
      cardBorder: cardBorder ?? this.cardBorder,
      borderWidth: borderWidth ?? this.borderWidth,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      textOnPrimary: textOnPrimary ?? this.textOnPrimary,
      success: success ?? this.success,
      successSurface: successSurface ?? this.successSurface,
      successBorder: successBorder ?? this.successBorder,
      warning: warning ?? this.warning,
      warningSurface: warningSurface ?? this.warningSurface,
      warningBorder: warningBorder ?? this.warningBorder,
      emergency: emergency ?? this.emergency,
      emergencyDark: emergencyDark ?? this.emergencyDark,
      emergencySurface: emergencySurface ?? this.emergencySurface,
      emergencyBorder: emergencyBorder ?? this.emergencyBorder,
      skyTop: skyTop ?? this.skyTop,
      skyMid: skyMid ?? this.skyMid,
      skyBottom: skyBottom ?? this.skyBottom,
      authGradientTop: authGradientTop ?? this.authGradientTop,
      authGradientMid: authGradientMid ?? this.authGradientMid,
      navSurface: navSurface ?? this.navSurface,
      navInactive: navInactive ?? this.navInactive,
      frostedSurface: frostedSurface ?? this.frostedSurface,
      frostedBorder: frostedBorder ?? this.frostedBorder,
    );
  }

  @override
  RafiqColors lerp(covariant ThemeExtension<RafiqColors>? other, double t) {
    if (other is! RafiqColors) return this;
    return t < 0.5 ? this : other;
  }
}

extension RafiqThemeContext on BuildContext {
  RafiqColors get rafiqColors =>
      Theme.of(this).extension<RafiqColors>() ??
      (Theme.of(this).brightness == Brightness.dark
          ? RafiqColors.night
          : RafiqColors.day);

  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}
