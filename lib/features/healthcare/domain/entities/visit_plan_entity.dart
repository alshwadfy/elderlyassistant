import 'package:equatable/equatable.dart';

enum VisitStatus { upcoming, past, cancelled }

class VisitPlanEntity extends Equatable {
  const VisitPlanEntity({
    required this.appointmentId,
    required this.elderId,
    required this.elderName,
    required this.doctorId,
    required this.doctorName,
    required this.doctorType,
    required this.hospitalName,
    required this.department,
    required this.specialty,
    required this.dateTime,
    required this.dateLabelAr,
    required this.dateLabelEn,
    required this.timeLabelAr,
    required this.timeLabelEn,
    required this.address,
    required this.companionName,
    required this.companionRelation,
    required this.companionPhone,
    required this.familyNote,
    required this.status,
    this.reminderEnabled = true,
  });

  final String appointmentId;
  final String elderId;
  final String elderName;
  final String doctorId;
  final String doctorName;
  final String doctorType;
  final String hospitalName;
  final String department;
  final String specialty;
  final DateTime dateTime;
  final String dateLabelAr;
  final String dateLabelEn;
  final String timeLabelAr;
  final String timeLabelEn;
  final String address;
  final String companionName;
  final String companionRelation;
  final String companionPhone;
  final String familyNote;
  final VisitStatus status;
  final bool reminderEnabled;

  String dateLabel({required bool isArabic}) =>
      isArabic ? dateLabelAr : dateLabelEn;
  String timeLabel({required bool isArabic}) =>
      isArabic ? timeLabelAr : timeLabelEn;

  factory VisitPlanEntity.fromJson(Map<String, dynamic> json) {
    final rawStatus = (json['status'] ?? 'upcoming').toString().toLowerCase();
    return VisitPlanEntity(
      appointmentId:
          (json['appointment_id'] ?? json['visit_id'] ?? json['id'] ?? '')
              .toString(),
      elderId: (json['elder_id'] ?? json['user_id'] ?? 'elder_nadia')
          .toString(),
      elderName: (json['elder_name'] ?? 'الحجة نادية سعيد').toString(),
      doctorId:
          (json['hospital_id'] ??
                  json['provider_id'] ??
                  json['doctor_id'] ??
                  'hosp_agami')
              .toString(),
      doctorName: (json['doctor_name'] ?? '').toString(),
      doctorType: (json['doctor_type'] ?? '').toString(),
      hospitalName: (json['hospital_name'] ?? 'مستشفى العجمي النموذجي')
          .toString(),
      department: (json['department'] ?? 'العيادات الخارجية').toString(),
      specialty: (json['specialty'] ?? 'القلب').toString(),
      dateTime: json['scheduled_at'] != null
          ? (DateTime.tryParse(json['scheduled_at'].toString()) ??
                DateTime.now())
          : DateTime.now(),
      dateLabelAr: (json['date_label_ar'] ?? '').toString(),
      dateLabelEn: (json['date_label_en'] ?? '').toString(),
      timeLabelAr: (json['time_label_ar'] ?? '10:00 ص').toString(),
      timeLabelEn: (json['time_label_en'] ?? '10:00 AM').toString(),
      address: (json['address'] ?? '').toString(),
      companionName: (json['companion_name'] ?? 'فاطمة حسن').toString(),
      companionRelation:
          (json['companion_relation'] ?? 'الابنة · المرافق المحدد').toString(),
      companionPhone: (json['companion_phone'] ?? '+20 10 1234 5678')
          .toString(),
      familyNote: (json['family_note'] ?? json['notes'] ?? '').toString(),
      status: VisitStatus.values.firstWhere(
        (s) => s.name == rawStatus,
        orElse: () => VisitStatus.upcoming,
      ),
      reminderEnabled: json['reminder_enabled'] != false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'appointment_id': appointmentId,
      'user_id': elderId,
      'elder_name': elderName,
      'provider_id': doctorId,
      'doctor_name': doctorName,
      'doctor_type': doctorType,
      'hospital_name': hospitalName,
      'department': department,
      'specialty': specialty,
      'scheduled_at': dateTime.toIso8601String(),
      'date_label_ar': dateLabelAr,
      'date_label_en': dateLabelEn,
      'time_label_ar': timeLabelAr,
      'time_label_en': timeLabelEn,
      'address': address,
      'companion_name': companionName,
      'companion_relation': companionRelation,
      'companion_phone': companionPhone,
      'family_note': familyNote,
      'status': status.name,
      'reminder_enabled': reminderEnabled,
    };
  }

  VisitPlanEntity copyWith({
    String? appointmentId,
    String? elderId,
    String? elderName,
    String? doctorId,
    String? doctorName,
    String? doctorType,
    String? hospitalName,
    String? department,
    String? specialty,
    DateTime? dateTime,
    String? dateLabelAr,
    String? dateLabelEn,
    String? timeLabelAr,
    String? timeLabelEn,
    String? address,
    String? companionName,
    String? companionRelation,
    String? companionPhone,
    String? familyNote,
    VisitStatus? status,
    bool? reminderEnabled,
  }) {
    return VisitPlanEntity(
      appointmentId: appointmentId ?? this.appointmentId,
      elderId: elderId ?? this.elderId,
      elderName: elderName ?? this.elderName,
      doctorId: doctorId ?? this.doctorId,
      doctorName: doctorName ?? this.doctorName,
      doctorType: doctorType ?? this.doctorType,
      hospitalName: hospitalName ?? this.hospitalName,
      department: department ?? this.department,
      specialty: specialty ?? this.specialty,
      dateTime: dateTime ?? this.dateTime,
      dateLabelAr: dateLabelAr ?? this.dateLabelAr,
      dateLabelEn: dateLabelEn ?? this.dateLabelEn,
      timeLabelAr: timeLabelAr ?? this.timeLabelAr,
      timeLabelEn: timeLabelEn ?? this.timeLabelEn,
      address: address ?? this.address,
      companionName: companionName ?? this.companionName,
      companionRelation: companionRelation ?? this.companionRelation,
      companionPhone: companionPhone ?? this.companionPhone,
      familyNote: familyNote ?? this.familyNote,
      status: status ?? this.status,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
    );
  }

  @override
  List<Object?> get props => [
    appointmentId,
    elderId,
    elderName,
    doctorId,
    doctorName,
    doctorType,
    hospitalName,
    department,
    specialty,
    dateTime,
    dateLabelAr,
    dateLabelEn,
    timeLabelAr,
    timeLabelEn,
    address,
    companionName,
    companionRelation,
    companionPhone,
    familyNote,
    status,
    reminderEnabled,
  ];
}
