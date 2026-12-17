import 'package:equatable/equatable.dart';
import '../utils/json_map.dart';

enum ElderLiveStatus { active, idle, alert }

enum AlertSeverity { low, medium, high }

enum EmergencyLifecycleKind {
  escalated,
  cancelled,
  resolved,
  allContactsExhausted,
}

String _pickString(
  Map<String, dynamic> json,
  List<String> keys, {
  String fallback = '',
}) {
  for (final k in keys) {
    final v = json[k];
    if (v != null && v.toString().isNotEmpty) return v.toString();
  }
  return fallback;
}

DateTime _pickDate(Map<String, dynamic> json, List<String> keys) {
  for (final k in keys) {
    final v = json[k];
    if (v != null) {
      final parsed = DateTime.tryParse(v.toString());
      if (parsed != null) return parsed;
    }
  }
  return DateTime.now();
}

double? _pickDouble(Map<String, dynamic> json, List<String> keys) {
  for (final k in keys) {
    final v = json[k];
    if (v is num) return v.toDouble();
    if (v != null) {
      final parsed = double.tryParse(v.toString());
      if (parsed != null) return parsed;
    }
  }
  return null;
}

int? _pickInt(Map<String, dynamic> json, List<String> keys) {
  for (final k in keys) {
    final v = json[k];
    if (v is int) return v;
    if (v != null) {
      final parsed = int.tryParse(v.toString());
      if (parsed != null) return parsed;
    }
  }
  return null;
}

class ElderStatusUpdate extends Equatable {
  const ElderStatusUpdate({
    required this.elderId,
    required this.status,
    required this.timestamp,
    this.location,
    this.mood,
    this.tookMedicines,
    this.waterCups,
    this.walkingMinutes,
  });

  final String elderId;
  final ElderLiveStatus status;
  final DateTime timestamp;
  final String? location;
  final String? mood;
  final bool? tookMedicines;
  final int? waterCups;
  final int? walkingMinutes;

  factory ElderStatusUpdate.fromJson(Map<String, dynamic> json) {
    final elderId = _pickString(json, ['elder_id', 'elderId', 'user_id']);
    final mood = JsonMap.optionalString(json, 'mood');
    final tookMeds = json['took_medicines'] is bool
        ? json['took_medicines'] as bool
        : null;
    final waterCups = _pickInt(json, ['water_cups', 'waterCups']);
    final walkingMinutes = _pickInt(json, [
      'walking_minutes',
      'walkingMinutes',
    ]);

    if (elderId.isEmpty) {
      return ElderStatusUpdate(
        elderId: JsonMap.requiredString(json, 'elderId'),
        status: _parseElderStatus(JsonMap.requiredString(json, 'status')),
        timestamp: JsonMap.requiredIsoDate(json, 'timestamp'),
        location: JsonMap.optionalString(json, 'location'),
        mood: mood,
        tookMedicines: tookMeds,
        waterCups: waterCups,
        walkingMinutes: walkingMinutes,
      );
    }
    return ElderStatusUpdate(
      elderId: elderId,
      status: _parseElderStatus(
        _pickString(json, ['status'], fallback: 'active'),
      ),
      timestamp: _pickDate(json, ['updated_at', 'timestamp', 'created_at']),
      location: JsonMap.optionalString(json, 'location'),
      mood: mood,
      tookMedicines: tookMeds,
      waterCups: waterCups,
      walkingMinutes: walkingMinutes,
    );
  }

  @override
  List<Object?> get props => [
    elderId,
    status,
    timestamp,
    location,
    mood,
    tookMedicines,
    waterCups,
    walkingMinutes,
  ];
}

class AlertTriggered extends Equatable {
  const AlertTriggered({
    required this.alertId,
    required this.elderId,
    required this.alertType,
    required this.severity,
    required this.timestamp,
    this.elderName,
    this.address,
    this.lat,
    this.lng,
    this.source,
  });

  final String alertId;
  final String elderId;
  final String alertType;
  final AlertSeverity severity;
  final DateTime timestamp;
  final String? elderName;
  final String? address;
  final double? lat;
  final double? lng;
  final String? source;

  factory AlertTriggered.fromJson(Map<String, dynamic> json) {
    final alertId = _pickString(json, ['alert_id', 'alertId', 'event_id', 'id']);
    final elderId = _pickString(json, ['elder_id', 'elderId', 'user_id']);
    return AlertTriggered(
      alertId: alertId.isNotEmpty
          ? alertId
          : JsonMap.requiredString(json, 'alertId'),
      elderId: elderId.isNotEmpty
          ? elderId
          : JsonMap.requiredString(json, 'elderId'),
      alertType: _pickString(
        json,
        ['alert_type', 'alertType', 'source'],
        fallback: 'زر المساعدة في التطبيق',
      ),
      severity: _parseSeverity(_pickString(json, ['severity'], fallback: 'high')),
      timestamp: _pickDate(json, ['timestamp', 'triggered_at']),
      elderName: JsonMap.optionalString(json, 'elder_name') ??
          JsonMap.optionalString(json, 'elderName'),
      address: JsonMap.optionalString(json, 'address'),
      lat: _pickDouble(json, ['lat', 'latitude']),
      lng: _pickDouble(json, ['lng', 'longitude']),
      source: JsonMap.optionalString(json, 'source'),
    );
  }

  @override
  List<Object?> get props => [
    alertId,
    elderId,
    alertType,
    severity,
    timestamp,
    elderName,
    address,
    lat,
    lng,
    source,
  ];
}

class EmergencyAckEvent extends Equatable {
  const EmergencyAckEvent({
    required this.eventId,
    required this.responderName,
    required this.timestamp,
    this.responderLat,
    this.responderLng,
  });

  final String eventId;
  final String responderName;
  final DateTime timestamp;
  final double? responderLat;
  final double? responderLng;

  factory EmergencyAckEvent.fromJson(Map<String, dynamic> json) {
    final eventId = _pickString(json, ['event_id', 'eventId']);
    final responder = _pickString(json, ['responder_name', 'responderName']);
    return EmergencyAckEvent(
      eventId: eventId.isNotEmpty
          ? eventId
          : JsonMap.requiredString(json, 'eventId'),
      responderName: responder.isNotEmpty
          ? responder
          : JsonMap.requiredString(json, 'responderName'),
      timestamp: _pickDate(json, ['acknowledged_at', 'timestamp']),
      responderLat: _pickDouble(json, ['responder_lat', 'responderLat']),
      responderLng: _pickDouble(json, ['responder_lng', 'responderLng']),
    );
  }

  @override
  List<Object?> get props => [
    eventId,
    responderName,
    timestamp,
    responderLat,
    responderLng,
  ];
}

class ConnectionAck extends Equatable {
  const ConnectionAck({required this.connected, required this.elderId});

  final bool connected;
  final String elderId;

  factory ConnectionAck.fromJson(Map<String, dynamic> json) {
    final elderId = _pickString(json, ['elderId', 'user_id', 'elder_id']);
    return ConnectionAck(
      connected: json.containsKey('connected')
          ? JsonMap.requiredBool(json, 'connected')
          : true,
      elderId: elderId.isNotEmpty
          ? elderId
          : JsonMap.requiredString(json, 'elderId'),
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

class ReminderRemovedEvent extends Equatable {
  const ReminderRemovedEvent({required this.reminderId, required this.elderId});

  final String reminderId;
  final String elderId;

  factory ReminderRemovedEvent.fromJson(Map<String, dynamic> json) {
    return ReminderRemovedEvent(
      reminderId: _pickString(json, ['reminder_id', 'reminderId']),
      elderId: _pickString(json, ['elder_id', 'elderId']),
    );
  }

  @override
  List<Object?> get props => [reminderId, elderId];
}

class LowStockAlertEvent extends Equatable {
  const LowStockAlertEvent({
    required this.reminderId,
    required this.elderId,
    required this.title,
    required this.remainingPills,
  });

  final String reminderId;
  final String elderId;
  final String title;
  final int remainingPills;

  factory LowStockAlertEvent.fromJson(Map<String, dynamic> json) {
    final rawPills = json['remaining_pills'] ?? json['remainingPills'];
    return LowStockAlertEvent(
      reminderId: _pickString(json, ['reminder_id', 'reminderId']),
      elderId: _pickString(json, ['elder_id', 'elderId']),
      title: _pickString(json, ['title']),
      remainingPills: rawPills is int
          ? rawPills
          : int.tryParse(rawPills?.toString() ?? '') ?? 0,
    );
  }

  @override
  List<Object?> get props => [reminderId, elderId, title, remainingPills];
}

class SavedHospitalsSyncedEvent extends Equatable {
  const SavedHospitalsSyncedEvent({
    required this.elderId,
    this.action = '',
    this.payload = const {},
  });

  final String elderId;
  final String action;
  final Map<String, dynamic> payload;

  factory SavedHospitalsSyncedEvent.fromJson(Map<String, dynamic> json) {
    final nested = json['hospital'];
    final map = nested is Map
        ? Map<String, dynamic>.from(nested)
        : Map<String, dynamic>.from(json);
    return SavedHospitalsSyncedEvent(
      elderId: _pickString(json, ['elder_id', 'elderId', 'user_id']),
      action: _pickString(json, ['action', 'event_action']).toLowerCase(),
      payload: map,
    );
  }

  @override
  List<Object?> get props => [elderId, action, payload];
}

class EmergencyLifecycleEvent extends Equatable {
  const EmergencyLifecycleEvent({
    required this.kind,
    required this.eventId,
    this.toPriority,
    this.contactId,
  });

  final EmergencyLifecycleKind kind;
  final String eventId;
  final int? toPriority;
  final String? contactId;

  factory EmergencyLifecycleEvent.fromJson(
    EmergencyLifecycleKind kind,
    Map<String, dynamic> json,
  ) {
    final rawPriority = json['to_priority'] ?? json['toPriority'];
    return EmergencyLifecycleEvent(
      kind: kind,
      eventId: _pickString(json, ['event_id', 'eventId']),
      toPriority: rawPriority is int
          ? rawPriority
          : int.tryParse(rawPriority?.toString() ?? ''),
      contactId: JsonMap.optionalString(json, 'contact_id') ??
          JsonMap.optionalString(json, 'contactId'),
    );
  }

  @override
  List<Object?> get props => [kind, eventId, toPriority, contactId];
}

class LinkRequestSocketEvent extends Equatable {
  const LinkRequestSocketEvent({
    required this.requestId,
    required this.status,
    this.elderId,
    this.caregiverName,
    this.role,
    this.phone,
  });

  final String requestId;
  final String status;
  final String? elderId;
  final String? caregiverName;
  final String? role;
  final String? phone;

  factory LinkRequestSocketEvent.fromJson(Map<String, dynamic> json) {
    return LinkRequestSocketEvent(
      requestId: _pickString(json, ['request_id', 'requestId', 'id']),
      status: _pickString(json, ['status'], fallback: 'pending'),
      elderId: JsonMap.optionalString(json, 'elder_id') ??
          JsonMap.optionalString(json, 'elderId'),
      caregiverName: JsonMap.optionalString(json, 'caregiver_name') ??
          JsonMap.optionalString(json, 'caregiverName'),
      role: JsonMap.optionalString(json, 'relation') ??
          JsonMap.optionalString(json, 'role'),
      phone: JsonMap.optionalString(json, 'phone'),
    );
  }

  @override
  List<Object?> get props => [
    requestId,
    status,
    elderId,
    caregiverName,
    role,
    phone,
  ];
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
    'high' || 'critical' => AlertSeverity.high,
    _ => AlertSeverity.low,
  };
}
