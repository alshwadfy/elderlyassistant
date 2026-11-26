import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/app_settings.dart';
import '../../domain/repositories/settings_repository.dart';

class SettingsRepositoryImpl implements SettingsRepository {
  SettingsRepositoryImpl({
    SharedPreferences? preferences,
    DateTime Function()? clock,
  }) : _prefs = preferences,
       _clock = clock ?? DateTime.now;

  final SharedPreferences? _prefs;
  final DateTime Function() _clock;
  AppSettingsState? _inMemory;

  static const _kAppearance = 'rafiq_appearance';
  static const _kLocale = 'rafiq_locale';
  static const _kFontScale = 'rafiq_font_scale';
  static const _kLetterSpacing = 'rafiq_letter_spacing';
  static const _kContrastLevel = 'rafiq_contrast_level';
  static const _kHighContrast = 'rafiq_high_contrast';
  static const _kVoicePersona = 'rafiq_voice_persona';
  static const _kSpeechSpeed = 'rafiq_speech_speed';
  static const _kAlertVolume = 'rafiq_alert_volume';
  static const _kPillVibration = 'rafiq_pill_vibration';
  static const _kPillSpoken = 'rafiq_pill_spoken';
  static const _kDailyCheckIn = 'rafiq_daily_check_in';
  static const _kNotifEnabled = 'rafiq_notif_enabled';
  static const _kLocationEnabled = 'rafiq_location_enabled';
  static const _kTrustedSharing = 'rafiq_trusted_sharing';

  ThemeMode resolveThemeForMode(AppAppearanceMode mode) {
    return switch (mode) {
      AppAppearanceMode.dark => ThemeMode.dark,
      AppAppearanceMode.light => ThemeMode.light,
      AppAppearanceMode.auto => () {
        final hour = _clock().hour;
        return (hour >= 18 || hour < 6) ? ThemeMode.dark : ThemeMode.light;
      }(),
    };
  }

  @override
  AppSettingsState loadSync() {
    final prefs = _prefs;
    if (prefs == null) {
      return _inMemory ??
          AppSettingsState(
            appearanceMode: AppAppearanceMode.auto,
            themeMode: resolveThemeForMode(AppAppearanceMode.auto),
          );
    }

    final modeStr = prefs.getString(_kAppearance) ?? 'auto';
    final mode = AppAppearanceMode.values.firstWhere(
      (e) => e.name == modeStr,
      orElse: () => AppAppearanceMode.auto,
    );

    final localeCode = prefs.getString(_kLocale) ?? 'ar';
    final personaStr = prefs.getString(_kVoicePersona) ?? 'warm';
    final speedStr = prefs.getString(_kSpeechSpeed) ?? 'normal';
    final volStr = prefs.getString(_kAlertVolume) ?? 'high';

    return AppSettingsState(
      appearanceMode: mode,
      themeMode: resolveThemeForMode(mode),
      locale: Locale(localeCode == 'en' ? 'en' : 'ar'),
      fontScale: (prefs.getDouble(_kFontScale) ?? 1.0).clamp(0.85, 1.45),
      letterSpacing: (prefs.getDouble(_kLetterSpacing) ?? 0.0).clamp(0.0, 2.0),
      contrastLevel: (prefs.getDouble(_kContrastLevel) ?? 1.0).clamp(1.0, 1.5),
      highContrast: prefs.getBool(_kHighContrast) ?? false,
      voicePersona: VoicePersona.values.firstWhere(
        (e) => e.name == personaStr,
        orElse: () => VoicePersona.warm,
      ),
      speechSpeed: SpeechSpeed.values.firstWhere(
        (e) => e.name == speedStr,
        orElse: () => SpeechSpeed.normal,
      ),
      pillAlertVolume: AlertVolume.values.firstWhere(
        (e) => e.name == volStr,
        orElse: () => AlertVolume.high,
      ),
      pillVibration: prefs.getBool(_kPillVibration) ?? true,
      pillSpokenReminder: prefs.getBool(_kPillSpoken) ?? true,
      dailyCheckInEnabled: prefs.getBool(_kDailyCheckIn) ?? true,
      notificationsEnabled: prefs.getBool(_kNotifEnabled) ?? true,
      locationWhileUsingEnabled: prefs.getBool(_kLocationEnabled) ?? true,
      trustedPersonSharingConsent: prefs.getBool(_kTrustedSharing) ?? false,
    );
  }

  @override
  Future<void> save(AppSettingsState state) async {
    _inMemory = state;
    final prefs = _prefs;
    if (prefs == null) return;
    await prefs.setString(_kAppearance, state.appearanceMode.name);
    await prefs.setString(_kLocale, state.locale.languageCode);
    await prefs.setDouble(_kFontScale, state.fontScale);
    await prefs.setDouble(_kLetterSpacing, state.letterSpacing);
    await prefs.setDouble(_kContrastLevel, state.contrastLevel);
    await prefs.setBool(_kHighContrast, state.highContrast);
    await prefs.setString(_kVoicePersona, state.voicePersona.name);
    await prefs.setString(_kSpeechSpeed, state.speechSpeed.name);
    await prefs.setString(_kAlertVolume, state.pillAlertVolume.name);
    await prefs.setBool(_kPillVibration, state.pillVibration);
    await prefs.setBool(_kPillSpoken, state.pillSpokenReminder);
    await prefs.setBool(_kDailyCheckIn, state.dailyCheckInEnabled);
    await prefs.setBool(_kNotifEnabled, state.notificationsEnabled);
    await prefs.setBool(_kLocationEnabled, state.locationWhileUsingEnabled);
    await prefs.setBool(_kTrustedSharing, state.trustedPersonSharingConsent);
  }
}
