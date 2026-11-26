import 'package:equatable/equatable.dart';
import '../utils/json_map.dart';

enum ElderLiveStatus { active, idle, alert }

enum AlertSeverity { low, medium, high }

class ElderStatusUpdate extends Equatable {
  const ElderStatusUpdate({
    required this.elderId,
    required this.status,
    required this.timestamp,
    this.location,
  });

  final String elderId;
  final ElderLiveStatus status;
  final DateTime timestamp;
  final String? location;

  factory ElderStatusUpdate.fromJson(Map<String, dynamic> json) {
    return ElderStatusUpdate(
      elderId: JsonMap.requiredString(json, 'elderId'),
      status: _parseElderStatus(JsonMap.requiredString(json, 'status')),
      timestamp: JsonMap.requiredIsoDate(json, 'timestamp'),
      location: JsonMap.optionalString(json, 'location'),
    );
  }

  @override
  List<Object?> get props => [elderId, status, timestamp, location];
}

class AlertTriggered extends Equatable {
  const AlertTriggered({
    required this.alertId,
    required this.elderId,
    required this.alertType,
    required this.severity,
    required this.timestamp,
  });

  final String alertId;
  final String elderId;
  final String alertType;
  final AlertSeverity severity;
  final DateTime timestamp;

  factory AlertTriggered.fromJson(Map<String, dynamic> json) {
    return AlertTriggered(
      alertId: JsonMap.requiredString(json, 'alertId'),
      elderId: JsonMap.requiredString(json, 'elderId'),
      alertType: JsonMap.requiredString(json, 'alertType'),
      severity: _parseSeverity(JsonMap.requiredString(json, 'severity')),
      timestamp: JsonMap.requiredIsoDate(json, 'timestamp'),
    );
  }

  @override
  List<Object?> get props => [alertId, elderId, alertType, severity, timestamp];
}

class EmergencyAckEvent extends Equatable {
  const EmergencyAckEvent({
    required this.eventId,
    required this.responderName,
    required this.timestamp,
  });

  final String eventId;
  final String responderName;
  final DateTime timestamp;

  factory EmergencyAckEvent.fromJson(Map<String, dynamic> json) {
    return EmergencyAckEvent(
      eventId: JsonMap.requiredString(json, 'eventId'),
      responderName: JsonMap.requiredString(json, 'responderName'),
      timestamp: JsonMap.requiredIsoDate(json, 'timestamp'),
    );
  }

  @override
  List<Object?> get props => [eventId, responderName, timestamp];
}

class ConnectionAck extends Equatable {
  const ConnectionAck({required this.connected, required this.elderId});

  final bool connected;
  final String elderId;

  factory ConnectionAck.fromJson(Map<String, dynamic> json) {
    return ConnectionAck(
      connected: JsonMap.requiredBool(json, 'connected'),
      elderId: JsonMap.requiredString(json, 'elderId'),
    );
  }

  @override
  List<Object?> get props => [connected, elderId];
}

class ReminderSyncedEvent extends Equatable {
  const ReminderSyncedEvent({required this.payload});

  final Map<String, dynamic> payload;

  factory ReminderSyncedEvent.fromJson(Map<String, dynamic> json) {
    return ReminderSyncedEvent(payload: Map<String, dynamic>.from(json));
  }

  @override
  List<Object?> get props => [payload];
}

class VisitPlanSyncedEvent extends Equatable {
  const VisitPlanSyncedEvent({required this.payload});

  final Map<String, dynamic> payload;

  factory VisitPlanSyncedEvent.fromJson(Map<String, dynamic> json) {
    return VisitPlanSyncedEvent(payload: Map<String, dynamic>.from(json));
  }

  @override
  List<Object?> get props => [payload];
}

ElderLiveStatus _parseElderStatus(String raw) {
  return switch (raw.toLowerCase()) {
    'idle' => ElderLiveStatus.idle,
    'alert' => ElderLiveStatus.alert,
    _ => ElderLiveStatus.active,
  };
}

AlertSeverity _parseSeverity(String raw) {
  return switch (raw.toLowerCase()) {
    'medium' => AlertSeverity.medium,
    'high' => AlertSeverity.high,
    _ => AlertSeverity.low,
  };
}
