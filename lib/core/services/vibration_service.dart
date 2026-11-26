import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:vibration/vibration.dart';

enum HapticPattern {
  tap,
  confirm,
  warning,
  sosTick,
  sosCriticalAlert,
  medicineReminder,
  navigationStep,
}

/// Centralized tactile & vibration feedback service for Rafiq (رفيق).
///
/// - Respects user preference (`AppSettingsState.pillVibration`) for routine
///   feedback while allowing critical SOS patterns to run safely.
/// - Uses `package:vibration` waveform patterns on mobile hardware and falls back
///   gracefully to Flutter `HapticFeedback` when custom waveforms are unsupported
///   or when running in `flutter test` / desktop / web.
class VibrationService {
  VibrationService({
    bool Function()? isEnabledProvider,
    Future<bool> Function()? hasVibratorFn,
    Future<void> Function({
      int duration,
      List<int> pattern,
      List<int> intensities,
    })?
    vibrateFn,
    Future<void> Function()? cancelFn,
  }) : _isEnabledProvider = isEnabledProvider ?? (() => true),
       _hasVibratorFn = hasVibratorFn,
       _vibrateFn = vibrateFn,
       _cancelFn = cancelFn;

  static final VibrationService _fallbackInstance = VibrationService();

  static VibrationService of(BuildContext context) {
    try {
      return RepositoryProvider.of<VibrationService>(context, listen: false);
    } catch (_) {
      return _fallbackInstance;
    }
  }

  bool Function() _isEnabledProvider;
  final Future<bool> Function()? _hasVibratorFn;
  final Future<void> Function({
    int duration,
    List<int> pattern,
    List<int> intensities,
  })?
  _vibrateFn;
  final Future<void> Function()? _cancelFn;

  void bindEnabledProvider(bool Function() provider) {
    _isEnabledProvider = provider;
  }

  final List<HapticPattern> _recordedHistory = <HapticPattern>[];

  /// Exposes triggered patterns for deterministic unit/widget verification.
  List<HapticPattern> get recordedHistory =>
      List<HapticPattern>.unmodifiable(_recordedHistory);

  void clearHistory() => _recordedHistory.clear();

  bool get isEnabled => _isEnabledProvider();

  Future<void> tap() => trigger(HapticPattern.tap);
  Future<void> confirm() => trigger(HapticPattern.confirm);
  Future<void> warning() => trigger(HapticPattern.warning);
  Future<void> sosTick() => trigger(HapticPattern.sosTick, forceOnSos: true);
  Future<void> sosCriticalAlert() =>
      trigger(HapticPattern.sosCriticalAlert, forceOnSos: true);
  Future<void> medicineReminder() => trigger(HapticPattern.medicineReminder);
  Future<void> navigationStep() => trigger(HapticPattern.navigationStep);

  Future<void> trigger(HapticPattern pattern, {bool forceOnSos = false}) async {
    if (!forceOnSos && !isEnabled) return;
    _recordedHistory.add(pattern);

    try {
      final hasHardware = await _checkVibrator();
      if (!hasHardware) {
        await _fallbackSystemHaptic(pattern);
        return;
      }

      switch (pattern) {
        case HapticPattern.tap:
          await _runVibrate(duration: 22);
        case HapticPattern.confirm:
          await _runVibrate(
            pattern: const [0, 35, 55, 55],
            intensities: const [0, 160, 0, 220],
          );
        case HapticPattern.warning:
          await _runVibrate(
            pattern: const [0, 85, 55, 85],
            intensities: const [0, 230, 0, 230],
          );
        case HapticPattern.sosTick:
          await _runVibrate(duration: 65);
        case HapticPattern.sosCriticalAlert:
          await _runVibrate(
            pattern: const [0, 240, 110, 240, 110, 380],
            intensities: const [0, 255, 0, 255, 0, 255],
          );
        case HapticPattern.medicineReminder:
          await _runVibrate(
            pattern: const [0, 160, 90, 160, 90, 240],
            intensities: const [0, 200, 0, 220, 0, 255],
          );
        case HapticPattern.navigationStep:
          await _runVibrate(
            pattern: const [0, 45, 45, 70],
            intensities: const [0, 180, 0, 220],
          );
      }
    } on MissingPluginException {
      await _fallbackSystemHaptic(pattern);
    } on PlatformException {
      await _fallbackSystemHaptic(pattern);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[VibrationService] Haptic fallback: $e');
      }
    }
  }

  Future<void> cancel() async {
    try {
      if (_cancelFn != null) {
        await _cancelFn();
        return;
      }
      if (_supportsNativePlugin) {
        await Vibration.cancel();
      }
    } catch (_) {
      // Safe no-op on unsupported desktop/test targets.
    }
  }

  bool get _supportsNativePlugin {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  Future<bool> _checkVibrator() async {
    if (_hasVibratorFn != null) {
      return _hasVibratorFn();
    }
    if (!_supportsNativePlugin) return false;
    return await Vibration.hasVibrator();
  }

  Future<void> _runVibrate({
    int duration = 50,
    List<int> pattern = const [],
    List<int> intensities = const [],
  }) async {
    if (_vibrateFn != null) {
      await _vibrateFn(
        duration: duration,
        pattern: pattern,
        intensities: intensities,
      );
      return;
    }
    if (pattern.isNotEmpty) {
      await Vibration.vibrate(pattern: pattern, intensities: intensities);
    } else {
      await Vibration.vibrate(duration: duration);
    }
  }

  Future<void> _fallbackSystemHaptic(HapticPattern pattern) async {
    try {
      switch (pattern) {
        case HapticPattern.tap:
          await HapticFeedback.selectionClick();
        case HapticPattern.confirm:
        case HapticPattern.navigationStep:
          await HapticFeedback.mediumImpact();
        case HapticPattern.warning:
        case HapticPattern.medicineReminder:
          await HapticFeedback.heavyImpact();
        case HapticPattern.sosTick:
        case HapticPattern.sosCriticalAlert:
          await HapticFeedback.vibrate();
      }
    } catch (_) {
      // Safe no-op when binding is uninitialized.
    }
  }
}
