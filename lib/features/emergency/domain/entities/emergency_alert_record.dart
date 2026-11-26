import 'package:equatable/equatable.dart';

enum AlertEscalationStatus { active, acknowledged, resolved, cancelled }

class EmergencyAlertRecord extends Equatable {
  const EmergencyAlertRecord({
    required this.alertId,
    required this.elderId,
    required this.elderName,
    required this.sourceLabelAr,
    required this.sourceLabelEn,
    required this.address,
    required this.triggeredAt,
    this.status = AlertEscalationStatus.active,
    this.respondedBy,
    this.respondedAt,
  });

  final String alertId;
  final String elderId;
  final String elderName;
  final String sourceLabelAr;
  final String sourceLabelEn;
  final String address;
  final DateTime triggeredAt;
  final AlertEscalationStatus status;
  final String? respondedBy;
  final DateTime? respondedAt;

  bool get isActive => status == AlertEscalationStatus.active;
  bool get isAcknowledged => status == AlertEscalationStatus.acknowledged;

  String sourceLabel({required bool isArabic}) =>
      isArabic ? sourceLabelAr : sourceLabelEn;

  EmergencyAlertRecord copyWith({
    String? alertId,
    AlertEscalationStatus? status,
    String? respondedBy,
    DateTime? respondedAt,
  }) {
    return EmergencyAlertRecord(
      alertId: alertId ?? this.alertId,
      elderId: elderId,
      elderName: elderName,
      sourceLabelAr: sourceLabelAr,
      sourceLabelEn: sourceLabelEn,
      address: address,
      triggeredAt: triggeredAt,
      status: status ?? this.status,
      respondedBy: respondedBy ?? this.respondedBy,
      respondedAt: respondedAt ?? this.respondedAt,
    );
  }

  @override
  List<Object?> get props => [
    alertId,
    elderId,
    elderName,
    sourceLabelAr,
    sourceLabelEn,
    address,
    triggeredAt,
    status,
    respondedBy,
    respondedAt,
  ];
}
