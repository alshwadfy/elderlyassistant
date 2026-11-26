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

  bool get isCompleted => status == ReminderStatus.completed;
  bool get isPending => status == ReminderStatus.pending;
  bool get isSkipped => status == ReminderStatus.skipped;
  bool get isMissed => status == ReminderStatus.missed;

  bool get isMedication =>
      type == ReminderType.medication || type == ReminderType.otherMedication;

  bool get isLowStock =>
      isMedication && remainingPills != null && remainingPills! <= 5;

  String formattedTime({required bool isArabic}) =>
      isArabic ? timeLabelAr : timeLabelEn;

  /// Raw elapsed days since `startDate` without premature upper clamping so
  /// `daysRemaining` accurately reports `0` when a treatment course has finished.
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

    return ReminderEntity(
      reminderId: (json['reminder_id'] ?? '').toString(),
      elderId: (json['elder_id'] ?? json['user_id'] ?? 'elder_hassan')
          .toString(),
      elderName: (json['elder_name'] ?? 'حسن إبراهيم').toString(),
      type: ReminderType.values.firstWhere(
        (e) => e.name == rawType,
        orElse: () => ReminderType.medication,
      ),
      title: (json['title'] ?? '').toString(),
      scheduledTime: json['scheduled_time'] != null
          ? DateTime.parse(json['scheduled_time'].toString())
          : DateTime.now(),
      timeLabelAr: (json['time_label_ar'] ?? '').toString(),
      timeLabelEn: (json['time_label_en'] ?? '').toString(),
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
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'reminder_id': reminderId,
      'elder_id': elderId,
      'elder_name': elderName,
      'type': type.name,
      'title': title,
      'scheduled_time': scheduledTime.toIso8601String(),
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
  ];
}
