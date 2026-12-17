import 'package:equatable/equatable.dart';

class HospitalEntity extends Equatable {
  const HospitalEntity({
    required this.providerId,
    required this.name,
    required this.type,
    required this.address,
    required this.distanceKm,
    required this.estimatedMinutes,
    this.elderId = 'elder_nadia',
    this.addedByCaregiverName = 'فاطمة حسن',
    this.latitude = 31.0982,
    this.longitude = 29.7654,
    this.specialties = const [],
    this.phone = '+20 3 4370 001',
    this.notes = '',
    this.distanceLabelAr = '',
    this.distanceLabelEn = '',
    this.is24hEmergency = false,
  });

  final String providerId;
  final String elderId;
  final String addedByCaregiverName;
  final String name;
  final String type;
  final String address;
  final double distanceKm;
  final int estimatedMinutes;
  final double latitude;
  final double longitude;
  final List<String> specialties;
  final String phone;
  final String notes;
  final String distanceLabelAr;
  final String distanceLabelEn;
  final bool is24hEmergency;

  String distanceLabel({required bool isArabic}) {
    if (isArabic && distanceLabelAr.isNotEmpty) return distanceLabelAr;
    if (!isArabic && distanceLabelEn.isNotEmpty) return distanceLabelEn;
    return isArabic
        ? '$distanceKm كم • $estimatedMinutes دقائق بالسيارة'
        : '$distanceKm km • $estimatedMinutes min drive';
  }

  HospitalEntity copyWith({
    String? providerId,
    String? elderId,
    String? addedByCaregiverName,
    String? name,
    String? type,
    String? address,
    double? distanceKm,
    int? estimatedMinutes,
    double? latitude,
    double? longitude,
    List<String>? specialties,
    String? phone,
    String? notes,
    String? distanceLabelAr,
    String? distanceLabelEn,
    bool? is24hEmergency,
  }) {
    return HospitalEntity(
      providerId: providerId ?? this.providerId,
      elderId: elderId ?? this.elderId,
      addedByCaregiverName: addedByCaregiverName ?? this.addedByCaregiverName,
      name: name ?? this.name,
      type: type ?? this.type,
      address: address ?? this.address,
      distanceKm: distanceKm ?? this.distanceKm,
      estimatedMinutes: estimatedMinutes ?? this.estimatedMinutes,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      specialties: specialties ?? this.specialties,
      phone: phone ?? this.phone,
      notes: notes ?? this.notes,
      distanceLabelAr: distanceLabelAr ?? this.distanceLabelAr,
      distanceLabelEn: distanceLabelEn ?? this.distanceLabelEn,
      is24hEmergency: is24hEmergency ?? this.is24hEmergency,
    );
  }

  factory HospitalEntity.fromJson(Map<String, dynamic> json) {
    final rawSpecs = json['specialties'];
    final specs = rawSpecs is List
        ? rawSpecs.map((e) => e.toString()).toList()
        : const <String>[];
    final rawDist = json['distance_km'] ?? json['distanceKm'];
    final rawMins = json['estimated_minutes'] ?? json['estimatedMinutes'];
    final rawLat = json['latitude'] ?? json['lat'];
    final rawLng = json['longitude'] ?? json['lng'];

    return HospitalEntity(
      providerId:
          (json['provider_id'] ?? json['hospital_id'] ?? json['id'] ?? '')
              .toString(),
      elderId: (json['elder_id'] ?? json['user_id'] ?? 'elder_nadia')
          .toString(),
      addedByCaregiverName:
          (json['added_by_caregiver_name'] ??
                  json['caregiver_name'] ??
                  json['created_by_caregiver_name'] ??
                  json['created_by_caregiver_id'] ??
                  'فاطمة حسن')
              .toString(),
      name: (json['name'] ?? '').toString(),
      type: (json['type'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      distanceKm: rawDist is num
          ? rawDist.toDouble()
          : double.tryParse(rawDist?.toString() ?? '') ?? 1.5,
      estimatedMinutes: rawMins is int
          ? rawMins
          : int.tryParse(rawMins?.toString() ?? '') ?? 5,
      latitude: rawLat is num
          ? rawLat.toDouble()
          : double.tryParse(rawLat?.toString() ?? '') ?? 31.0982,
      longitude: rawLng is num
          ? rawLng.toDouble()
          : double.tryParse(rawLng?.toString() ?? '') ?? 29.7654,
      specialties: specs,
      phone: (json['phone'] ?? '+20 3 4370 001').toString(),
      notes: (json['notes'] ?? '').toString(),
      distanceLabelAr: (json['distance_label_ar'] ?? '').toString(),
      distanceLabelEn: (json['distance_label_en'] ?? '').toString(),
      is24hEmergency:
          json['is_24h_emergency'] == true || json['is24hEmergency'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
    'hospital_id': providerId,
    'user_id': elderId,
    'added_by_caregiver_name': addedByCaregiverName,
    'name': name,
    'type': type,
    'address': address,
    'distance_km': distanceKm,
    'estimated_minutes': estimatedMinutes,
    'latitude': latitude,
    'longitude': longitude,
    'specialties': specialties,
    'phone': phone,
    'notes': notes,
    'is_24h_emergency': is24hEmergency,
  };

  @override
  List<Object?> get props => [
    providerId,
    elderId,
    addedByCaregiverName,
    name,
    type,
    address,
    distanceKm,
    estimatedMinutes,
    latitude,
    longitude,
    specialties,
    phone,
    notes,
    distanceLabelAr,
    distanceLabelEn,
    is24hEmergency,
  ];
}
