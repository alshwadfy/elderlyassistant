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
