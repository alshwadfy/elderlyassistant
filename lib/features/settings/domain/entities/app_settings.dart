import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';

enum AppAppearanceMode { auto, light, dark }

enum VoicePersona { warm, clear, family }

enum SpeechSpeed { slow, normal, fast }

enum AlertVolume { high, medium, low }

class AppSettingsState extends Equatable {
  const AppSettingsState({
    this.themeMode = ThemeMode.light,
    this.appearanceMode = AppAppearanceMode.auto,
    this.locale = const Locale('ar'),
    this.fontScale = 1.0,
    this.letterSpacing = 0.0,
    this.contrastLevel = 1.0,
    this.highContrast = false,
    this.isReadingAloud = false,
    this.voicePersona = VoicePersona.warm,
    this.speechSpeed = SpeechSpeed.normal,
    this.pillAlertVolume = AlertVolume.high,
    this.pillVibration = true,
    this.pillSpokenReminder = true,
    this.dailyCheckInEnabled = true,
    this.notificationsEnabled = true,
    this.locationWhileUsingEnabled = true,
    this.trustedPersonSharingConsent = false,
  });

  final ThemeMode themeMode;
  final AppAppearanceMode appearanceMode;
  final Locale locale;
  final double fontScale;
  final double letterSpacing;
  final double contrastLevel;
  final bool highContrast;
  final bool isReadingAloud;
  final VoicePersona voicePersona;
  final SpeechSpeed speechSpeed;
  final AlertVolume pillAlertVolume;
  final bool pillVibration;
  final bool pillSpokenReminder;
  final bool dailyCheckInEnabled;
  final bool notificationsEnabled;
  final bool locationWhileUsingEnabled;
  final bool trustedPersonSharingConsent;

  bool get isDarkMode => themeMode == ThemeMode.dark;
  bool get isArabic => locale.languageCode == 'ar';

  double get numericSpeechRate {
    return switch (speechSpeed) {
      SpeechSpeed.slow => 0.85,
      SpeechSpeed.fast => 1.15,
      SpeechSpeed.normal => 1.0,
    };
  }

  String voicePersonaLabel({required bool isArabic}) {
    return switch (voicePersona) {
      VoicePersona.clear => isArabic ? 'واضح ومباشر' : 'Clear & Direct',
      VoicePersona.family => isArabic ? 'أسلوب فرد من العائلة' : 'Family Style',
      VoicePersona.warm => isArabic ? 'دافئ ولطيف' : 'Warm & Gentle',
    };
  }

  String speechSpeedLabel({required bool isArabic}) {
    return switch (speechSpeed) {
      SpeechSpeed.slow => isArabic ? 'بطيء' : 'Slow',
      SpeechSpeed.fast => isArabic ? 'سريع' : 'Fast',
      SpeechSpeed.normal => isArabic ? 'عادي' : 'Normal',
    };
  }

  String appearanceSubtitle({required bool isArabic}) {
    return switch (appearanceMode) {
      AppAppearanceMode.light =>
        isArabic ? 'دائماً فاتح · نهار' : 'Always Light · Day',
      AppAppearanceMode.dark =>
        isArabic ? 'دائماً داكن · ليل' : 'Always Dark · Night',
      AppAppearanceMode.auto =>
        isDarkMode
            ? (isArabic ? 'تلقائي · ليل' : 'Auto · Night')
            : (isArabic ? 'تلقائي · نهار' : 'Auto · Day'),
    };
  }

  String alertVolumeLabel({required bool isArabic}) {
    return switch (pillAlertVolume) {
      AlertVolume.high => isArabic ? 'صوت عالٍ' : 'High volume',
      AlertVolume.medium => isArabic ? 'صوت متوسط' : 'Medium volume',
      AlertVolume.low => isArabic ? 'صوت منخفض' : 'Low volume',
    };
  }

  String medicineAlertSummary({required bool isArabic}) {
    final parts = <String>[alertVolumeLabel(isArabic: isArabic)];
    if (pillVibration) parts.add(isArabic ? 'اهتزاز' : 'Vibration');
    if (pillSpokenReminder) {
      parts.add(isArabic ? 'تذكير منطوق' : 'Spoken reminder');
    }
    return parts.join(' · ');
  }

  AppSettingsState copyWith({
    ThemeMode? themeMode,
    AppAppearanceMode? appearanceMode,
    Locale? locale,
    double? fontScale,
    double? letterSpacing,
    double? contrastLevel,
    bool? highContrast,
    bool? isReadingAloud,
    VoicePersona? voicePersona,
    SpeechSpeed? speechSpeed,
    AlertVolume? pillAlertVolume,
    bool? pillVibration,
    bool? pillSpokenReminder,
    bool? dailyCheckInEnabled,
    bool? notificationsEnabled,
    bool? locationWhileUsingEnabled,
    bool? trustedPersonSharingConsent,
  }) {
    return AppSettingsState(
      themeMode: themeMode ?? this.themeMode,
      appearanceMode: appearanceMode ?? this.appearanceMode,
      locale: locale ?? this.locale,
      fontScale: fontScale ?? this.fontScale,
      letterSpacing: letterSpacing ?? this.letterSpacing,
      contrastLevel: contrastLevel ?? this.contrastLevel,
      highContrast: highContrast ?? this.highContrast,
      isReadingAloud: isReadingAloud ?? this.isReadingAloud,
      voicePersona: voicePersona ?? this.voicePersona,
      speechSpeed: speechSpeed ?? this.speechSpeed,
      pillAlertVolume: pillAlertVolume ?? this.pillAlertVolume,
      pillVibration: pillVibration ?? this.pillVibration,
      pillSpokenReminder: pillSpokenReminder ?? this.pillSpokenReminder,
      dailyCheckInEnabled: dailyCheckInEnabled ?? this.dailyCheckInEnabled,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      locationWhileUsingEnabled:
          locationWhileUsingEnabled ?? this.locationWhileUsingEnabled,
      trustedPersonSharingConsent:
          trustedPersonSharingConsent ?? this.trustedPersonSharingConsent,
    );
  }

  @override
  List<Object?> get props => [
    themeMode,
    appearanceMode,
    locale,
    fontScale,
    letterSpacing,
    contrastLevel,
    highContrast,
    isReadingAloud,
    voicePersona,
    speechSpeed,
    pillAlertVolume,
    pillVibration,
    pillSpokenReminder,
    dailyCheckInEnabled,
    notificationsEnabled,
    locationWhileUsingEnabled,
    trustedPersonSharingConsent,
  ];
}
