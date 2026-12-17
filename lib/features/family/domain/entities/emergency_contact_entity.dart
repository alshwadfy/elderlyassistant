import 'package:equatable/equatable.dart';

class EmergencyContactEntity extends Equatable {
  const EmergencyContactEntity({
    required this.contactId,
    required this.name,
    required this.relation,
    required this.phone,
    required this.priorityOrder,
    this.elderId = 'elder_nadia',
    this.isEmergencyContact = true,
  });

  final String contactId;
  final String elderId;
  final String name;
  final String relation;
  final String phone;
  final int priorityOrder;
  final bool isEmergencyContact;

  factory EmergencyContactEntity.fromJson(Map<String, dynamic> json) {
    final rawPriority = json['priority_order'] ?? json['priorityOrder'];
    return EmergencyContactEntity(
      contactId: (json['contact_id'] ?? json['id'] ?? '').toString(),
      elderId: (json['elder_id'] ?? json['user_id'] ?? 'elder_nadia')
          .toString(),
      name: (json['name'] ?? json['contact_name'] ?? '').toString(),
      relation: (json['relation'] ?? json['relationship'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      priorityOrder: rawPriority is int
          ? rawPriority
          : int.tryParse(rawPriority?.toString() ?? '') ?? 1,
      isEmergencyContact: json['is_emergency_contact'] != false &&
          json['is_emergency'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
    'contact_id': contactId,
    'elder_id': elderId,
    'name': name,
    'relation': relation,
    'phone': phone,
    'priority_order': priorityOrder,
    'is_emergency_contact': isEmergencyContact,
  };

  EmergencyContactEntity copyWith({
    String? contactId,
    String? elderId,
    String? name,
    String? relation,
    String? phone,
    int? priorityOrder,
    bool? isEmergencyContact,
  }) {
    return EmergencyContactEntity(
      contactId: contactId ?? this.contactId,
      elderId: elderId ?? this.elderId,
      name: name ?? this.name,
      relation: relation ?? this.relation,
      phone: phone ?? this.phone,
      priorityOrder: priorityOrder ?? this.priorityOrder,
      isEmergencyContact: isEmergencyContact ?? this.isEmergencyContact,
    );
  }

  @override
  List<Object?> get props => [
    contactId,
    elderId,
    name,
    relation,
    phone,
    priorityOrder,
    isEmergencyContact,
  ];
}
