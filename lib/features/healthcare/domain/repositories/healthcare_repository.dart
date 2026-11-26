import '../entities/hospital_entity.dart';
import '../entities/visit_plan_entity.dart';

abstract interface class HealthcareRepository {
  List<HospitalEntity> get allHospitals;
  List<HospitalEntity> filterHospitals({
    String specialty = 'الكل',
    String query = '',
  });

  List<VisitPlanEntity> get currentVisits;
  Stream<List<VisitPlanEntity>> watchVisits();
  Stream<String> watchSyncErrors();

  void addVisit(VisitPlanEntity visit);
  void updateVisit(VisitPlanEntity updated);
  void cancelVisit(String appointmentId);
  void deleteVisit(String appointmentId);
  void dispose();
}
