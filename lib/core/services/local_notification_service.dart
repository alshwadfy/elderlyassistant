import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../features/medications/domain/entities/reminder_entity.dart';

/// Offline-first local medication reminder alarm scheduler wrapping
/// `flutter_local_notifications` + `timezone` (`Africa/Cairo`).
///
/// Strictly guarded against `MissingPluginException` / `PlatformException` so
/// desktop/web/headless tests run cleanly with zero crashes.
class LocalNotificationService {
  LocalNotificationService({
    FlutterLocalNotificationsPlugin? plugin,
    bool isTestMode = false,
  }) : _plugin = isTestMode
           ? null
           : (plugin ?? FlutterLocalNotificationsPlugin());

  final FlutterLocalNotificationsPlugin? _plugin;
  bool _initialized = false;
  bool _pluginUnavailable = false;
  final Set<int> _scheduledIds = <int>{};

  Set<int> get scheduledNotificationIds => Set.unmodifiable(_scheduledIds);

  static int notificationIdForReminder(String reminderId) =>
      reminderId.hashCode & 0x7FFFFFFF;

  bool get _supportsPlatform {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  Future<bool> initialize() async {
    if (_initialized) return true;
    if (_plugin == null || _pluginUnavailable || !_supportsPlatform) {
      return false;
    }
    try {
      tz_data.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const iosInit = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      await _plugin.initialize(
        const InitializationSettings(android: androidInit, iOS: iosInit),
      );
      _initialized = true;
      return true;
    } on MissingPluginException {
      _pluginUnavailable = true;
      return false;
    } on PlatformException {
      _pluginUnavailable = true;
      return false;
    } catch (e) {
      _pluginUnavailable = true;
      if (kDebugMode) {
        debugPrint('[LocalNotificationService] initialize skipped: $e');
      }
      return false;
    }
  }

  /// Reconciles offline daily alarms with the active synced reminder list.
  Future<void> syncMedicationReminders(
    List<ReminderEntity> reminders, {
    required bool isArabic,
    bool enabled = true,
  }) async {
    if (!enabled) {
      await cancelAll();
      return;
    }

    final activeReminders = reminders
        .where((r) => r.isPending || r.isMedication)
        .toList(growable: false);
    final desiredIds = <int>{
      for (final rem in activeReminders) notificationIdForReminder(rem.reminderId),
    };

    // Cancel stale reminders that were deleted or disabled.
    final staleIds = _scheduledIds.difference(desiredIds).toList();
    for (final staleId in staleIds) {
      await _cancelSingle(staleId);
      _scheduledIds.remove(staleId);
    }

    final ready = await initialize();
    for (final rem in activeReminders) {
      final id = notificationIdForReminder(rem.reminderId);
      _scheduledIds.add(id);
      if (!ready || _plugin == null) continue;
      try {
        final cairo = tz.getLocation('Africa/Cairo');
        final now = tz.TZDateTime.now(cairo);
        var scheduled = tz.TZDateTime(
          cairo,
          now.year,
          now.month,
          now.day,
          rem.scheduledTime.hour,
          rem.scheduledTime.minute,
        );
        if (scheduled.isBefore(now)) {
          scheduled = scheduled.add(const Duration(days: 1));
        }

        const androidDetails = AndroidNotificationDetails(
          'rafiq_medication_reminders',
          'Medication Reminders',
          channelDescription: 'Offline daily medication & routine alarms',
          importance: Importance.max,
          priority: Priority.high,
        );
        const iosDetails = DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        );
        const details = NotificationDetails(
          android: androidDetails,
          iOS: iosDetails,
        );

        await _plugin.zonedSchedule(
          id,
          isArabic ? 'موعد الدواء · ${rem.title}' : 'Medication · ${rem.title}',
          rem.instructions?.isNotEmpty == true
              ? rem.instructions!
              : (isArabic
                    ? 'الوقت المحدد: ${rem.timeLabelAr}'
                    : 'Scheduled: ${rem.timeLabelEn}'),
          scheduled,
          details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.time,
        );
      } on MissingPluginException {
        _pluginUnavailable = true;
        break;
      } on PlatformException catch (e) {
        if (kDebugMode) {
          debugPrint('[LocalNotificationService] schedule error: $e');
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[LocalNotificationService] schedule skipped: $e');
        }
      }
    }
  }

  Future<void> _cancelSingle(int id) async {
    if (_plugin == null || _pluginUnavailable || !_initialized) return;
    try {
      await _plugin.cancel(id);
    } on MissingPluginException {
      _pluginUnavailable = true;
    } catch (_) {}
  }

  Future<void> cancelAll() async {
    _scheduledIds.clear();
    if (_plugin == null || _pluginUnavailable || !_initialized) return;
    try {
      await _plugin.cancelAll();
    } on MissingPluginException {
      _pluginUnavailable = true;
    } catch (_) {}
  }
}
