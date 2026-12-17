import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/network/rafiq_api_client.dart';
import '../../data/repositories/settings_repository_impl.dart';
import '../../domain/entities/app_settings.dart';
import '../../domain/repositories/settings_repository.dart';

/// Persisted global settings & accessibility controller (`Cubit`).
class AppSettingsCubit extends Cubit<AppSettingsState> {
  AppSettingsCubit({
    SettingsRepository? repository,
    RafiqApiClient? apiClient,
    DateTime Function()? clock,
  }) : _repository = repository ?? SettingsRepositoryImpl(clock: clock),
       _apiClient = apiClient,
       _clock = clock ?? DateTime.now,
       super((repository ?? SettingsRepositoryImpl(clock: clock)).loadSync());

  final SettingsRepository _repository;
  final RafiqApiClient? _apiClient;
  final DateTime Function() _clock;

  /// Hydrates elder's remote `voice_persona` & `speech_speed` (`GET /api/me/voice-settings`).
  Future<void> hydrateVoiceSettings() async {
    final api = _apiClient;
    if (api == null || !api.isLiveConfigured) return;
    final res = await api.fetchVoiceSettingsRemote(isArabic: state.isArabic);
    if (isClosed) return;
    res.fold(
      onSuccess: (json) {
        if (json.isEmpty) return;
        final rawPersona =
            (json['voice_persona'] ?? json['persona'])?.toString().toLowerCase();
        final rawSpeed = json['speech_speed'] ?? json['speech_rate'];
        final speedNum = rawSpeed is num
            ? rawSpeed.toDouble()
            : double.tryParse(rawSpeed?.toString() ?? '');
        var next = state;
        if (rawPersona != null) {
          final parsedPersona = VoicePersona.values.where(
            (p) => p.name == rawPersona,
          ).firstOrNull;
          if (parsedPersona != null) {
            next = next.copyWith(voicePersona: parsedPersona);
          }
        }
        if (speedNum != null) {
          final parsedSpeed = speedNum <= 0.92
              ? SpeechSpeed.slow
              : (speedNum >= 1.08 ? SpeechSpeed.fast : SpeechSpeed.normal);
          next = next.copyWith(speechSpeed: parsedSpeed);
        }
        _commit(next);
      },
      onFailure: (_) {},
    );
  }

  void _commit(AppSettingsState next) {
    if (next == state) return;
    emit(next);
    unawaited(_repository.save(next));
  }

  void toggleTheme() {
    final nextDark = state.themeMode != ThemeMode.dark;
    _commit(
      state.copyWith(
        themeMode: nextDark ? ThemeMode.dark : ThemeMode.light,
        appearanceMode: nextDark
            ? AppAppearanceMode.dark
            : AppAppearanceMode.light,
      ),
    );
  }

  void setAppearanceMode(AppAppearanceMode mode) {
    final ThemeMode resolved = switch (mode) {
      AppAppearanceMode.dark => ThemeMode.dark,
      AppAppearanceMode.light => ThemeMode.light,
      AppAppearanceMode.auto => () {
        final hour = _clock().hour;
        return (hour >= 18 || hour < 6) ? ThemeMode.dark : ThemeMode.light;
      }(),
    };
    _commit(state.copyWith(appearanceMode: mode, themeMode: resolved));
  }

  void setLocale(Locale locale) {
    _commit(state.copyWith(locale: locale));
  }

  void toggleLocale() {
    _commit(
      state.copyWith(
        locale: state.isArabic ? const Locale('en') : const Locale('ar'),
      ),
    );
  }

  void setFontScale(double scale) {
    final rounded = ((scale.clamp(0.85, 1.45) * 100).round()) / 100.0;
    _commit(state.copyWith(fontScale: rounded));
  }

  void increaseFontSize() => setFontScale(state.fontScale + 0.15);
  void decreaseFontSize() => setFontScale(state.fontScale - 0.15);

  void setLetterSpacing(double spacing) {
    _commit(state.copyWith(letterSpacing: spacing.clamp(0.0, 2.0)));
  }

  void increaseTextSpacing() => setLetterSpacing(state.letterSpacing + 0.5);
  void decreaseTextSpacing() => setLetterSpacing(state.letterSpacing - 0.5);

  void increaseContrast() {
    final next = (state.contrastLevel + 0.25).clamp(1.0, 1.5);
    _commit(
      state.copyWith(
        contrastLevel: next,
        highContrast: next > 1.0 || state.highContrast,
      ),
    );
  }

  void decreaseContrast() {
    final next = (state.contrastLevel - 0.25).clamp(1.0, 1.5);
    _commit(state.copyWith(contrastLevel: next, highContrast: next > 1.0));
  }

  void setHighContrast(bool enabled) {
    _commit(
      state.copyWith(highContrast: enabled, contrastLevel: enabled ? 1.5 : 1.0),
    );
  }

  void toggleHighContrast() => setHighContrast(!state.highContrast);

  void toggleReadAloud() {
    _commit(state.copyWith(isReadingAloud: !state.isReadingAloud));
  }

  void setVoicePersona(VoicePersona persona) {
    _commit(state.copyWith(voicePersona: persona));
    if (_apiClient != null && _apiClient.isLiveConfigured) {
      unawaited(
        _apiClient.updateVoiceSettingsRemote(
          voicePersona: persona.name,
          speechRate: state.numericSpeechRate,
          isArabic: state.isArabic,
        ),
      );
    }
  }

  void setSpeechSpeed(SpeechSpeed speed) {
    final next = state.copyWith(speechSpeed: speed);
    _commit(next);
    if (_apiClient != null && _apiClient.isLiveConfigured) {
      unawaited(
        _apiClient.updateVoiceSettingsRemote(
          voicePersona: next.voicePersona.name,
          speechRate: next.numericSpeechRate,
          isArabic: next.isArabic,
        ),
      );
    }
  }

  void setPillAlertVolume(AlertVolume volume) {
    _commit(state.copyWith(pillAlertVolume: volume));
  }

  void setPillVibration(bool value) {
    _commit(state.copyWith(pillVibration: value));
  }

  void setPillSpokenReminder(bool value) {
    _commit(state.copyWith(pillSpokenReminder: value));
  }

  void setDailyCheckInEnabled(bool value) {
    _commit(state.copyWith(dailyCheckInEnabled: value));
  }

  void setNotificationsEnabled(bool value) {
    _commit(state.copyWith(notificationsEnabled: value));
  }

  void setLocationWhileUsingEnabled(bool value) {
    _commit(state.copyWith(locationWhileUsingEnabled: value));
  }

  void setTrustedPersonSharingConsent(bool value) {
    _commit(state.copyWith(trustedPersonSharingConsent: value));
  }

  void resetAccessibility() {
    _commit(
      state.copyWith(
        fontScale: 1.0,
        letterSpacing: 0.0,
        contrastLevel: 1.0,
        highContrast: false,
        isReadingAloud: false,
      ),
    );
  }
}
