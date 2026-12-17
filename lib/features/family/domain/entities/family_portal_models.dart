import 'package:equatable/equatable.dart';

enum AllergySeverity { high, moderate, low }

extension AllergySeverityLabel on AllergySeverity {
  String label({required bool isArabic}) => switch (this) {
    AllergySeverity.high => isArabic ? 'خطورة عالية' : 'High Severity',
    AllergySeverity.moderate => isArabic ? 'خطورة متوسطة' : 'Moderate Severity',
    AllergySeverity.low => isArabic ? 'خطورة خفيفة' : 'Low Severity',
  };
}

class AllergyItem extends Equatable {
  const AllergyItem({
    required this.name,
    this.severity = AllergySeverity.high,
    this.noteAr = '',
    this.noteEn = '',
  });

  final String name;
  final AllergySeverity severity;
  final String noteAr;
  final String noteEn;

  String note({required bool isArabic}) => isArabic ? noteAr : noteEn;

  factory AllergyItem.fromJson(Map<String, dynamic> json) {
    final rawSev = (json['severity'] ?? 'high').toString().toLowerCase();
    return AllergyItem(
      name: (json['allergy_name'] ?? json['name'] ?? '').toString(),
      severity: AllergySeverity.values.firstWhere(
        (e) => e.name == rawSev,
        orElse: () => AllergySeverity.high,
      ),
      noteAr: (json['note_ar'] ?? json['notes'] ?? '').toString(),
      noteEn: (json['note_en'] ?? json['notes'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'allergy_name': name,
    'severity': severity.name,
    'note_ar': noteAr,
    'note_en': noteEn,
  };

  AllergyItem copyWith({
    String? name,
    AllergySeverity? severity,
    String? noteAr,
    String? noteEn,
  }) {
    return AllergyItem(
      name: name ?? this.name,
      severity: severity ?? this.severity,
      noteAr: noteAr ?? this.noteAr,
      noteEn: noteEn ?? this.noteEn,
    );
  }

  @override
  List<Object?> get props => [name, severity, noteAr, noteEn];
}

class TreatingDoctorItem extends Equatable {
  const TreatingDoctorItem({
    required this.doctorId,
    required this.name,
    required this.specialty,
    required this.phone,
    this.isPrimary = false,
  });

  final String doctorId;
  final String name;
  final String specialty;
  final String phone;
  final bool isPrimary;

  factory TreatingDoctorItem.fromJson(Map<String, dynamic> json) {
    return TreatingDoctorItem(
      doctorId: (json['doctor_id'] ?? json['id'] ?? '').toString(),
      name: (json['doctor_name'] ?? json['name'] ?? '').toString(),
      specialty: (json['doctor_specialty'] ?? json['specialty'] ?? '')
          .toString(),
      phone: (json['doctor_phone'] ?? json['phone'] ?? '').toString(),
      isPrimary: json['is_primary'] == true || json['isPrimary'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
    'doctor_id': doctorId,
    'name': name,
    'doctor_name': name,
    'specialty': specialty,
    'doctor_specialty': specialty,
    'phone': phone,
    'doctor_phone': phone,
    'is_primary': isPrimary,
  };

  TreatingDoctorItem copyWith({
    String? name,
    String? specialty,
    String? phone,
    bool? isPrimary,
  }) {
    return TreatingDoctorItem(
      doctorId: doctorId,
      name: name ?? this.name,
      specialty: specialty ?? this.specialty,
      phone: phone ?? this.phone,
      isPrimary: isPrimary ?? this.isPrimary,
    );
  }

  @override
  List<Object?> get props => [doctorId, name, specialty, phone, isPrimary];
}

enum AccessibilityCareProfile {
  largeTextVoice,
  hearingImpairment,
  lowVision,
  motorSupport,
}

extension AccessibilityCareProfileLabels on AccessibilityCareProfile {
  String title({required bool isArabic}) => switch (this) {
    AccessibilityCareProfile.largeTextVoice =>
      isArabic ? 'المساعدة: خط واضح وصوت' : 'Care: Clear Text & Voice',
    AccessibilityCareProfile.hearingImpairment =>
      isArabic ? 'المساعدة: اهتزاز وتنبيه مرئي' : 'Care: Hearing & Vibration',
    AccessibilityCareProfile.lowVision =>
      isArabic ? 'المساعدة: تباين عالٍ وقارئ شاشة' : 'Care: Low Vision Support',
    AccessibilityCareProfile.motorSupport =>
      isArabic ? 'المساعدة: أزرار كبيرة وحماية الارتعاش' : 'Care: Motor & Tremor Support',
  };

  String subtitle({required bool isArabic}) => switch (this) {
    AccessibilityCareProfile.largeTextVoice =>
      isArabic ? 'قراءة مريحة وتذكير صوتي هادئ' : 'Comfortable reading & calm voice alerts',
    AccessibilityCareProfile.hearingImpairment =>
      isArabic ? 'تنبيهات اهتزاز قوية وإضاءة واضحة' : 'Strong haptic alerts & visual flash',
    AccessibilityCareProfile.lowVision =>
      isArabic ? 'خط كبير وتباين ألوان فائق الوضوح' : 'Extra large typography & high contrast',
    AccessibilityCareProfile.motorSupport =>
      isArabic ? 'مساحات لمس واسعة ومنع الضغط المزدوج' : 'Large tap targets & tremor guard',
  };
}

class SeniorMedicalProfile extends Equatable {
  const SeniorMedicalProfile({
    required this.elderId,
    required this.bloodType,
    this.allergies = const [],
    this.allergyItems = const [],
    required this.chronicConditions,
    this.doctorName = '',
    this.doctorSpecialty = '',
    this.doctorPhone = '',
    this.doctors = const [],
    this.careProfile = AccessibilityCareProfile.largeTextVoice,
    this.birthDateAr = '',
    this.birthDateEn = '',
    required this.emergencyNotes,
    required this.updatedAtAr,
    required this.updatedAtEn,
  });

  final String elderId;
  final String bloodType;
  final List<String> allergies;
  final List<AllergyItem> allergyItems;
  final List<String> chronicConditions;
  final String doctorName;
  final String doctorSpecialty;
  final String doctorPhone;
  final List<TreatingDoctorItem> doctors;
  final AccessibilityCareProfile careProfile;
  final String birthDateAr;
  final String birthDateEn;
  final String emergencyNotes;
  final String updatedAtAr;
  final String updatedAtEn;

  List<AllergyItem> get effectiveAllergies {
    if (allergyItems.isNotEmpty) return allergyItems;
    return allergies
        .map((a) => AllergyItem(name: a, severity: AllergySeverity.high))
        .toList(growable: false);
  }

  List<TreatingDoctorItem> get effectiveDoctors {
    if (doctors.isNotEmpty) return doctors;
    if (doctorName.trim().isEmpty) return const [];
    return [
      TreatingDoctorItem(
        doctorId: 'doc_primary_$elderId',
        name: doctorName,
        specialty: doctorSpecialty,
        phone: doctorPhone,
        isPrimary: true,
      ),
    ];
  }

  TreatingDoctorItem? get primaryDoctor =>
      effectiveDoctors.where((d) => d.isPrimary).firstOrNull ??
      effectiveDoctors.firstOrNull;

  String get resolvedDoctorName => primaryDoctor?.name ?? doctorName;
  String get resolvedDoctorSpecialty =>
      primaryDoctor?.specialty ?? doctorSpecialty;
  String get resolvedDoctorPhone => primaryDoctor?.phone ?? doctorPhone;

  String birthDate({required bool isArabic}) =>
      isArabic ? birthDateAr : birthDateEn;

  String updatedLabel({required bool isArabic}) =>
      isArabic ? updatedAtAr : updatedAtEn;

  static AccessibilityCareProfile _parseCareProfile(String raw) {
    final normalized = raw.trim().toLowerCase().replaceAll('-', '_');
    return switch (normalized) {
      'hearingimpairment' || 'hearing_impairment' =>
        AccessibilityCareProfile.hearingImpairment,
      'lowvision' || 'low_vision' => AccessibilityCareProfile.lowVision,
      'motorsupport' || 'motor_support' =>
        AccessibilityCareProfile.motorSupport,
      _ => AccessibilityCareProfile.largeTextVoice,
    };
  }

  static String _careProfileToSnake(AccessibilityCareProfile profile) =>
      switch (profile) {
        AccessibilityCareProfile.largeTextVoice => 'large_text_voice',
        AccessibilityCareProfile.hearingImpairment => 'hearing_impairment',
        AccessibilityCareProfile.lowVision => 'low_vision',
        AccessibilityCareProfile.motorSupport => 'motor_support',
      };

  factory SeniorMedicalProfile.fromJson(Map<String, dynamic> json) {
    final rawAllergies = json['allergies'];
    final allergiesList = <String>[];
    final parsedAllergyItems = <AllergyItem>[];
    if (rawAllergies is List) {
      for (final item in rawAllergies) {
        if (item is Map) {
          final parsed = AllergyItem.fromJson(
            item.map((k, v) => MapEntry(k.toString(), v)),
          );
          if (parsed.name.isNotEmpty) {
            parsedAllergyItems.add(parsed);
            allergiesList.add(parsed.name);
          }
        } else {
          final name = item.toString().trim();
          if (name.isNotEmpty) {
            allergiesList.add(name);
          }
        }
      }
    }

    final rawAllergyItems = json['allergy_items'];
    if (rawAllergyItems is List && rawAllergyItems.isNotEmpty) {
      parsedAllergyItems
        ..clear()
        ..addAll(
          rawAllergyItems.whereType<Map>().map(
            (m) => AllergyItem.fromJson(
              m.map((k, v) => MapEntry(k.toString(), v)),
            ),
          ),
        );
      if (allergiesList.isEmpty) {
        allergiesList.addAll(parsedAllergyItems.map((e) => e.name));
      }
    }

    final rawConditions = json['chronic_conditions'];
    final conditionsList = rawConditions is List
        ? rawConditions
              .map((e) {
                if (e is Map) {
                  return (e['condition_name'] ?? e['name'] ?? '').toString();
                }
                return e.toString();
              })
              .where((s) => s.trim().isNotEmpty)
              .toList(growable: false)
        : const <String>[];

    final rawDocs = json['doctors'] ?? json['treating_doctors'];
    final docsList = rawDocs is List
        ? rawDocs
              .whereType<Map>()
              .map(
                (m) => TreatingDoctorItem.fromJson(
                  m.map((k, v) => MapEntry(k.toString(), v)),
                ),
              )
              .toList(growable: false)
        : const <TreatingDoctorItem>[];

    final rawProfile = (json['care_profile'] ?? 'large_text_voice').toString();
    final updatedAtRaw = json['updated_at']?.toString() ?? '';
    final updatedByName =
        (json['updated_by_name'] ?? json['medical_updated_by_name'] ?? '')
            .toString();
    final fallbackUpdatedAr = updatedAtRaw.isNotEmpty
        ? (updatedByName.isNotEmpty
              ? 'آخر تحديث: $updatedAtRaw · بواسطة $updatedByName'
              : 'آخر تحديث: $updatedAtRaw')
        : '';
    final fallbackUpdatedEn = updatedAtRaw.isNotEmpty
        ? (updatedByName.isNotEmpty
              ? 'Last updated: $updatedAtRaw · by $updatedByName'
              : 'Last updated: $updatedAtRaw')
        : '';

    return SeniorMedicalProfile(
      elderId: (json['elder_id'] ?? json['user_id'] ?? 'elder_nadia')
          .toString(),
      bloodType: (json['blood_type'] ?? 'O+').toString(),
      allergies: List<String>.unmodifiable(allergiesList),
      allergyItems: List<AllergyItem>.unmodifiable(parsedAllergyItems),
      chronicConditions: conditionsList,
      doctorName: (json['doctor_name'] ?? json['primary_doctor_name'] ?? '')
          .toString(),
      doctorSpecialty:
          (json['doctor_specialty'] ?? json['primary_doctor_specialty'] ?? '')
              .toString(),
      doctorPhone: (json['doctor_phone'] ?? json['primary_doctor_phone'] ?? '')
          .toString(),
      doctors: docsList,
      careProfile: _parseCareProfile(rawProfile),
      birthDateAr: (json['birth_date_ar'] ?? json['birth_date'] ?? '')
          .toString(),
      birthDateEn: (json['birth_date_en'] ?? json['birth_date'] ?? '')
          .toString(),
      emergencyNotes: (json['emergency_notes'] ?? '').toString(),
      updatedAtAr: (json['updated_at_ar']?.toString().isNotEmpty == true)
          ? json['updated_at_ar'].toString()
          : fallbackUpdatedAr,
      updatedAtEn: (json['updated_at_en']?.toString().isNotEmpty == true)
          ? json['updated_at_en'].toString()
          : fallbackUpdatedEn,
    );
  }

  Map<String, dynamic> toJson() => {
    'elder_id': elderId,
    'blood_type': bloodType,
    'allergies': effectiveAllergies
        .map((a) => a.toJson())
        .toList(growable: false),
    'allergy_items': effectiveAllergies
        .map((a) => a.toJson())
        .toList(growable: false),
    'chronic_conditions': chronicConditions,
    'doctor_name': resolvedDoctorName,
    'doctor_specialty': resolvedDoctorSpecialty,
    'doctor_phone': resolvedDoctorPhone,
    'doctors': effectiveDoctors.map((d) => d.toJson()).toList(growable: false),
    'care_profile': _careProfileToSnake(careProfile),
    'birth_date_ar': birthDateAr,
    'birth_date_en': birthDateEn,
    'emergency_notes': emergencyNotes,
    'updated_at_ar': updatedAtAr,
    'updated_at_en': updatedAtEn,
  };

  SeniorMedicalProfile copyWith({
    String? bloodType,
    List<String>? allergies,
    List<AllergyItem>? allergyItems,
    List<String>? chronicConditions,
    String? doctorName,
    String? doctorSpecialty,
    String? doctorPhone,
    List<TreatingDoctorItem>? doctors,
    AccessibilityCareProfile? careProfile,
    String? birthDateAr,
    String? birthDateEn,
    String? emergencyNotes,
    String? updatedAtAr,
    String? updatedAtEn,
  }) {
    final nextAllergyItems = allergyItems ??
        (allergies != null
            ? allergies
                  .map((a) => AllergyItem(name: a, severity: AllergySeverity.high))
                  .toList(growable: false)
            : this.allergyItems);
    final nextAllergies = allergies ??
        (allergyItems != null
            ? allergyItems.map((a) => a.name).toList(growable: false)
            : this.allergies);
    final nextDoctors = doctors ??
        ((doctorName != null || doctorPhone != null || doctorSpecialty != null) &&
                this.doctors.isNotEmpty
            ? [
                this.doctors.first.copyWith(
                  name: doctorName ?? this.doctors.first.name,
                  specialty: doctorSpecialty ?? this.doctors.first.specialty,
                  phone: doctorPhone ?? this.doctors.first.phone,
                ),
                ...this.doctors.skip(1),
              ]
            : this.doctors);

    return SeniorMedicalProfile(
      elderId: elderId,
      bloodType: bloodType ?? this.bloodType,
      allergies: nextAllergies,
      allergyItems: nextAllergyItems,
      chronicConditions: chronicConditions ?? this.chronicConditions,
      doctorName: doctorName ??
          (nextDoctors.isNotEmpty ? nextDoctors.first.name : this.doctorName),
      doctorSpecialty: doctorSpecialty ??
          (nextDoctors.isNotEmpty
              ? nextDoctors.first.specialty
              : this.doctorSpecialty),
      doctorPhone: doctorPhone ??
          (nextDoctors.isNotEmpty ? nextDoctors.first.phone : this.doctorPhone),
      doctors: nextDoctors,
      careProfile: careProfile ?? this.careProfile,
      birthDateAr: birthDateAr ?? this.birthDateAr,
      birthDateEn: birthDateEn ?? this.birthDateEn,
      emergencyNotes: emergencyNotes ?? this.emergencyNotes,
      updatedAtAr: updatedAtAr ?? this.updatedAtAr,
      updatedAtEn: updatedAtEn ?? this.updatedAtEn,
    );
  }

  @override
  List<Object?> get props => [
    elderId,
    bloodType,
    allergies,
    allergyItems,
    chronicConditions,
    doctorName,
    doctorSpecialty,
    doctorPhone,
    doctors,
    careProfile,
    birthDateAr,
    birthDateEn,
    emergencyNotes,
    updatedAtAr,
    updatedAtEn,
  ];
}

class FamilySharingPermissions extends Equatable {
  const FamilySharingPermissions({
    this.shareMissedMeds = true,
    this.shareSosAlerts = true,
    this.shareLocation = true,
    this.caregiverMedNotifs = true,
    this.caregiverDailySummary = true,
  });

  final bool shareMissedMeds;
  final bool shareSosAlerts;
  final bool shareLocation;
  final bool caregiverMedNotifs;
  final bool caregiverDailySummary;

  factory FamilySharingPermissions.fromJson(Map<String, dynamic> json) {
    bool readBool(List<String> keys, {bool fallback = true}) {
      for (final k in keys) {
        if (json[k] is bool) return json[k] as bool;
      }
      return fallback;
    }

    return FamilySharingPermissions(
      shareMissedMeds: readBool(['share_meds', 'share_missed_meds', 'shareMissedMeds']),
      shareSosAlerts: readBool(['share_sos', 'share_sos_alerts', 'shareSosAlerts']),
      shareLocation: readBool(['share_location', 'shareLocation']),
      caregiverMedNotifs: readBool(['caregiver_med_notifs', 'caregiverMedNotifs']),
      caregiverDailySummary: readBool(['caregiver_daily_summary', 'caregiverDailySummary']),
    );
  }

  Map<String, dynamic> toJson() => {
    'share_meds': shareMissedMeds,
    'share_sos': shareSosAlerts,
    'share_location': shareLocation,
    'caregiver_med_notifs': caregiverMedNotifs,
    'caregiver_daily_summary': caregiverDailySummary,
  };

  FamilySharingPermissions copyWith({
    bool? shareMissedMeds,
    bool? shareSosAlerts,
    bool? shareLocation,
    bool? caregiverMedNotifs,
    bool? caregiverDailySummary,
  }) {
    return FamilySharingPermissions(
      shareMissedMeds: shareMissedMeds ?? this.shareMissedMeds,
      shareSosAlerts: shareSosAlerts ?? this.shareSosAlerts,
      shareLocation: shareLocation ?? this.shareLocation,
      caregiverMedNotifs: caregiverMedNotifs ?? this.caregiverMedNotifs,
      caregiverDailySummary:
          caregiverDailySummary ?? this.caregiverDailySummary,
    );
  }

  @override
  List<Object?> get props => [
    shareMissedMeds,
    shareSosAlerts,
    shareLocation,
    caregiverMedNotifs,
    caregiverDailySummary,
  ];
}

/// Foreground-only Home Address configuration for `ساعدني أرجع للبيت` (`1411:12214`).
/// Continuous background geofencing is out of scope (`02_Rafiq_Single_Source_of_Truth.md`).
class SafeZoneConfig extends Equatable {
  const SafeZoneConfig({
    required this.elderId,
    required this.homeAddress,
    required this.centerLat,
    required this.centerLng,
    this.radiusMeters = 150,
    this.isInsideSafeZone = true,
    this.lastSeenAr = 'آخر نشاط: قبل 12 دقيقة',
    this.lastSeenEn = 'Last active: 12 min ago',
  });

  final String elderId;
  final String homeAddress;
  final double centerLat;
  final double centerLng;
  final int radiusMeters;
  final bool isInsideSafeZone;
  final String lastSeenAr;
  final String lastSeenEn;

  String lastSeen({required bool isArabic}) =>
      isArabic ? lastSeenAr : lastSeenEn;

  factory SafeZoneConfig.fromJson(Map<String, dynamic> json) {
    double readDouble(List<String> keys, double fallback) {
      for (final k in keys) {
        final v = json[k];
        if (v is num) return v.toDouble();
        if (v != null) {
          final parsed = double.tryParse(v.toString());
          if (parsed != null) return parsed;
        }
      }
      return fallback;
    }

    return SafeZoneConfig(
      elderId: (json['elder_id'] ?? json['user_id'] ?? 'elder_nadia')
          .toString(),
      homeAddress: (json['home_address'] ?? json['address'] ?? '').toString(),
      centerLat: readDouble(['home_latitude', 'center_lat', 'lat'], 31.0950),
      centerLng: readDouble(['home_longitude', 'center_lng', 'lng'], 29.7610),
      radiusMeters: json['radius_meters'] is int
          ? json['radius_meters'] as int
          : 150,
      isInsideSafeZone: json['is_inside_safe_zone'] != false,
      lastSeenAr: (json['last_seen_ar'] ?? 'آخر نشاط: الآن').toString(),
      lastSeenEn: (json['last_seen_en'] ?? 'Last active: Just now').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'elder_id': elderId,
    'home_address': homeAddress,
    'home_latitude': centerLat,
    'home_longitude': centerLng,
  };

  SafeZoneConfig copyWith({
    String? homeAddress,
    double? centerLat,
    double? centerLng,
    int? radiusMeters,
    bool? isInsideSafeZone,
    String? lastSeenAr,
    String? lastSeenEn,
  }) {
    return SafeZoneConfig(
      elderId: elderId,
      homeAddress: homeAddress ?? this.homeAddress,
      centerLat: centerLat ?? this.centerLat,
      centerLng: centerLng ?? this.centerLng,
      radiusMeters: radiusMeters ?? this.radiusMeters,
      isInsideSafeZone: isInsideSafeZone ?? this.isInsideSafeZone,
      lastSeenAr: lastSeenAr ?? this.lastSeenAr,
      lastSeenEn: lastSeenEn ?? this.lastSeenEn,
    );
  }

  @override
  List<Object?> get props => [
    elderId,
    homeAddress,
    centerLat,
    centerLng,
    radiusMeters,
    isInsideSafeZone,
    lastSeenAr,
    lastSeenEn,
  ];
}

enum FamilyNotificationCategory { all, meds, sos, daily }

class FamilyNotificationItem extends Equatable {
  const FamilyNotificationItem({
    required this.id,
    required this.elderId,
    required this.category,
    required this.titleAr,
    required this.titleEn,
    required this.subtitleAr,
    required this.subtitleEn,
    required this.timeLabelAr,
    required this.timeLabelEn,
    this.isToday = true,
    this.isCritical = false,
    this.isRead = false,
    this.targetScreen,
    this.referenceId,
  });

  final String id;
  final String elderId;
  final FamilyNotificationCategory category;
  final String titleAr;
  final String titleEn;
  final String subtitleAr;
  final String subtitleEn;
  final String timeLabelAr;
  final String timeLabelEn;
  final bool isToday;
  final bool isCritical;
  final bool isRead;
  final String? targetScreen;
  final String? referenceId;

  String title({required bool isArabic}) => isArabic ? titleAr : titleEn;
  String subtitle({required bool isArabic}) =>
      isArabic ? subtitleAr : subtitleEn;
  String timeLabel({required bool isArabic}) =>
      isArabic ? timeLabelAr : timeLabelEn;

  factory FamilyNotificationItem.fromJson(Map<String, dynamic> json) {
    final rawCat = (json['category'] ?? json['type'] ?? 'all')
        .toString()
        .toLowerCase();
    final cat = switch (rawCat) {
      'sos' || 'emergency' => FamilyNotificationCategory.sos,
      'meds' || 'medication' || 'reminder' || 'low_stock' =>
        FamilyNotificationCategory.meds,
      'daily' || 'checkin' || 'check_in' => FamilyNotificationCategory.daily,
      _ => FamilyNotificationCategory.all,
    };
    final createdAt = DateTime.tryParse(
      (json['created_at'] ?? json['timestamp'] ?? '').toString(),
    );
    final now = DateTime.now();
    final computedIsToday = createdAt == null
        ? json['is_today'] != false
        : (createdAt.year == now.year &&
              createdAt.month == now.month &&
              createdAt.day == now.day);
    final titleFallback = (json['title'] ?? '').toString();
    final bodyFallback = (json['body'] ?? json['message'] ?? '').toString();
    final timeFallback = (json['time_label'] ?? '').toString();

    return FamilyNotificationItem(
      id: (json['notification_id'] ?? json['id'] ?? '').toString(),
      elderId: (json['elder_id'] ?? json['user_id'] ?? 'elder_nadia')
          .toString(),
      category: cat,
      titleAr: (json['title_ar'] ?? titleFallback).toString(),
      titleEn: (json['title_en'] ?? titleFallback).toString(),
      subtitleAr: (json['subtitle_ar'] ?? json['body_ar'] ?? bodyFallback)
          .toString(),
      subtitleEn: (json['subtitle_en'] ?? json['body_en'] ?? bodyFallback)
          .toString(),
      timeLabelAr: (json['time_label_ar'] ?? timeFallback).toString(),
      timeLabelEn: (json['time_label_en'] ?? timeFallback).toString(),
      isToday: computedIsToday,
      isCritical:
          json['is_critical'] == true ||
          cat == FamilyNotificationCategory.sos ||
          json['severity']?.toString() == 'high',
      isRead: json['is_read'] == true || json['read'] == true,
      targetScreen: (json['target_screen'] ?? json['targetScreen'])?.toString(),
      referenceId: (json['reference_id'] ?? json['referenceId'])?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'notification_id': id,
    'elder_id': elderId,
    'category': category.name,
    'title_ar': titleAr,
    'title_en': titleEn,
    'subtitle_ar': subtitleAr,
    'subtitle_en': subtitleEn,
    'time_label_ar': timeLabelAr,
    'time_label_en': timeLabelEn,
    'is_today': isToday,
    'is_critical': isCritical,
    'is_read': isRead,
    if (targetScreen != null) 'target_screen': targetScreen,
    if (referenceId != null) 'reference_id': referenceId,
  };

  FamilyNotificationItem copyWith({bool? isRead}) {
    return FamilyNotificationItem(
      id: id,
      elderId: elderId,
      category: category,
      titleAr: titleAr,
      titleEn: titleEn,
      subtitleAr: subtitleAr,
      subtitleEn: subtitleEn,
      timeLabelAr: timeLabelAr,
      timeLabelEn: timeLabelEn,
      isToday: isToday,
      isCritical: isCritical,
      isRead: isRead ?? this.isRead,
      targetScreen: targetScreen,
      referenceId: referenceId,
    );
  }

  @override
  List<Object?> get props => [
    id,
    elderId,
    category,
    titleAr,
    titleEn,
    subtitleAr,
    subtitleEn,
    timeLabelAr,
    timeLabelEn,
    isToday,
    isCritical,
    isRead,
    targetScreen,
    referenceId,
  ];
}

/// Table #20 `SupportReport` (`الإبلاغ عن مشكلة للإدارة` `1411:12668`).
enum SupportReportCategory { alerts, voice, linking, technical }

extension SupportReportCategoryLabel on SupportReportCategory {
  String label({required bool isArabic}) => switch (this) {
    SupportReportCategory.alerts =>
      isArabic ? 'مشكلة في التنبيهات' : 'Alerts Issue',
    SupportReportCategory.voice =>
      isArabic ? 'المساعد الصوتي' : 'Voice Assistant',
    SupportReportCategory.linking => isArabic ? 'ربط الحساب' : 'Account Linking',
    SupportReportCategory.technical => isArabic ? 'أخرى' : 'Other / Technical',
  };
}

enum SupportReportStatus { pending, resolved }

class SupportReportItem extends Equatable {
  const SupportReportItem({
    required this.reportId,
    required this.category,
    required this.description,
    required this.status,
    required this.createdAt,
  });

  final String reportId;
  final SupportReportCategory category;
  final String description;
  final SupportReportStatus status;
  final DateTime createdAt;

  bool get isResolved => status == SupportReportStatus.resolved;

  factory SupportReportItem.fromJson(Map<String, dynamic> json) {
    final rawCat = (json['category'] ?? 'technical').toString().toLowerCase();
    final rawStatus = (json['status'] ?? 'pending').toString().toLowerCase();
    return SupportReportItem(
      reportId: (json['report_id'] ?? json['id'] ?? '').toString(),
      category: SupportReportCategory.values.firstWhere(
        (c) => c.name == rawCat,
        orElse: () => SupportReportCategory.technical,
      ),
      description: (json['description'] ?? '').toString(),
      status: rawStatus == 'resolved'
          ? SupportReportStatus.resolved
          : SupportReportStatus.pending,
      createdAt:
          DateTime.tryParse((json['created_at'] ?? '').toString()) ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
    'report_id': reportId,
    'category': category.name,
    'description': description,
    'status': status.name,
    'created_at': createdAt.toIso8601String(),
  };

  @override
  List<Object?> get props => [reportId, category, description, status, createdAt];
}

/// Table #21 `PlatformBroadcast` (`إشعارات المنصة من الإدارة`).
enum BroadcastAudience { all, caregivers, elders }

enum BroadcastSeverity { info, warning, maintenance }

class PlatformBroadcastItem extends Equatable {
  const PlatformBroadcastItem({
    required this.broadcastId,
    required this.titleAr,
    required this.titleEn,
    required this.messageAr,
    required this.messageEn,
    this.targetAudience = BroadcastAudience.all,
    this.severity = BroadcastSeverity.info,
    this.isDismissed = false,
  });

  final String broadcastId;
  final String titleAr;
  final String titleEn;
  final String messageAr;
  final String messageEn;
  final BroadcastAudience targetAudience;
  final BroadcastSeverity severity;
  final bool isDismissed;

  String title({required bool isArabic}) => isArabic ? titleAr : titleEn;
  String message({required bool isArabic}) => isArabic ? messageAr : messageEn;

  factory PlatformBroadcastItem.fromJson(Map<String, dynamic> json) {
    final rawAud =
        (json['target_audience'] ?? json['audience'] ?? 'all')
            .toString()
            .toLowerCase();
    final rawSev = (json['severity'] ?? 'info').toString().toLowerCase();
    final titleFallback = (json['title'] ?? '').toString();
    final msgFallback = (json['message'] ?? json['body'] ?? '').toString();
    return PlatformBroadcastItem(
      broadcastId: (json['broadcast_id'] ?? json['id'] ?? '').toString(),
      titleAr: (json['title_ar'] ?? titleFallback).toString(),
      titleEn: (json['title_en'] ?? titleFallback).toString(),
      messageAr: (json['message_ar'] ?? msgFallback).toString(),
      messageEn: (json['message_en'] ?? msgFallback).toString(),
      targetAudience: BroadcastAudience.values.firstWhere(
        (a) => a.name == rawAud,
        orElse: () => BroadcastAudience.all,
      ),
      severity: BroadcastSeverity.values.firstWhere(
        (s) => s.name == rawSev,
        orElse: () => BroadcastSeverity.info,
      ),
      isDismissed: json['is_dismissed'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
    'broadcast_id': broadcastId,
    'title_ar': titleAr,
    'title_en': titleEn,
    'message_ar': messageAr,
    'message_en': messageEn,
    'target_audience': targetAudience.name,
    'severity': severity.name,
    'is_dismissed': isDismissed,
  };

  bool appliesToRole({required bool isFamilyRole}) {
    if (isDismissed) return false;
    return switch (targetAudience) {
      BroadcastAudience.all => true,
      BroadcastAudience.caregivers => isFamilyRole,
      BroadcastAudience.elders => !isFamilyRole,
    };
  }

  PlatformBroadcastItem copyWith({bool? isDismissed}) {
    return PlatformBroadcastItem(
      broadcastId: broadcastId,
      titleAr: titleAr,
      titleEn: titleEn,
      messageAr: messageAr,
      messageEn: messageEn,
      targetAudience: targetAudience,
      severity: severity,
      isDismissed: isDismissed ?? this.isDismissed,
    );
  }

  @override
  List<Object?> get props => [
    broadcastId,
    titleAr,
    titleEn,
    messageAr,
    messageEn,
    targetAudience,
    severity,
    isDismissed,
  ];
}
