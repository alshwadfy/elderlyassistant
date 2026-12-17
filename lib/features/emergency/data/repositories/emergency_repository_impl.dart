import 'dart:async';

import '../../../../core/config/app_config.dart';
import '../../../../core/error/app_failure.dart';
import '../../../../core/network/rafiq_api_client.dart';
import '../../../../core/realtime/socket_event_models.dart';
import '../../../../core/realtime/socket_service.dart';
import '../../domain/entities/emergency_alert_record.dart';
import '../../domain/repositories/emergency_repository.dart';

class EmergencyRepositoryImpl implements EmergencyRepository {
  EmergencyRepositoryImpl({
    RafiqApiClient? apiClient,
    SocketService? socketService,
    List<EmergencyAlertRecord>? initialSeed,
    bool? useDemoSeed,
  }) : _apiClient = apiClient ?? RafiqApiClient(),
       _useDemoSeed = useDemoSeed ?? !AppConfig.isLiveBackendConfigured,
       _alerts = List<EmergencyAlertRecord>.from(
         initialSeed ??
             ((useDemoSeed ?? !AppConfig.isLiveBackendConfigured)
                 ? defaultInitialAlerts
                 : const <EmergencyAlertRecord>[]),
       ) {
    if (socketService != null) {
      _socketAckSub = socketService.emergencyAckStream.listen((ack) {
        _applyRemoteAcknowledge(
          alertId: ack.eventId,
          caregiverName: ack.responderName,
        );
      });
      _socketAlertSub = socketService.alertTriggeredStream.listen((incoming) {
        final exists = _alerts.any((a) => a.alertId == incoming.alertId);
        if (!exists) {
          final record = EmergencyAlertRecord(
            alertId: incoming.alertId,
            elderId: incoming.elderId,
            elderName:
                incoming.elderName ??
                (incoming.elderId == 'elder_kamal'
                    ? 'كمال فاروق'
                    : (incoming.elderId == 'elder_soad'
                          ? 'سعاد محمود'
                          : 'الحجة نادية سعيد')),
            sourceLabelAr: incoming.alertType,
            sourceLabelEn: incoming.alertType,
            address: incoming.address ?? 'العجمي (البيطاش)، الإسكندرية',
            triggeredAt: incoming.timestamp,
            lat: incoming.lat,
            lng: incoming.lng,
          );
          _publish([record, ..._alerts]);
          if (!_incomingAlertController.isClosed) {
            _incomingAlertController.add(record);
          }
        }
      });
      _socketLifecycleSub = socketService.emergencyLifecycleStream.listen((
        evt,
      ) {
        if (!_lifecycleController.isClosed) {
          _lifecycleController.add(evt);
        }
        if (evt.kind == EmergencyLifecycleKind.cancelled) {
          _applyRemoteCancel(evt.eventId);
        } else if (evt.kind == EmergencyLifecycleKind.resolved) {
          _applyRemoteResolve(evt.eventId);
        }
      });
    }
  }

  final RafiqApiClient _apiClient;
  final bool _useDemoSeed;
  List<EmergencyAlertRecord> _alerts;
  StreamSubscription<EmergencyAckEvent>? _socketAckSub;
  StreamSubscription<AlertTriggered>? _socketAlertSub;
  StreamSubscription<EmergencyLifecycleEvent>? _socketLifecycleSub;

  final StreamController<List<EmergencyAlertRecord>> _controller =
      StreamController<List<EmergencyAlertRecord>>.broadcast(sync: true);
  final StreamController<EmergencyAlertRecord> _incomingAlertController =
      StreamController<EmergencyAlertRecord>.broadcast(sync: true);
  final StreamController<EmergencyLifecycleEvent> _lifecycleController =
      StreamController<EmergencyLifecycleEvent>.broadcast(sync: true);

  /// Stream of newly triggered live SOS alerts (used by `FamilyShellScreen` to
  /// auto-push `FamilyIncomingSosScreen`).
  Stream<EmergencyAlertRecord> watchIncomingLiveAlerts() =>
      _incomingAlertController.stream;

  /// Stream of `emergency_escalated` / `all_contacts_exhausted` / `cancelled` /
  /// `resolved` Socket.io lifecycle events.
  Stream<EmergencyLifecycleEvent> watchLifecycleEvents() =>
      _lifecycleController.stream;

  /// Initial open Family Portal alert for Nadia Saeed (`badge: 1`, offline demo only).
  static final List<EmergencyAlertRecord> defaultInitialAlerts = [
    EmergencyAlertRecord(
      alertId: 'alert_nadia_0945',
      elderId: 'elder_nadia',
      elderName: 'الحجة نادية سعيد',
      sourceLabelAr: '09:45 ص · زر المساعدة في التطبيق',
      sourceLabelEn: '09:45 AM · In-app help button',
      address: 'العجمي (البيطاش)، الإسكندرية',
      triggeredAt: DateTime(2026, 10, 23, 9, 45),
      status: AlertEscalationStatus.active,
      lat: 31.0950,
      lng: 29.7610,
    ),
  ];

  @override
  List<EmergencyAlertRecord> get currentAlerts => List.unmodifiable(_alerts);

  @override
  Stream<List<EmergencyAlertRecord>> watchAlerts() => _controller.stream;

  void _publish(List<EmergencyAlertRecord> next) {
    _alerts = List<EmergencyAlertRecord>.unmodifiable(next);
    if (!_controller.isClosed) {
      _controller.add(_alerts);
    }
  }

  void _applyRemoteAcknowledge({
    required String alertId,
    required String caregiverName,
  }) {
    _publish([
      for (final alert in _alerts)
        if (alert.alertId == alertId)
          alert.copyWith(
            status: AlertEscalationStatus.acknowledged,
            respondedBy: caregiverName,
            respondedAt: DateTime.now(),
          )
        else
          alert,
    ]);
  }

  void _applyRemoteCancel(String eventId) {
    _publish([
      for (final alert in _alerts)
        if (alert.alertId == eventId)
          alert.copyWith(status: AlertEscalationStatus.cancelled)
        else
          alert,
    ]);
  }

  void _applyRemoteResolve(String eventId) {
    _publish([
      for (final alert in _alerts)
        if (alert.alertId == eventId)
          alert.copyWith(status: AlertEscalationStatus.resolved)
        else
          alert,
    ]);
  }

  /// Recovers currently active or acknowledged SOS via `GET /api/emergency/active`.
  Future<void> hydrateActiveEmergency({String? elderId}) async {
    if (!_apiClient.isLiveConfigured) return;
    final res = await _apiClient.fetchActiveEmergency(elderId: elderId);
    res.fold(
      onSuccess: (json) {
        final rawList = json['events'] ?? json['items'];
        if (rawList is List) {
          final parsed = rawList
              .whereType<Map>()
              .map(
                (m) => EmergencyAlertRecord.fromJson(
                  m.map((k, v) => MapEntry(k.toString(), v)),
                ),
              )
              .where((a) => a.alertId.isNotEmpty)
              .toList(growable: false);
          if (parsed.isNotEmpty) {
            _publish(parsed);
          }
          return;
        }
        final eventObj = json['event'] is Map
            ? (json['event'] as Map).map((k, v) => MapEntry(k.toString(), v))
            : json;
        final id =
            (eventObj['event_id'] ?? eventObj['alert_id'] ?? eventObj['id'])
                ?.toString();
        if (id != null && id.isNotEmpty) {
          final parsed = EmergencyAlertRecord.fromJson(eventObj);
          _publish([parsed, ..._alerts.where((a) => a.alertId != parsed.alertId)]);
        }
      },
      onFailure: (_) {},
    );
  }

  void resetForLogout() {
    _publish(
      _useDemoSeed
          ? List<EmergencyAlertRecord>.from(defaultInitialAlerts)
          : const [],
    );
  }

  @override
  Future<Result<String>> triggerEmergency({
    required String elderId,
    required String elderName,
    required double lat,
    required double lng,
    required String address,
  }) {
    return triggerEmergencyWithSource(
      elderId: elderId,
      elderName: elderName,
      lat: lat,
      lng: lng,
      address: address,
      source: 'button',
    );
  }

  Future<Result<String>> triggerEmergencyWithSource({
    required String elderId,
    required String elderName,
    required double lat,
    required double lng,
    required String address,
    String source = 'button',
    Map<String, dynamic>? aiEvent,
  }) async {
    final result = await _apiClient.triggerEmergency(
      userId: elderId,
      lat: lat,
      lng: lng,
      address: address,
      source: source,
      aiEvent: aiEvent,
    );

    return result.fold(
      onSuccess: (eventId) {
        final newRecord = EmergencyAlertRecord(
          alertId: eventId,
          elderId: elderId,
          elderName: elderName,
          sourceLabelAr: source == 'voice'
              ? 'الآن · تنبيه عبر المساعد الصوتي'
              : 'الآن · زر المساعدة في التطبيق',
          sourceLabelEn: source == 'voice'
              ? 'Just now · Voice SOS trigger'
              : 'Just now · In-app SOS button',
          address: address,
          triggeredAt: DateTime.now(),
          status: AlertEscalationStatus.active,
          lat: lat,
          lng: lng,
        );
        _publish([newRecord, ..._alerts.where((a) => a.alertId != eventId)]);
        return Success(eventId);
      },
      onFailure: (failure) => Failure(failure),
    );
  }

  @override
  Future<Result<bool>> cancelEmergency({required String eventId}) async {
    _applyRemoteCancel(eventId);
    return _apiClient.updateEmergencyStatus(
      eventId: eventId,
      status: 'cancelled_by_elder',
    );
  }

  @override
  void acknowledgeAlert({
    required String alertId,
    required String caregiverName,
  }) {
    acknowledgeAlertWithLocation(
      alertId: alertId,
      caregiverName: caregiverName,
    );
  }

  void acknowledgeAlertWithLocation({
    required String alertId,
    required String caregiverName,
    double? responderLat,
    double? responderLng,
  }) {
    _applyRemoteAcknowledge(alertId: alertId, caregiverName: caregiverName);
    unawaited(
      _apiClient.updateEmergencyStatus(
        eventId: alertId,
        status: 'acknowledged',
        responderName: caregiverName,
        responderLat: responderLat,
        responderLng: responderLng,
      ),
    );
  }

  @override
  void resolveAlert({required String alertId}) {
    _applyRemoteResolve(alertId);
    unawaited(
      _apiClient.updateEmergencyStatus(eventId: alertId, status: 'resolved'),
    );
  }

  @override
  void dispose() {
    _socketAckSub?.cancel();
    _socketAlertSub?.cancel();
    _socketLifecycleSub?.cancel();
    _controller.close();
    _incomingAlertController.close();
    _lifecycleController.close();
  }
}
