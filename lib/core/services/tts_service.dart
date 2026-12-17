import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Offline Native OS Text-to-Speech wrapper for Rafiq (رفيق).
///
/// Used primarily by Elder's Read-Only Emergency Medical Card (`ملفي الطبي`)
/// so vital blood type, severe allergies, chronic conditions, and treating doctor
/// details can be read aloud even when Airplane Mode is ON (zero network calls).
/// Also acts as fallback when server TTS is unavailable or `language == "en"`.
class TtsService {
  TtsService({
    FlutterTts? tts,
    Future<void> Function(String text, {required bool isArabic, required double speechRate})?
    onSpeakOverride,
    Future<void> Function()? onStopOverride,
    bool isTestMode = false,
  }) : _tts = tts ?? (isTestMode || onSpeakOverride != null ? null : FlutterTts()),
       _onSpeakOverride = onSpeakOverride,
       _onStopOverride = onStopOverride;

  static final TtsService _fallbackInstance = TtsService(isTestMode: true);

  static TtsService of(BuildContext context) {
    try {
      return RepositoryProvider.of<TtsService>(context, listen: false);
    } catch (_) {
      return _fallbackInstance;
    }
  }

  final FlutterTts? _tts;
  final Future<void> Function(
    String text, {
    required bool isArabic,
    required double speechRate,
  })?
  _onSpeakOverride;
  final Future<void> Function()? _onStopOverride;

  final ValueNotifier<bool> isSpeaking = ValueNotifier<bool>(false);
  String? _lastSpokenText;
  String? get lastSpokenText => _lastSpokenText;
  bool _isDisposed = false;
  bool _handlersBound = false;

  void _ensureHandlers() {
    if (_handlersBound || _tts == null) return;
    _handlersBound = true;
    try {
      _tts.setStartHandler(() {
        if (!_isDisposed) isSpeaking.value = true;
      });
      _tts.setCompletionHandler(() {
        if (!_isDisposed) isSpeaking.value = false;
      });
      _tts.setCancelHandler(() {
        if (!_isDisposed) isSpeaking.value = false;
      });
      _tts.setErrorHandler((_) {
        if (!_isDisposed) isSpeaking.value = false;
      });
    } on MissingPluginException {
      // Headless / desktop / widget tests without native plugin channel.
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[TtsService] Handler registration skipped: $e');
      }
    }
  }

  Future<void> speak(
    String text, {
    bool isArabic = true,
    double speechRate = 1.0,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _isDisposed) return;
    _lastSpokenText = trimmed;
    isSpeaking.value = true;

    if (_onSpeakOverride != null) {
      try {
        await _onSpeakOverride(
          trimmed,
          isArabic: isArabic,
          speechRate: speechRate,
        );
      } finally {
        if (!_isDisposed) isSpeaking.value = false;
      }
      return;
    }

    final engine = _tts;
    if (engine == null) {
      // Test mode without native channel: keep isSpeaking briefly true or let caller inspect.
      return;
    }

    _ensureHandlers();
    try {
      final lang = isArabic ? 'ar-EG' : 'en-US';
      // Clamp speech rate to flutter_tts expected range (0.35 - 0.75 maps naturally on Android/iOS).
      final mappedRate = (0.48 * speechRate).clamp(0.30, 0.80);
      await engine.setLanguage(lang);
      await engine.setSpeechRate(mappedRate);
      await engine.setVolume(1.0);
      await engine.setPitch(1.0);
      await engine.speak(trimmed);
    } on MissingPluginException {
      if (!_isDisposed) isSpeaking.value = false;
    } on PlatformException {
      if (!_isDisposed) isSpeaking.value = false;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[TtsService] Offline TTS speak fallback: $e');
      }
      if (!_isDisposed) isSpeaking.value = false;
    }
  }

  Future<void> stop() async {
    if (_isDisposed) return;
    isSpeaking.value = false;
    if (_onStopOverride != null) {
      await _onStopOverride();
      return;
    }
    final engine = _tts;
    if (engine == null) return;
    try {
      await engine.stop();
    } on MissingPluginException {
      // Safe no-op in tests.
    } catch (_) {}
  }

  void dispose() {
    _isDisposed = true;
    unawaited(stop());
    isSpeaking.dispose();
  }
}
