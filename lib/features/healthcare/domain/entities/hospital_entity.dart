import 'package:equatable/equatable.dart';

class HospitalEntity extends Equatable {
  const HospitalEntity({
    required this.providerId,
    required this.name,
    required this.type,
    required this.address,
    required this.distanceKm,
    required this.estimatedMinutes,
    this.latitude = 30.0912,
    this.longitude = 31.3245,
    this.specialties = const [],
    this.phone = '+20 2 2415 0001',
    this.distanceLabelAr = '',
    this.distanceLabelEn = '',
  });

  final String providerId;
  final String name;
  final String type;
  final String address;
  final double distanceKm;
  final int estimatedMinutes;
  final double latitude;
  final double longitude;
  final List<String> specialties;
  final String phone;
  final String distanceLabelAr;
  final String distanceLabelEn;

  String distanceLabel({required bool isArabic}) {
    if (isArabic && distanceLabelAr.isNotEmpty) return distanceLabelAr;
    if (!isArabic && distanceLabelEn.isNotEmpty) return distanceLabelEn;
    return isArabic
        ? '$distanceKm كم • $estimatedMinutes دقائق بالسيارة'
        : '$distanceKm km • $estimatedMinutes min drive';
  }

  @override
  List<Object?> get props => [
    providerId,
    name,
    type,
    address,
    distanceKm,
    estimatedMinutes,
    latitude,
    longitude,
    specialties,
    phone,
    distanceLabelAr,
    distanceLabelEn,
  ];
}
