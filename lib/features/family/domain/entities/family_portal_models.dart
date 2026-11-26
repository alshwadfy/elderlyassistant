import 'package:equatable/equatable.dart';

class SeniorMedicalProfile extends Equatable {
  const SeniorMedicalProfile({
    required this.elderId,
    required this.bloodType,
    required this.allergies,
    required this.chronicConditions,
    required this.doctorName,
    required this.doctorSpecialty,
    required this.doctorPhone,
    required this.emergencyNotes,
    required this.updatedAtAr,
    required this.updatedAtEn,
  });

  final String elderId;
  final String bloodType;
  final List<String> allergies;
  final List<String> chronicConditions;
  final String doctorName;
  final String doctorSpecialty;
  final String doctorPhone;
  final String emergencyNotes;
  final String updatedAtAr;
  final String updatedAtEn;

  String updatedLabel({required bool isArabic}) =>
      isArabic ? updatedAtAr : updatedAtEn;

  SeniorMedicalProfile copyWith({
    String? bloodType,
    List<String>? allergies,
    List<String>? chronicConditions,
    String? doctorName,
    String? doctorSpecialty,
    String? doctorPhone,
    String? emergencyNotes,
    String? updatedAtAr,
    String? updatedAtEn,
  }) {
    return SeniorMedicalProfile(
      elderId: elderId,
      bloodType: bloodType ?? this.bloodType,
      allergies: allergies ?? this.allergies,
      chronicConditions: chronicConditions ?? this.chronicConditions,
      doctorName: doctorName ?? this.doctorName,
      doctorSpecialty: doctorSpecialty ?? this.doctorSpecialty,
      doctorPhone: doctorPhone ?? this.doctorPhone,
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
    chronicConditions,
    doctorName,
    doctorSpecialty,
    doctorPhone,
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

class SafeZoneConfig extends Equatable {
  const SafeZoneConfig({
    required this.elderId,
    required this.homeAddress,
    required this.centerLat,
    required this.centerLng,
    this.radiusMeters = 150,
    this.isInsideSafeZone = true,
    this.lastSeenAr = 'في المنزل · منذ 10 دقائق',
    this.lastSeenEn = 'At home · 10 min ago',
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

  String title({required bool isArabic}) => isArabic ? titleAr : titleEn;
  String subtitle({required bool isArabic}) =>
      isArabic ? subtitleAr : subtitleEn;
  String timeLabel({required bool isArabic}) =>
      isArabic ? timeLabelAr : timeLabelEn;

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
  ];
}
