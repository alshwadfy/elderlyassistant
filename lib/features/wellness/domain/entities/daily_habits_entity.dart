import 'dart:convert';

import 'package:equatable/equatable.dart';

class DailyHabitsEntity extends Equatable {
  const DailyHabitsEntity({
    required this.elderId,
    this.waterCups = 6,
    this.waterGoalCups = 8,
    this.waterReminderEnabled = true,
    this.waterIntervalHours = 2,
    this.lastWaterLogAr = '1:00 م',
    this.lastWaterLogEn = '1:00 PM',
    this.weeklyWaterRatios = const [0.85, 0.75, 1.0, 0.88, 0.75, 0.90, 0.86],
    this.walkingMinutes = 15,
    this.walkingGoalMinutes = 25,
    this.walkingReminderEnabled = true,
    this.walkingIntervalHours = 3,
    this.lastWalkingLogAr = '11:15 ص',
    this.lastWalkingLogEn = '11:15 AM',
    this.weeklyWalkingRatios = const [0.80, 0.90, 1.0, 0.85, 0.92, 0.88, 0.90],
  });

  final String elderId;
  final int waterCups;
  final int waterGoalCups;
  final bool waterReminderEnabled;
  final int waterIntervalHours;
  final String lastWaterLogAr;
  final String lastWaterLogEn;
  final List<double> weeklyWaterRatios;

  final int walkingMinutes;
  final int walkingGoalMinutes;
  final bool walkingReminderEnabled;
  final int walkingIntervalHours;
  final String lastWalkingLogAr;
  final String lastWalkingLogEn;
  final List<double> weeklyWalkingRatios;

  int get waterRemainingCups =>
      waterCups >= waterGoalCups ? 0 : waterGoalCups - waterCups;
  double get waterProgress =>
      waterGoalCups <= 0 ? 1.0 : (waterCups / waterGoalCups).clamp(0.0, 1.0);
  int get weeklyWaterPercent => weeklyWaterRatios.isEmpty
      ? 86
      : ((weeklyWaterRatios.reduce((a, b) => a + b) /
                    weeklyWaterRatios.length) *
                100)
            .round();

  int get walkingRemainingMinutes =>
      walkingMinutes >= walkingGoalMinutes ? 0 : walkingGoalMinutes - walkingMinutes;
  double get walkingProgress => walkingGoalMinutes <= 0
      ? 1.0
      : (walkingMinutes / walkingGoalMinutes).clamp(0.0, 1.0);
  int get weeklyWalkingPercent => weeklyWalkingRatios.isEmpty
      ? 90
      : ((weeklyWalkingRatios.reduce((a, b) => a + b) /
                    weeklyWalkingRatios.length) *
                100)
            .round();

  String lastWaterLabel({required bool isArabic}) =>
      isArabic ? lastWaterLogAr : lastWaterLogEn;

  String lastWalkingLabel({required bool isArabic}) =>
      isArabic ? lastWalkingLogAr : lastWalkingLogEn;

  factory DailyHabitsEntity.fromJson(Map<String, dynamic> json) {
    List<double> ratios(dynamic raw, List<double> fallback) {
      if (raw is List && raw.isNotEmpty) {
        return raw
            .map((e) => double.tryParse(e.toString()) ?? 0.8)
            .toList(growable: false);
      }
      return fallback;
    }

    int pickInt(String key, int fallback) {
      final v = json[key];
      if (v is int) return v;
      return int.tryParse(v?.toString() ?? '') ?? fallback;
    }

    return DailyHabitsEntity(
      elderId: (json['elder_id'] ?? 'elder_nadia').toString(),
      waterCups: pickInt('water_cups', 6),
      waterGoalCups: pickInt('water_goal_cups', 8),
      waterReminderEnabled: json['water_reminder_enabled'] != false,
      waterIntervalHours: pickInt('water_interval_hours', 2),
      lastWaterLogAr: (json['last_water_log_ar'] ?? '1:00 م').toString(),
      lastWaterLogEn: (json['last_water_log_en'] ?? '1:00 PM').toString(),
      weeklyWaterRatios: ratios(
        json['weekly_water_ratios'],
        const [0.85, 0.75, 1.0, 0.88, 0.75, 0.90, 0.86],
      ),
      walkingMinutes: pickInt('walking_minutes', 15),
      walkingGoalMinutes: pickInt('walking_goal_minutes', 25),
      walkingReminderEnabled: json['walking_reminder_enabled'] != false,
      walkingIntervalHours: pickInt('walking_interval_hours', 3),
      lastWalkingLogAr: (json['last_walking_log_ar'] ?? '11:15 ص').toString(),
      lastWalkingLogEn: (json['last_walking_log_en'] ?? '11:15 AM').toString(),
      weeklyWalkingRatios: ratios(
        json['weekly_walking_ratios'],
        const [0.80, 0.90, 1.0, 0.85, 0.92, 0.88, 0.90],
      ),
    );
  }

  Map<String, dynamic> toJson() => {
    'elder_id': elderId,
    'water_cups': waterCups,
    'water_goal_cups': waterGoalCups,
    'water_reminder_enabled': waterReminderEnabled,
    'water_interval_hours': waterIntervalHours,
    'last_water_log_ar': lastWaterLogAr,
    'last_water_log_en': lastWaterLogEn,
    'weekly_water_ratios': weeklyWaterRatios,
    'walking_minutes': walkingMinutes,
    'walking_goal_minutes': walkingGoalMinutes,
    'walking_reminder_enabled': walkingReminderEnabled,
    'walking_interval_hours': walkingIntervalHours,
    'last_walking_log_ar': lastWalkingLogAr,
    'last_walking_log_en': lastWalkingLogEn,
    'weekly_walking_ratios': weeklyWalkingRatios,
  };

  String encode() => jsonEncode(toJson());

  DailyHabitsEntity copyWith({
    int? waterCups,
    int? waterGoalCups,
    bool? waterReminderEnabled,
    int? waterIntervalHours,
    String? lastWaterLogAr,
    String? lastWaterLogEn,
    List<double>? weeklyWaterRatios,
    int? walkingMinutes,
    int? walkingGoalMinutes,
    bool? walkingReminderEnabled,
    int? walkingIntervalHours,
    String? lastWalkingLogAr,
    String? lastWalkingLogEn,
    List<double>? weeklyWalkingRatios,
  }) {
    return DailyHabitsEntity(
      elderId: elderId,
      waterCups: waterCups ?? this.waterCups,
      waterGoalCups: waterGoalCups ?? this.waterGoalCups,
      waterReminderEnabled: waterReminderEnabled ?? this.waterReminderEnabled,
      waterIntervalHours: waterIntervalHours ?? this.waterIntervalHours,
      lastWaterLogAr: lastWaterLogAr ?? this.lastWaterLogAr,
      lastWaterLogEn: lastWaterLogEn ?? this.lastWaterLogEn,
      weeklyWaterRatios: weeklyWaterRatios ?? this.weeklyWaterRatios,
      walkingMinutes: walkingMinutes ?? this.walkingMinutes,
      walkingGoalMinutes: walkingGoalMinutes ?? this.walkingGoalMinutes,
      walkingReminderEnabled:
          walkingReminderEnabled ?? this.walkingReminderEnabled,
      walkingIntervalHours: walkingIntervalHours ?? this.walkingIntervalHours,
      lastWalkingLogAr: lastWalkingLogAr ?? this.lastWalkingLogAr,
      lastWalkingLogEn: lastWalkingLogEn ?? this.lastWalkingLogEn,
      weeklyWalkingRatios: weeklyWalkingRatios ?? this.weeklyWalkingRatios,
    );
  }

  @override
  List<Object?> get props => [
    elderId,
    waterCups,
    waterGoalCups,
    waterReminderEnabled,
    waterIntervalHours,
    lastWaterLogAr,
    lastWaterLogEn,
    weeklyWaterRatios,
    walkingMinutes,
    walkingGoalMinutes,
    walkingReminderEnabled,
    walkingIntervalHours,
    lastWalkingLogAr,
    lastWalkingLogEn,
    weeklyWalkingRatios,
  ];
}
