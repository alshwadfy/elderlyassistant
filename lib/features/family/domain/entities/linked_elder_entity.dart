import 'package:equatable/equatable.dart';

class LinkedElderEntity extends Equatable {
  const LinkedElderEntity({
    required this.elderId,
    required this.name,
    required this.age,
    required this.relationAr,
    required this.relationEn,
    required this.conditionsAr,
    required this.conditionsEn,
    required this.initials,
    required this.homeAddress,
    this.phone = '0100 123 4567',
    this.pairingCode = 'RFQ-4829',
  });

  final String elderId;
  final String name;
  final int age;
  final String relationAr;
  final String relationEn;
  final String conditionsAr;
  final String conditionsEn;
  final String initials;
  final String homeAddress;
  final String phone;
  final String pairingCode;

  String relation({required bool isArabic}) =>
      isArabic ? relationAr : relationEn;
  String conditions({required bool isArabic}) =>
      isArabic ? conditionsAr : conditionsEn;

  LinkedElderEntity copyWith({
    String? name,
    String? homeAddress,
    String? conditionsAr,
    String? conditionsEn,
  }) {
    return LinkedElderEntity(
      elderId: elderId,
      name: name ?? this.name,
      age: age,
      relationAr: relationAr,
      relationEn: relationEn,
      conditionsAr: conditionsAr ?? this.conditionsAr,
      conditionsEn: conditionsEn ?? this.conditionsEn,
      initials: initials,
      homeAddress: homeAddress ?? this.homeAddress,
      phone: phone,
      pairingCode: pairingCode,
    );
  }

  @override
  List<Object?> get props => [
    elderId,
    name,
    age,
    relationAr,
    relationEn,
    conditionsAr,
    conditionsEn,
    initials,
    homeAddress,
    phone,
    pairingCode,
  ];
}
