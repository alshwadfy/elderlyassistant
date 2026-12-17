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

  factory LinkedElderEntity.fromJson(Map<String, dynamic> json) {
    final name = (json['name'] ?? json['full_name'] ?? '').toString();
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    String computeInitials() {
      if (parts.isEmpty) return 'ن';
      final start =
          parts.length >= 2 && (parts.first == 'الحجة' || parts.first == 'الحاج')
          ? 1
          : 0;
      final c1 = String.fromCharCode(parts[start].runes.first);
      if (parts.length <= start + 1) return c1;
      final c2 = String.fromCharCode(parts[start + 1].runes.first);
      return '$c1.$c2';
    }

    final rawAge = json['age'];
    final relationFallback = (json['relation'] ?? 'الأم').toString();
    final condFallback = json['chronic_conditions'] is List
        ? (json['chronic_conditions'] as List).join(' · ')
        : (json['conditions'] ?? '').toString();

    return LinkedElderEntity(
      elderId: (json['elder_id'] ?? json['user_id'] ?? json['id'] ?? '')
          .toString(),
      name: name,
      age: rawAge is int ? rawAge : int.tryParse(rawAge?.toString() ?? '') ?? 65,
      relationAr: (json['relation_ar'] ?? relationFallback).toString(),
      relationEn: (json['relation_en'] ?? relationFallback).toString(),
      conditionsAr: (json['conditions_ar'] ?? condFallback).toString(),
      conditionsEn: (json['conditions_en'] ?? condFallback).toString(),
      initials: (json['initials']?.toString().isNotEmpty == true)
          ? json['initials'].toString()
          : computeInitials(),
      homeAddress: (json['home_address'] ?? json['address'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      pairingCode: (json['pairing_code'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'elder_id': elderId,
    'name': name,
    'age': age,
    'relation_ar': relationAr,
    'relation_en': relationEn,
    'conditions_ar': conditionsAr,
    'conditions_en': conditionsEn,
    'initials': initials,
    'home_address': homeAddress,
    'phone': phone,
    'pairing_code': pairingCode,
  };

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
