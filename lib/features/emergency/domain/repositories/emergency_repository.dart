import '../../../../core/error/app_failure.dart';
import '../entities/emergency_alert_record.dart';

abstract interface class EmergencyRepository {
  List<EmergencyAlertRecord> get currentAlerts;
  Stream<List<EmergencyAlertRecord>> watchAlerts();

  Future<Result<String>> triggerEmergency({
    required String elderId,
    required String elderName,
    required double lat,
    required double lng,
    required String address,
  });

  Future<Result<bool>> cancelEmergency({required String eventId});

  void acknowledgeAlert({
    required String alertId,
    required String caregiverName,
  });

  void resolveAlert({required String alertId});

  void dispose();
}
