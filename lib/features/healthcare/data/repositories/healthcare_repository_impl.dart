import 'dart:async';

import '../../../../core/error/app_failure.dart';
import '../../../../core/network/rafiq_api_client.dart';
import '../../../../core/realtime/socket_event_models.dart';
import '../../../../core/realtime/socket_service.dart';
import '../../../../core/utils/arabic_digits.dart';
import '../../domain/entities/hospital_entity.dart';
import '../../domain/entities/visit_plan_entity.dart';
import '../../domain/repositories/healthcare_repository.dart';

class HealthcareRepositoryImpl implements HealthcareRepository {
  HealthcareRepositoryImpl({
    RafiqApiClient? apiClient,
    SocketService? socketService,
  }) : _apiClient = apiClient ?? RafiqApiClient(),
       _visits = List<VisitPlanEntity>.from(initialVisits) {
    if (socketService != null) {
      _socketSub = socketService.visitPlanSyncedStream.listen((evt) {
        final incoming = VisitPlanEntity.fromJson(evt.payload);
        if (incoming.appointmentId.isEmpty) return;
        final exists = _visits.any(
          (v) => v.appointmentId == incoming.appointmentId,
        );
        if (exists) {
          _publishVisits([
            for (final v in _visits)
              if (v.appointmentId == incoming.appointmentId) incoming else v,
          ]);
        } else {
          _publishVisits([incoming, ..._visits]);
        }
      });
    }
  }

  final RafiqApiClient _apiClient;
  List<VisitPlanEntity> _visits;
  StreamSubscription<VisitPlanSyncedEvent>? _socketSub;
  final StreamController<List<VisitPlanEntity>> _visitsController =
      StreamController<List<VisitPlanEntity>>.broadcast(sync: true);
  final StreamController<String> _syncErrorController =
      StreamController<String>.broadcast(sync: true);

  static const List<HospitalEntity> initialHospitals = [
    HospitalEntity(
      providerId: 'hosp_amal',
      name: 'مستشفى الأمل',
      type: 'العيادات الخارجية • عام والقلب',
      address: '14 شارع الجلاء، مصر الجديدة، القاهرة',
      distanceKm: 1.2,
      estimatedMinutes: 5,
      latitude: 30.0912,
      longitude: 31.3245,
      distanceLabelAr: '1.2 كم · 5 دقائق بالسيارة',
      distanceLabelEn: '1.2 km · 5 min drive',
      specialties: ['عيادة العيون', 'عيادة القلب', 'عيادة العظام', 'عام'],
      phone: '+20 2 2415 1001',
    ),
    HospitalEntity(
      providerId: 'hosp_reaya',
      name: 'مستشفى الرعاية',
      type: 'مركز متخصص • القلب والعظام',
      address: '28 شارع الثورة، مصر الجديدة، القاهرة',
      distanceKm: 2.4,
      estimatedMinutes: 8,
      latitude: 30.0825,
      longitude: 31.3310,
      distanceLabelAr: '2.4 كم · 8 دقائق بالسيارة',
      distanceLabelEn: '2.4 km · 8 min drive',
      specialties: ['عيادة القلب', 'عيادة العظام', 'عيادة الأسنان', 'عام'],
      phone: '+20 2 2415 2002',
    ),
    HospitalEntity(
      providerId: 'hosp_nour',
      name: 'مستشفى النور',
      type: 'مستشفى تخصصي • العظام والجلدية',
      address: '5 ميدان الحجاز، مصر الجديدة، القاهرة',
      distanceKm: 3.1,
      estimatedMinutes: 12,
      latitude: 30.0968,
      longitude: 31.3150,
      distanceLabelAr: '3.1 كم · 12 دقيقة بالسيارة',
      distanceLabelEn: '3.1 km · 12 min drive',
      specialties: ['عيادة العظام', 'عيادة الأسنان', 'عيادة الجلدية'],
      phone: '+20 2 2415 3003',
    ),
  ];

  static final List<VisitPlanEntity> initialVisits = [
    VisitPlanEntity(
      appointmentId: 'visit_amal_hassan',
      elderId: 'elder_hassan',
      elderName: 'حسن إبراهيم',
      doctorId: 'hosp_amal',
      doctorName: 'د. كريم نبيل',
      doctorType: 'استشاري أمراض القلب',
      hospitalName: 'مستشفى الأمل',
      department: 'العيادات الخارجية',
      specialty: 'القلب',
      dateTime: DateTime(2026, 10, 29, 10, 0),
      dateLabelAr: '29 أكتوبر 2026',
      dateLabelEn: 'Oct 29, 2026',
      timeLabelAr: '10:00 ص',
      timeLabelEn: '10:00 AM',
      address: '14 شارع الجلاء، مصر الجديدة، القاهرة',
      companionName: 'فاطمة أحمد',
      companionRelation: 'الابنة · المرافق المحدد',
      companionPhone: '+20 10 1234 5678',
      familyNote:
          'أضافت العائلة زيارة حسن إبراهيم وحدّدت المرافق. إحضار نتائج تحليل السكر التراكمي.',
      status: VisitStatus.upcoming,
    ),
    VisitPlanEntity(
      appointmentId: 'visit_reaya_kamal',
      elderId: 'elder_kamal',
      elderName: 'كمال فاروق',
      doctorId: 'hosp_reaya',
      doctorName: 'د. سلمى عبد العزيز',
      doctorType: 'باطنة ومتابعة دورية',
      hospitalName: 'مستشفى الرعاية',
      department: 'العيادات التخصصية',
      specialty: 'عام',
      dateTime: DateTime(2026, 11, 2, 11, 30),
      dateLabelAr: '2 نوفمبر 2026',
      dateLabelEn: 'Nov 2, 2026',
      timeLabelAr: '11:30 ص',
      timeLabelEn: '11:30 AM',
      address: '28 شارع الثورة، مصر الجديدة، القاهرة',
      companionName: 'طارق حسن',
      companionRelation: 'الابن · المرافق المحدد',
      companionPhone: '+20 11 9876 5432',
      familyNote: 'زيارة متابعة دورية سُجّلت في بوابة العائلة.',
      status: VisitStatus.upcoming,
    ),
    VisitPlanEntity(
      appointmentId: 'visit_reaya_past',
      elderId: 'elder_hassan',
      elderName: 'حسن إبراهيم',
      doctorId: 'hosp_reaya',
      doctorName: 'د. سلمى عبد العزيز',
      doctorType: 'باطنة ومتابعة دورية',
      hospitalName: 'مستشفى الرعاية',
      department: 'العيادات التخصصية',
      specialty: 'عام',
      dateTime: DateTime(2026, 9, 18, 11, 30),
      dateLabelAr: '18 سبتمبر 2026',
      dateLabelEn: 'Sep 18, 2026',
      timeLabelAr: '11:30 ص',
      timeLabelEn: '11:30 AM',
      address: '28 شارع الثورة، مصر الجديدة، القاهرة',
      companionName: 'فاطمة أحمد',
      companionRelation: 'الابنة · المرافق المحدد',
      companionPhone: '+20 10 1234 5678',
      familyNote:
          'تمت الزيارة بنجاح · ضغط الدم منتظم 128/80 وتثبيت جرعة أملوديبين.',
      status: VisitStatus.past,
    ),
  ];

  @override
  List<HospitalEntity> get allHospitals => initialHospitals;

  @override
  List<HospitalEntity> filterHospitals({
    String specialty = 'الكل',
    String query = '',
  }) {
    final normSpec = ArabicDigits.normalizeArabicSearch(specialty);
    final normQuery = ArabicDigits.normalizeArabicSearch(query);
    final isAll = normSpec.isEmpty || normSpec == 'الكل' || normSpec == 'all';

    return initialHospitals
        .where((hosp) {
          final matchesSpecialty =
              isAll ||
              ArabicDigits.normalizeArabicSearch(
                hosp.type,
              ).contains(normSpec) ||
              hosp.specialties.any(
                (s) => ArabicDigits.normalizeArabicSearch(s).contains(normSpec),
              );
          final matchesQuery =
              normQuery.isEmpty ||
              ArabicDigits.normalizeArabicSearch(
                hosp.name,
              ).contains(normQuery) ||
              ArabicDigits.normalizeArabicSearch(
                hosp.type,
              ).contains(normQuery) ||
              ArabicDigits.normalizeArabicSearch(
                hosp.address,
              ).contains(normQuery) ||
              hosp.specialties.any(
                (s) =>
                    ArabicDigits.normalizeArabicSearch(s).contains(normQuery),
              );
          return matchesSpecialty && matchesQuery;
        })
        .toList(growable: false);
  }

  @override
  List<VisitPlanEntity> get currentVisits => List.unmodifiable(_visits);

  @override
  Stream<List<VisitPlanEntity>> watchVisits() => _visitsController.stream;

  @override
  Stream<String> watchSyncErrors() => _syncErrorController.stream;

  void _publishVisits(List<VisitPlanEntity> next) {
    _visits = List<VisitPlanEntity>.unmodifiable(next);
    if (!_visitsController.isClosed) {
      _visitsController.add(_visits);
    }
  }

  void _reportRemoteResult(Result<bool> result) {
    result.fold(
      onSuccess: (_) {},
      onFailure: (failure) {
        if (!_syncErrorController.isClosed) {
          _syncErrorController.add(failure.message);
        }
      },
    );
  }

  @override
  void addVisit(VisitPlanEntity visit) {
    _publishVisits([visit, ..._visits]);
    unawaited(
      _apiClient
          .createVisitPlanRemote(visit.toJson())
          .then(_reportRemoteResult),
    );
  }

  @override
  void updateVisit(VisitPlanEntity updated) {
    _publishVisits([
      for (final v in _visits)
        if (v.appointmentId == updated.appointmentId) updated else v,
    ]);
    unawaited(
      _apiClient
          .updateVisitPlanRemote(updated.appointmentId, updated.toJson())
          .then(_reportRemoteResult),
    );
  }

  @override
  void cancelVisit(String appointmentId) {
    _publishVisits([
      for (final v in _visits)
        if (v.appointmentId == appointmentId)
          v.copyWith(status: VisitStatus.cancelled)
        else
          v,
    ]);
    unawaited(
      _apiClient.cancelVisitPlanRemote(appointmentId).then(_reportRemoteResult),
    );
  }

  @override
  void deleteVisit(String appointmentId) {
    _publishVisits(
      _visits.where((v) => v.appointmentId != appointmentId).toList(),
    );
  }

  @override
  void dispose() {
    _socketSub?.cancel();
    _visitsController.close();
    _syncErrorController.close();
  }
}
