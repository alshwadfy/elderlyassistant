import '../entities/hospital_entity.dart';
import '../entities/visit_plan_entity.dart';

abstract interface class HealthcareRepository {
  List<HospitalEntity> get allHospitals;
  Stream<List<HospitalEntity>> watchHospitals();
  List<HospitalEntity> filterHospitals({
    String specialty = 'الكل',
    String query = '',
    String? elderId,
    bool only24hEmergency = false,
  });

  /// Private Caregiver-only CRUD for the linked elder's saved hospitals.
  void addHospital(HospitalEntity hospital);
  void updateHospital(HospitalEntity updated);
  void deleteHospital(String providerId);

  List<VisitPlanEntity> get currentVisits;
  Stream<List<VisitPlanEntity>> watchVisits();
  Stream<String> watchSyncErrors();

  void addVisit(VisitPlanEntity visit);
  void updateVisit(VisitPlanEntity updated);
  void cancelVisit(String appointmentId);
  void deleteVisit(String appointmentId);
  void dispose();
}
