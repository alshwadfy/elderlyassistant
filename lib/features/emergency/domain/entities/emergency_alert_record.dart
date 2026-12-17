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
    this.lat,
    this.lng,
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
  final double? lat;
  final double? lng;

  bool get isActive => status == AlertEscalationStatus.active;
  bool get isAcknowledged => status == AlertEscalationStatus.acknowledged;

  String sourceLabel({required bool isArabic}) =>
      isArabic ? sourceLabelAr : sourceLabelEn;

  factory EmergencyAlertRecord.fromJson(Map<String, dynamic> json) {
    final rawStatus = (json['status'] ?? 'active').toString().toLowerCase();
    final parsedStatus = switch (rawStatus) {
      'acknowledged' => AlertEscalationStatus.acknowledged,
      'resolved' => AlertEscalationStatus.resolved,
      'cancelled' || 'cancelled_by_elder' => AlertEscalationStatus.cancelled,
      _ => AlertEscalationStatus.active,
    };
    double? parseDouble(dynamic v) {
      if (v is num) return v.toDouble();
      return v != null ? double.tryParse(v.toString()) : null;
    }

    final src = (json['source'] ?? json['alert_type'] ?? 'button').toString();
    final defaultSrcAr = src == 'voice'
        ? 'تنبيه طوارئ عبر المساعد الصوتي'
        : 'زر المساعدة في التطبيق';
    final defaultSrcEn = src == 'voice'
        ? 'Voice assistant emergency trigger'
        : 'In-app help button';

    return EmergencyAlertRecord(
      alertId: (json['event_id'] ?? json['alert_id'] ?? json['id'] ?? '')
          .toString(),
      elderId: (json['elder_id'] ?? json['user_id'] ?? 'elder_nadia')
          .toString(),
      elderName: (json['elder_name'] ?? 'الحجة نادية سعيد').toString(),
      sourceLabelAr: (json['source_label_ar'] ?? defaultSrcAr).toString(),
      sourceLabelEn: (json['source_label_en'] ?? defaultSrcEn).toString(),
      address: (json['address'] ?? '').toString(),
      triggeredAt:
          DateTime.tryParse(
            (json['triggered_at'] ?? json['created_at'] ?? '').toString(),
          ) ??
          DateTime.now(),
      status: parsedStatus,
      respondedBy: (json['responder_name'] ?? json['responded_by'])?.toString(),
      respondedAt: json['acknowledged_at'] != null
          ? DateTime.tryParse(json['acknowledged_at'].toString())
          : null,
      lat: parseDouble(json['lat'] ?? json['latitude']),
      lng: parseDouble(json['lng'] ?? json['longitude']),
    );
  }

  Map<String, dynamic> toJson() => {
    'event_id': alertId,
    'elder_id': elderId,
    'elder_name': elderName,
    'source_label_ar': sourceLabelAr,
    'source_label_en': sourceLabelEn,
    'address': address,
    'triggered_at': triggeredAt.toIso8601String(),
    'status': status.name,
    if (respondedBy != null) 'responder_name': respondedBy,
    if (respondedAt != null) 'acknowledged_at': respondedAt!.toIso8601String(),
    if (lat != null) 'lat': lat,
    if (lng != null) 'lng': lng,
  };

  EmergencyAlertRecord copyWith({
    String? alertId,
    AlertEscalationStatus? status,
    String? respondedBy,
    DateTime? respondedAt,
    double? lat,
    double? lng,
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
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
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
    lat,
    lng,
  ];
}
