import 'package:equatable/equatable.dart';

enum ReminderType { medication, routine, activity, otherMedication }

enum ReminderStatus { pending, completed, skipped, missed }

enum DoseLoggedBy { elder, familyAssisted }

class ReminderEntity extends Equatable {
  const ReminderEntity({
    required this.reminderId,
    required this.elderId,
    required this.elderName,
    required this.type,
    required this.title,
    required this.scheduledTime,
    required this.timeLabelAr,
    required this.timeLabelEn,
    required this.repeatPattern,
    required this.status,
    this.completedAt,
    this.loggedBy,
    this.loggedByName,
    this.durationDays,
    this.dosage,
    this.instructions,
    this.startDate,
    this.remainingPills,
    this.dosageForm = 'tablet',
    this.dosePerIntake = 'حبة واحدة',
    this.mealTiming = 'بعد الأكل مباشرة',
    this.lowStockThreshold = 5,
    this.scheduledTimes = const [],
    this.selectedWeekdays = const [],
  });

  final String reminderId;
  final String elderId;
  final String elderName;
  final ReminderType type;
  final String title;
  final DateTime scheduledTime;
  final String timeLabelAr;
  final String timeLabelEn;
  final String repeatPattern;
  final ReminderStatus status;
  final DateTime? completedAt;
  final DoseLoggedBy? loggedBy;
  final String? loggedByName;
  final int? durationDays;
  final String? dosage;
  final String? instructions;
  final DateTime? startDate;
  final int? remainingPills;
  final String dosageForm;
  final String dosePerIntake;
  final String mealTiming;
  final int lowStockThreshold;
  final List<String> scheduledTimes;
  final List<String> selectedWeekdays;

  bool get isCompleted => status == ReminderStatus.completed;
  bool get isPending => status == ReminderStatus.pending;
  bool get isSkipped => status == ReminderStatus.skipped;
  bool get isMissed => status == ReminderStatus.missed;

  bool get isMedication =>
      type == ReminderType.medication || type == ReminderType.otherMedication;

  bool get isLowStock =>
      isMedication &&
      remainingPills != null &&
      remainingPills! <= lowStockThreshold;

  String formattedTime({required bool isArabic}) =>
      isArabic ? timeLabelAr : timeLabelEn;

  int rawElapsedDays({DateTime? now}) {
    if (startDate == null) return 1;
    final ref = now ?? DateTime.now();
    final diff = ref.difference(startDate!).inDays + 1;
    return diff < 1 ? 1 : diff;
  }

  int currentDay({DateTime? now}) {
    final elapsed = rawElapsedDays(now: now);
    if (durationDays != null && elapsed > durationDays!) return durationDays!;
    return elapsed;
  }

  int? daysRemaining({DateTime? now}) {
    if (durationDays == null) return null;
    final remaining = durationDays! - rawElapsedDays(now: now) + 1;
    return remaining < 0 ? 0 : remaining;
  }

  double progressRatio({DateTime? now}) {
    if (durationDays == null || durationDays == 0) return 1.0;
    final ratio = currentDay(now: now) / durationDays!;
    return ratio.clamp(0.0, 1.0);
  }

  factory ReminderEntity.fromJson(Map<String, dynamic> json) {
    final rawStatus = (json['status'] ?? 'pending').toString();
    final rawType = (json['type'] ?? 'medication').toString();
    final rawLoggedBy = json['logged_by']?.toString();
    final rawThreshold = json['low_stock_threshold'];

    List<String> strList(dynamic raw) {
      if (raw is List) {
        return raw.map((e) => e.toString()).toList(growable: false);
      }
      return const [];
    }

    DateTime parseScheduled() {
      final raw = json['scheduled_time'] ?? json['scheduled_at'];
      if (raw != null) {
        final parsed = DateTime.tryParse(raw.toString());
        if (parsed != null) return parsed;
      }
      final tod = (json['time_of_day'] ?? json['time_24h'])?.toString() ?? '';
      final match = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(tod.trim());
      if (match != null) {
        final now = DateTime.now();
        final h = int.tryParse(match.group(1)!) ?? 9;
        final m = int.tryParse(match.group(2)!) ?? 0;
        return DateTime(now.year, now.month, now.day, h.clamp(0, 23), m.clamp(0, 59));
      }
      return DateTime.now();
    }

    final parsedScheduled = parseScheduled();
    String fallbackTimeAr() {
      final h = parsedScheduled.hour;
      final m = parsedScheduled.minute.toString().padLeft(2, '0');
      final isPm = h >= 12;
      final h12 = h % 12 == 0 ? 12 : h % 12;
      return '$h12:$m ${isPm ? 'م' : 'ص'}';
    }

    String fallbackTimeEn() {
      final h = parsedScheduled.hour;
      final m = parsedScheduled.minute.toString().padLeft(2, '0');
      final isPm = h >= 12;
      final h12 = h % 12 == 0 ? 12 : h % 12;
      return '$h12:$m ${isPm ? 'PM' : 'AM'}';
    }

    final labelAr = (json['time_label_ar'] ?? json['time_label'] ?? '')
        .toString();
    final labelEn = (json['time_label_en'] ?? json['time_label'] ?? '')
        .toString();

    return ReminderEntity(
      reminderId: (json['reminder_id'] ?? json['id'] ?? '').toString(),
      elderId: (json['elder_id'] ?? json['user_id'] ?? 'elder_nadia')
          .toString(),
      elderName: (json['elder_name'] ?? 'الحجة نادية سعيد').toString(),
      type: ReminderType.values.firstWhere(
        (e) => e.name == rawType,
        orElse: () => ReminderType.medication,
      ),
      title: (json['title'] ?? '').toString(),
      scheduledTime: parsedScheduled,
      timeLabelAr: labelAr.isNotEmpty ? labelAr : fallbackTimeAr(),
      timeLabelEn: labelEn.isNotEmpty ? labelEn : fallbackTimeEn(),
      repeatPattern: (json['repeat_pattern'] ?? 'يومياً').toString(),
      status: ReminderStatus.values.firstWhere(
        (e) => e.name == rawStatus,
        orElse: () => ReminderStatus.pending,
      ),
      completedAt: json['completed_at'] != null
          ? DateTime.tryParse(json['completed_at'].toString())
          : null,
      loggedBy: rawLoggedBy != null
          ? DoseLoggedBy.values.where((e) => e.name == rawLoggedBy).firstOrNull
          : null,
      loggedByName: json['logged_by_name']?.toString(),
      durationDays: json['duration_days'] is int
          ? json['duration_days'] as int
          : int.tryParse(json['duration_days']?.toString() ?? ''),
      dosage: json['dosage']?.toString(),
      instructions: json['instructions']?.toString(),
      startDate: json['start_date'] != null
          ? DateTime.tryParse(json['start_date'].toString())
          : null,
      remainingPills: json['remaining_pills'] is int
          ? json['remaining_pills'] as int
          : int.tryParse(json['remaining_pills']?.toString() ?? ''),
      dosageForm: (json['dosage_form'] ?? 'tablet').toString(),
      dosePerIntake: (json['dose_per_intake'] ?? 'حبة واحدة').toString(),
      mealTiming: (json['meal_timing'] ?? 'بعد الأكل مباشرة').toString(),
      lowStockThreshold: rawThreshold is int
          ? rawThreshold
          : int.tryParse(rawThreshold?.toString() ?? '') ?? 5,
      scheduledTimes: strList(json['scheduled_times']),
      selectedWeekdays: strList(json['selected_weekdays']),
    );
  }

  Map<String, dynamic> toJson() {
    final hh = scheduledTime.hour.toString().padLeft(2, '0');
    final mm = scheduledTime.minute.toString().padLeft(2, '0');
    return {
      'reminder_id': reminderId,
      'elder_id': elderId,
      'elder_name': elderName,
      'type': type.name,
      'title': title,
      'scheduled_time': scheduledTime.toIso8601String(),
      'time_of_day': '$hh:$mm',
      'timezone': 'Africa/Cairo',
      'time_label_ar': timeLabelAr,
      'time_label_en': timeLabelEn,
      'repeat_pattern': repeatPattern,
      'status': status.name,
      'completed_at': completedAt?.toIso8601String(),
      'logged_by': loggedBy?.name,
      'logged_by_name': loggedByName,
      'duration_days': durationDays,
      'dosage': dosage,
      'instructions': instructions,
      'start_date': startDate?.toIso8601String(),
      'remaining_pills': remainingPills,
      'dosage_form': dosageForm,
      'dose_per_intake': dosePerIntake,
      'meal_timing': mealTiming,
      'low_stock_threshold': lowStockThreshold,
      'scheduled_times': scheduledTimes,
      'selected_weekdays': selectedWeekdays,
    };
  }

  ReminderEntity copyWith({
    String? reminderId,
    String? elderId,
    String? elderName,
    ReminderType? type,
    String? title,
    DateTime? scheduledTime,
    String? timeLabelAr,
    String? timeLabelEn,
    String? repeatPattern,
    ReminderStatus? status,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    DoseLoggedBy? loggedBy,
    String? loggedByName,
    bool clearLoggedBy = false,
    int? durationDays,
    String? dosage,
    String? instructions,
    DateTime? startDate,
    int? remainingPills,
    String? dosageForm,
    String? dosePerIntake,
    String? mealTiming,
    int? lowStockThreshold,
    List<String>? scheduledTimes,
    List<String>? selectedWeekdays,
  }) {
    return ReminderEntity(
      reminderId: reminderId ?? this.reminderId,
      elderId: elderId ?? this.elderId,
      elderName: elderName ?? this.elderName,
      type: type ?? this.type,
      title: title ?? this.title,
      scheduledTime: scheduledTime ?? this.scheduledTime,
      timeLabelAr: timeLabelAr ?? this.timeLabelAr,
      timeLabelEn: timeLabelEn ?? this.timeLabelEn,
      repeatPattern: repeatPattern ?? this.repeatPattern,
      status: status ?? this.status,
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
      loggedBy: clearLoggedBy ? null : (loggedBy ?? this.loggedBy),
      loggedByName: clearLoggedBy ? null : (loggedByName ?? this.loggedByName),
      durationDays: durationDays ?? this.durationDays,
      dosage: dosage ?? this.dosage,
      instructions: instructions ?? this.instructions,
      startDate: startDate ?? this.startDate,
      remainingPills: remainingPills ?? this.remainingPills,
      dosageForm: dosageForm ?? this.dosageForm,
      dosePerIntake: dosePerIntake ?? this.dosePerIntake,
      mealTiming: mealTiming ?? this.mealTiming,
      lowStockThreshold: lowStockThreshold ?? this.lowStockThreshold,
      scheduledTimes: scheduledTimes ?? this.scheduledTimes,
      selectedWeekdays: selectedWeekdays ?? this.selectedWeekdays,
    );
  }

  @override
  List<Object?> get props => [
    reminderId,
    elderId,
    elderName,
    type,
    title,
    scheduledTime,
    timeLabelAr,
    timeLabelEn,
    repeatPattern,
    status,
    completedAt,
    loggedBy,
    loggedByName,
    durationDays,
    dosage,
    instructions,
    startDate,
    remainingPills,
    dosageForm,
    dosePerIntake,
    mealTiming,
    lowStockThreshold,
    scheduledTimes,
    selectedWeekdays,
  ];
}
