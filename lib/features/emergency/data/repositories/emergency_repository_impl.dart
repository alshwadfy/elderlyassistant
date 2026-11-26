import 'dart:async';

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
  }) : _apiClient = apiClient ?? RafiqApiClient(),
       _alerts = List<EmergencyAlertRecord>.from(
         initialSeed ?? defaultInitialAlerts,
       ) {
    if (socketService != null) {
      _socketAckSub = socketService.emergencyAckStream.listen((ack) {
        acknowledgeAlert(
          alertId: ack.eventId,
          caregiverName: ack.responderName,
        );
      });
      _socketAlertSub = socketService.alertTriggeredStream.listen((incoming) {
        final exists = _alerts.any((a) => a.alertId == incoming.alertId);
        if (!exists) {
          _publish([
            EmergencyAlertRecord(
              alertId: incoming.alertId,
              elderId: incoming.elderId,
              elderName: incoming.elderId == 'elder_kamal'
                  ? 'كمال فاروق'
                  : 'حسن إبراهيم',
              sourceLabelAr: incoming.alertType,
              sourceLabelEn: incoming.alertType,
              address: '14 شارع الجلاء، مصر الجديدة، القاهرة',
              triggeredAt: incoming.timestamp,
            ),
            ..._alerts,
          ]);
        }
      });
    }
  }

  final RafiqApiClient _apiClient;
  List<EmergencyAlertRecord> _alerts;
  StreamSubscription<EmergencyAckEvent>? _socketAckSub;
  StreamSubscription<AlertTriggered>? _socketAlertSub;

  final StreamController<List<EmergencyAlertRecord>> _controller =
      StreamController<List<EmergencyAlertRecord>>.broadcast(sync: true);

  /// Initial open Family Portal alert matching Figma `05_fam_overview.png` (`badge: 1`).
  static final List<EmergencyAlertRecord> defaultInitialAlerts = [
    EmergencyAlertRecord(
      alertId: 'alert_hassan_0945',
      elderId: 'elder_hassan',
      elderName: 'حسن إبراهيم',
      sourceLabelAr: '09:45 ص · زر المساعدة في التطبيق',
      sourceLabelEn: '09:45 AM · In-app help button',
      address: '14 شارع الجلاء، مصر الجديدة، القاهرة',
      triggeredAt: DateTime(2026, 10, 23, 9, 45),
      status: AlertEscalationStatus.active,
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

  @override
  Future<Result<String>> triggerEmergency({
    required String elderId,
    required String elderName,
    required double lat,
    required double lng,
    required String address,
  }) async {
    final result = await _apiClient.triggerEmergency(
      userId: elderId,
      lat: lat,
      lng: lng,
      address: address,
    );

    return result.fold(
      onSuccess: (eventId) {
        final newRecord = EmergencyAlertRecord(
          alertId: eventId,
          elderId: elderId,
          elderName: elderName,
          sourceLabelAr: 'الآن · زر المساعدة في التطبيق',
          sourceLabelEn: 'Just now · In-app SOS button',
          address: address,
          triggeredAt: DateTime.now(),
          status: AlertEscalationStatus.active,
        );
        _publish([newRecord, ..._alerts.where((a) => a.alertId != eventId)]);
        return Success(eventId);
      },
      onFailure: (failure) => Failure(failure),
    );
  }

  @override
  Future<Result<bool>> cancelEmergency({required String eventId}) async {
    _publish([
      for (final alert in _alerts)
        if (alert.alertId == eventId)
          alert.copyWith(status: AlertEscalationStatus.cancelled)
        else
          alert,
    ]);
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

  @override
  void resolveAlert({required String alertId}) {
    _publish([
      for (final alert in _alerts)
        if (alert.alertId == alertId)
          alert.copyWith(status: AlertEscalationStatus.resolved)
        else
          alert,
    ]);
  }

  @override
  void dispose() {
    _socketAckSub?.cancel();
    _socketAlertSub?.cancel();
    _controller.close();
  }
}
