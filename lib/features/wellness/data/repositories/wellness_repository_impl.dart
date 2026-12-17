import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/utils/date_formatters.dart';
import '../../domain/entities/daily_habits_entity.dart';
import '../../domain/repositories/wellness_repository.dart';

class WellnessRepositoryImpl implements WellnessRepository {
  WellnessRepositoryImpl({SharedPreferences? preferences})
    : _prefs = preferences,
      _habits = _loadInitial(preferences);

  static const _kHabitsKey = 'rafiq_wellness_habits_v1';

  final SharedPreferences? _prefs;
  Map<String, DailyHabitsEntity> _habits;

  final StreamController<Map<String, DailyHabitsEntity>> _controller =
      StreamController<Map<String, DailyHabitsEntity>>.broadcast(sync: true);

  static const Map<String, DailyHabitsEntity> initialHabits = {
    'elder_nadia': DailyHabitsEntity(
      elderId: 'elder_nadia',
      waterCups: 6,
      waterGoalCups: 8,
      waterReminderEnabled: true,
      waterIntervalHours: 2,
      lastWaterLogAr: '1:00 م',
      lastWaterLogEn: '1:00 PM',
      walkingMinutes: 15,
      walkingGoalMinutes: 25,
      walkingReminderEnabled: true,
      walkingIntervalHours: 3,
      lastWalkingLogAr: '11:15 ص',
      lastWalkingLogEn: '11:15 AM',
    ),
    'elder_kamal': DailyHabitsEntity(
      elderId: 'elder_kamal',
      waterCups: 5,
      waterGoalCups: 7,
      waterReminderEnabled: true,
      waterIntervalHours: 3,
      lastWaterLogAr: '12:30 م',
      lastWaterLogEn: '12:30 PM',
      walkingMinutes: 10,
      walkingGoalMinutes: 20,
      walkingReminderEnabled: true,
      walkingIntervalHours: 24,
      lastWalkingLogAr: '10:00 ص',
      lastWalkingLogEn: '10:00 AM',
    ),
    'elder_soad': DailyHabitsEntity(
      elderId: 'elder_soad',
      waterCups: 4,
      waterGoalCups: 6,
      waterReminderEnabled: true,
      waterIntervalHours: 2,
      lastWaterLogAr: '11:45 ص',
      lastWaterLogEn: '11:45 AM',
      walkingMinutes: 10,
      walkingGoalMinutes: 15,
      walkingReminderEnabled: false,
      walkingIntervalHours: 24,
      lastWalkingLogAr: 'وقت غير مسجّل',
      lastWalkingLogEn: 'Not logged yet',
    ),
  };

  static Map<String, DailyHabitsEntity> _loadInitial(SharedPreferences? prefs) {
    final base = Map<String, DailyHabitsEntity>.from(initialHabits);
    if (prefs == null) return base;
    try {
      final raw = prefs.getString(_kHabitsKey);
      if (raw == null || raw.isEmpty) return base;
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        decoded.forEach((k, v) {
          if (v is Map) {
            base[k.toString()] = DailyHabitsEntity.fromJson(
              v.map((key, val) => MapEntry(key.toString(), val)),
            );
          }
        });
      }
    } catch (_) {}
    return base;
  }

  void _publish(DailyHabitsEntity next) {
    _habits = Map<String, DailyHabitsEntity>.unmodifiable({
      ..._habits,
      next.elderId: next,
    });
    if (!_controller.isClosed) {
      _controller.add(_habits);
    }
    final prefs = _prefs;
    if (prefs != null) {
      final encoded = jsonEncode({
        for (final entry in _habits.entries) entry.key: entry.value.toJson(),
      });
      unawaited(prefs.setString(_kHabitsKey, encoded));
    }
  }

  @override
  Map<String, DailyHabitsEntity> get currentHabits => Map.unmodifiable(_habits);

  @override
  Stream<Map<String, DailyHabitsEntity>> watchHabits() => _controller.stream;

  @override
  DailyHabitsEntity habitsFor(String elderId) =>
      _habits[elderId] ?? DailyHabitsEntity(elderId: elderId);

  @override
  void logWaterCup(String elderId) {
    final cur = habitsFor(elderId);
    final now = DateTime.now();
    _publish(
      cur.copyWith(
        waterCups: cur.waterCups + 1,
        lastWaterLogAr: DateFormatters.formatTime(now, isArabic: true),
        lastWaterLogEn: DateFormatters.formatTime(now, isArabic: false),
      ),
    );
  }

  @override
  void undoWaterCup(String elderId) {
    final cur = habitsFor(elderId);
    if (cur.waterCups <= 0) return;
    _publish(cur.copyWith(waterCups: cur.waterCups - 1));
  }

  @override
  void updateWaterPlan({
    required String elderId,
    required int goalCups,
    required bool reminderEnabled,
    required int intervalHours,
  }) {
    final cur = habitsFor(elderId);
    _publish(
      cur.copyWith(
        waterGoalCups: goalCups.clamp(1, 20),
        waterReminderEnabled: reminderEnabled,
        waterIntervalHours: intervalHours,
      ),
    );
  }

  @override
  void logWalkingMinutes(String elderId, {int delta = 5}) {
    final cur = habitsFor(elderId);
    final now = DateTime.now();
    _publish(
      cur.copyWith(
        walkingMinutes: cur.walkingMinutes + delta,
        lastWalkingLogAr: DateFormatters.formatTime(now, isArabic: true),
        lastWalkingLogEn: DateFormatters.formatTime(now, isArabic: false),
      ),
    );
  }

  @override
  void undoWalkingMinutes(String elderId, {int delta = 5}) {
    final cur = habitsFor(elderId);
    final next = (cur.walkingMinutes - delta).clamp(0, 300);
    _publish(cur.copyWith(walkingMinutes: next));
  }

  @override
  void updateWalkingPlan({
    required String elderId,
    required int goalMinutes,
    required bool reminderEnabled,
    required int intervalHours,
  }) {
    final cur = habitsFor(elderId);
    _publish(
      cur.copyWith(
        walkingGoalMinutes: goalMinutes.clamp(5, 180),
        walkingReminderEnabled: reminderEnabled,
        walkingIntervalHours: intervalHours,
      ),
    );
  }

  @override
  void dispose() {
    _controller.close();
  }
}
