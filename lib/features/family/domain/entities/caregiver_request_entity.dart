import 'package:equatable/equatable.dart';

enum CaregiverRequestStatus { pending, approved, declined }

class CaregiverRequestEntity extends Equatable {
  const CaregiverRequestEntity({
    required this.requestId,
    required this.caregiverName,
    required this.role,
    required this.phone,
    required this.requestedAt,
    this.status = CaregiverRequestStatus.pending,
  });

  final String requestId;
  final String caregiverName;
  final String role;
  final String phone;
  final DateTime requestedAt;
  final CaregiverRequestStatus status;

  bool get isPending => status == CaregiverRequestStatus.pending;
  bool get isApproved => status == CaregiverRequestStatus.approved;

  factory CaregiverRequestEntity.fromJson(Map<String, dynamic> json) {
    final rawStatus = (json['status'] ?? 'pending').toString().toLowerCase();
    return CaregiverRequestEntity(
      requestId: (json['request_id'] ?? json['link_id'] ?? json['id'] ?? '')
          .toString(),
      caregiverName:
          (json['caregiver_name'] ?? json['name'] ?? '').toString(),
      role: (json['relation'] ?? json['role'] ?? 'فرد من العائلة').toString(),
      phone: (json['phone'] ?? json['caregiver_phone'] ?? '').toString(),
      requestedAt:
          DateTime.tryParse(
            (json['requested_at'] ?? json['created_at'] ?? '').toString(),
          ) ??
          DateTime.now(),
      status: CaregiverRequestStatus.values.firstWhere(
        (s) => s.name == rawStatus,
        orElse: () => CaregiverRequestStatus.pending,
      ),
    );
  }

  Map<String, dynamic> toJson() => {
    'request_id': requestId,
    'caregiver_name': caregiverName,
    'role': role,
    'phone': phone,
    'requested_at': requestedAt.toIso8601String(),
    'status': status.name,
  };

  CaregiverRequestEntity copyWith({CaregiverRequestStatus? status}) {
    return CaregiverRequestEntity(
      requestId: requestId,
      caregiverName: caregiverName,
      role: role,
      phone: phone,
      requestedAt: requestedAt,
      status: status ?? this.status,
    );
  }

  @override
  List<Object?> get props => [
    requestId,
    caregiverName,
    role,
    phone,
    requestedAt,
    status,
  ];
}
