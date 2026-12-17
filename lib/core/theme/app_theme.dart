import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'rafiq_colors.dart';

/// Cached Material 3 themes for Rafiq (رفيق) across Day, Night, and High Contrast.
///
/// Key guarantees:
/// 1. Uses offline bundled `Cairo` Arabic/Latin font family.
/// 2. Zero negative `letterSpacing` anywhere (prevents broken Arabic cursive joining).
/// 3. Pre-cached immutable `ThemeData` instances so root builds are O(1).
class AppTheme {
  const AppTheme._();

  static const String fontFamily = 'Cairo';

  static final ThemeData lightTheme = _buildTheme(
    colors: RafiqColors.day,
    letterSpacing: 0.0,
  );

  static final ThemeData darkTheme = _buildTheme(
    colors: RafiqColors.night,
    letterSpacing: 0.0,
  );

  static final ThemeData lightHighContrastTheme = _buildTheme(
    colors: RafiqColors.dayHighContrast,
    letterSpacing: 0.0,
  );

  static final ThemeData darkHighContrastTheme = _buildTheme(
    colors: RafiqColors.nightHighContrast,
    letterSpacing: 0.0,
  );

  static final Map<String, ThemeData> _cache = {};

  static ThemeData themeFor({
    required Brightness brightness,
    required bool highContrast,
    double letterSpacing = 0.0,
    bool isArabic = false,
  }) {
    // Arabic cursive ligatures break if any non-zero letterSpacing is applied.
    // Convert requested spacing into gentle line-height relief for Arabic while
    // locking Arabic letterSpacing strictly to 0.0.
    final clampedSpacing = letterSpacing.clamp(0.0, 2.0);
    final effectiveLetterSpacing = isArabic ? 0.0 : clampedSpacing;
    final lineHeightBoost = isArabic ? (clampedSpacing * 0.12) : 0.0;

    if (effectiveLetterSpacing == 0.0 && lineHeightBoost == 0.0) {
      if (brightness == Brightness.dark) {
        return highContrast ? darkHighContrastTheme : darkTheme;
      }
      return highContrast ? lightHighContrastTheme : lightTheme;
    }
    final key =
        '${brightness.name}_${highContrast}_${effectiveLetterSpacing.toStringAsFixed(1)}_${lineHeightBoost.toStringAsFixed(2)}';
    return _cache.putIfAbsent(
      key,
      () => _buildTheme(
        colors: brightness == Brightness.dark
            ? (highContrast ? RafiqColors.nightHighContrast : RafiqColors.night)
            : (highContrast ? RafiqColors.dayHighContrast : RafiqColors.day),
        letterSpacing: effectiveLetterSpacing,
        lineHeightBoost: lineHeightBoost,
      ),
    );
  }

  static TextTheme _buildTextTheme(
    RafiqColors c, {
    required double letterSpacing,
    double lineHeightBoost = 0.0,
  }) {
    return TextTheme(
      displayLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 34,
        fontWeight: FontWeight.w800,
        color: c.textPrimary,
        height: 1.25 + lineHeightBoost,
        letterSpacing: letterSpacing,
      ),
      displayMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 28,
        fontWeight: FontWeight.w800,
        color: c.textPrimary,
        height: 1.25 + lineHeightBoost,
        letterSpacing: letterSpacing,
      ),
      headlineLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 26,
        fontWeight: FontWeight.w800,
        color: c.textPrimary,
        height: 1.3 + lineHeightBoost,
        letterSpacing: letterSpacing,
      ),
      headlineMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: c.textPrimary,
        height: 1.35 + lineHeightBoost,
        letterSpacing: letterSpacing,
      ),
      headlineSmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: c.textPrimary,
        height: 1.35 + lineHeightBoost,
        letterSpacing: letterSpacing,
      ),
      titleLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: c.textPrimary,
        letterSpacing: letterSpacing,
      ),
      titleMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: c.textPrimary,
        letterSpacing: letterSpacing,
      ),
      titleSmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: c.textSecondary,
        letterSpacing: letterSpacing,
      ),
      bodyLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: c.textPrimary,
        height: 1.5 + lineHeightBoost,
        letterSpacing: letterSpacing,
      ),
      bodyMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 16,
        fontWeight: FontWeight.w500,
        color: c.textSecondary,
        height: 1.5 + lineHeightBoost,
        letterSpacing: letterSpacing,
      ),
      bodySmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: c.textSecondary,
        height: 1.4 + lineHeightBoost,
        letterSpacing: letterSpacing,
      ),
      labelLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: c.textOnPrimary,
        letterSpacing: letterSpacing,
      ),
      labelMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: c.textSecondary,
        letterSpacing: letterSpacing,
      ),
      labelSmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: c.textSecondary,
        letterSpacing: letterSpacing,
      ),
    );
  }

  static ThemeData _buildTheme({
    required RafiqColors colors,
    required double letterSpacing,
    double lineHeightBoost = 0.0,
  }) {
    final colorScheme = colors.isDark
        ? ColorScheme.dark(
            primary: colors.primary,
            onPrimary: colors.textOnPrimary,
            primaryContainer: colors.primaryContainer,
            onPrimaryContainer: colors.primaryLight,
            secondary: colors.success,
            onSecondary: colors.textOnPrimary,
            secondaryContainer: colors.successSurface,
            surface: colors.surface,
            onSurface: colors.textPrimary,
            error: colors.emergency,
            onError: Colors.white,
            errorContainer: colors.emergencySurface,
            onErrorContainer: colors.emergency,
            outline: colors.cardBorder,
            outlineVariant: colors.cardBorder,
          )
        : ColorScheme.light(
            primary: colors.primary,
            onPrimary: colors.textOnPrimary,
            primaryContainer: colors.primaryContainer,
            onPrimaryContainer: colors.primaryDark,
            secondary: colors.success,
            onSecondary: Colors.white,
            secondaryContainer: colors.successSurface,
            surface: colors.surface,
            onSurface: colors.textPrimary,
            error: colors.emergency,
            onError: Colors.white,
            errorContainer: colors.emergencySurface,
            onErrorContainer: colors.emergency,
            outline: colors.cardBorder,
            outlineVariant: colors.cardBorder,
          );

    return ThemeData(
      useMaterial3: true,
      brightness: colors.brightness,
      fontFamily: fontFamily,
      extensions: [colors],
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colors.background,
      cardColor: colors.surface,
      canvasColor: colors.background,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      textTheme: _buildTextTheme(
        colors,
        letterSpacing: letterSpacing,
        lineHeightBoost: lineHeightBoost,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(48, 56),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          backgroundColor: colors.primary,
          foregroundColor: colors.textOnPrimary,
          textStyle: TextStyle(
            fontFamily: fontFamily,
            fontSize: 18,
            fontWeight: FontWeight.w800,
            letterSpacing: letterSpacing,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          elevation: 2,
          shadowColor: colors.primary.withValues(alpha: 0.28),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 54),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          foregroundColor: colors.textPrimary,
          textStyle: TextStyle(
            fontFamily: fontFamily,
            fontSize: 17,
            fontWeight: FontWeight.w800,
            letterSpacing: letterSpacing,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          side: BorderSide(
            color: colors.isHighContrast ? colors.primary : colors.cardBorder,
            width: colors.borderWidth,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colors.primary,
          textStyle: TextStyle(
            fontFamily: fontFamily,
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: letterSpacing,
          ),
          minimumSize: const Size(48, 48),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 18,
        ),
        hintStyle: TextStyle(
          fontFamily: fontFamily,
          color: colors.textMuted,
          fontSize: 16,
          fontWeight: FontWeight.w500,
          letterSpacing: letterSpacing,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(
            color: colors.cardBorder,
            width: colors.borderWidth,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(
            color: colors.cardBorder,
            width: colors.borderWidth,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: colors.primary, width: 2.2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: colors.emergency, width: 2.0),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: colors.emergency, width: 2.4),
        ),
        prefixIconColor: colors.primary,
        suffixIconColor: colors.textMuted,
        errorStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: colors.emergency,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colors.cardBorder,
        thickness: 1.2,
        space: 1.2,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: colors.isDark
            ? colors.primaryContainer
            : AppColors.primaryDark,
        contentTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: colors.isDark ? colors.textPrimary : Colors.white,
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 21,
          fontWeight: FontWeight.w800,
          color: colors.textPrimary,
        ),
        contentTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: colors.textSecondary,
          height: 1.5,
        ),
      ),
    );
  }
}
