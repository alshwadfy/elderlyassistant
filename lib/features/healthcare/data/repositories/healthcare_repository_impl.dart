import 'dart:async';

import '../../../../core/config/app_config.dart';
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
    bool? useDemoSeed,
  }) : _apiClient = apiClient ?? RafiqApiClient(),
       _useDemoSeed = useDemoSeed ?? !AppConfig.isLiveBackendConfigured,
       _hospitals = (useDemoSeed ?? !AppConfig.isLiveBackendConfigured)
           ? List<HospitalEntity>.from(initialHospitals)
           : <HospitalEntity>[],
       _visits = (useDemoSeed ?? !AppConfig.isLiveBackendConfigured)
           ? List<VisitPlanEntity>.from(initialVisits)
           : <VisitPlanEntity>[] {
    if (socketService != null) {
      _socketSub = socketService.visitPlanSyncedStream.listen((evt) {
        final incoming = VisitPlanEntity.fromJson(evt.payload);
        if (incoming.appointmentId.isEmpty) return;
        _applyRemoteVisitUpsert(incoming);
      });
      _hospitalsSocketSub = socketService.savedHospitalsSyncedStream.listen((
        evt,
      ) {
        final deletedId =
            (evt.payload['provider_id'] ??
                    evt.payload['hospital_id'] ??
                    evt.payload['id'] ??
                    '')
                .toString();
        if (evt.action == 'deleted' && deletedId.isNotEmpty) {
          _publishHospitals(
            _hospitals.where((h) => h.providerId != deletedId).toList(),
          );
          return;
        }
        final incoming = HospitalEntity.fromJson(evt.payload);
        // In live mode, `saved_hospitals_synced` may carry only `{elder_id}`
        // signaling the mobile app to refetch `GET /api/hospitals/saved`.
        if (_apiClient.isLiveConfigured &&
            (incoming.providerId.isEmpty || incoming.name.isEmpty) &&
            evt.elderId.isNotEmpty) {
          unawaited(hydrateHospitals(elderId: evt.elderId));
          return;
        }
        if (incoming.providerId.isEmpty) return;
        _applyRemoteHospitalUpsert(incoming);
      });
    }
  }

  final RafiqApiClient _apiClient;
  final bool _useDemoSeed;
  List<HospitalEntity> _hospitals;
  List<VisitPlanEntity> _visits;
  StreamSubscription<VisitPlanSyncedEvent>? _socketSub;
  StreamSubscription<SavedHospitalsSyncedEvent>? _hospitalsSocketSub;
  final StreamController<List<HospitalEntity>> _hospitalsController =
      StreamController<List<HospitalEntity>>.broadcast(sync: true);
  final StreamController<List<VisitPlanEntity>> _visitsController =
      StreamController<List<VisitPlanEntity>>.broadcast(sync: true);
  final StreamController<String> _syncErrorController =
      StreamController<String>.broadcast(sync: true);

  /// Private caregiver-saved hospitals for the linked elder (never public/admin).
  /// Synced with `02_Rafiq_Single_Source_of_Truth.md` §5 (Al-Agami, Alexandria).
  static const List<HospitalEntity> initialHospitals = [
    HospitalEntity(
      providerId: 'hosp_agami',
      elderId: 'elder_nadia',
      addedByCaregiverName: 'فاطمة حسن',
      name: 'مستشفى العجمي النموذجي',
      type: 'الباطنة والسكري · طوارئ 24 ساعة',
      address: 'طريق البيطاش الرئيسي، العجمي، الإسكندرية',
      distanceKm: 1.1,
      estimatedMinutes: 4,
      latitude: 31.0982,
      longitude: 29.7654,
      distanceLabelAr: '1.1 كم · 4 دقائق بالسيارة',
      distanceLabelEn: '1.1 km · 4 min drive',
      specialties: ['الباطنة', 'السكري', 'عام', 'طوارئ 24 ساعة'],
      phone: '+20 3 4370 001',
      is24hEmergency: true,
    ),
    HospitalEntity(
      providerId: 'hosp_amal',
      elderId: 'elder_nadia',
      addedByCaregiverName: 'فاطمة حسن',
      name: 'مستشفى الأمل التخصصي',
      type: 'العيادات الخارجية · القلب والعظام',
      address: 'هانوفيل، العجمي، الإسكندرية',
      distanceKm: 2.3,
      estimatedMinutes: 7,
      latitude: 31.1025,
      longitude: 29.7712,
      distanceLabelAr: '2.3 كم · 7 دقائق بالسيارة',
      distanceLabelEn: '2.3 km · 7 min drive',
      specialties: ['عيادة العيون', 'عيادة القلب', 'عيادة العظام', 'عام'],
      phone: '+20 3 4370 002',
    ),
    HospitalEntity(
      providerId: 'hosp_nour',
      elderId: 'elder_nadia',
      addedByCaregiverName: 'فاطمة حسن',
      name: 'مركز النور الطبي',
      type: 'عيادة العيون · طوارئ 24 ساعة',
      address: 'العجمي، الإسكندرية',
      distanceKm: 3.4,
      estimatedMinutes: 10,
      latitude: 31.0918,
      longitude: 29.7580,
      distanceLabelAr: '3.4 كم · 10 دقائق بالسيارة',
      distanceLabelEn: '3.4 km · 10 min drive',
      specialties: [
        'عيادة العيون',
        'عيادة الأسنان',
        'عيادة الجلدية',
        'طوارئ 24 ساعة',
      ],
      phone: '+20 3 4370 003',
      is24hEmergency: true,
    ),
  ];

  static final List<VisitPlanEntity> initialVisits = [
    VisitPlanEntity(
      appointmentId: 'visit_agami_nadia',
      elderId: 'elder_nadia',
      elderName: 'الحجة نادية سعيد',
      doctorId: 'hosp_agami',
      doctorName: 'د. كريم منصور',
      doctorType: 'استشاري أمراض القلب والباطنة',
      hospitalName: 'مستشفى العجمي النموذجي',
      department: 'عيادة الباطنة والسكري',
      specialty: 'القلب',
      dateTime: DateTime(2026, 10, 29, 10, 0),
      dateLabelAr: 'الخميس 29 أكتوبر 2026',
      dateLabelEn: 'Thu, Oct 29, 2026',
      timeLabelAr: '10:00 ص',
      timeLabelEn: '10:00 AM',
      address: 'طريق البيطاش الرئيسي، العجمي، الإسكندرية',
      companionName: 'فاطمة',
      companionRelation: 'الابنة · المرافق المحدد',
      companionPhone: '+20 10 1234 5678',
      familyNote:
          'أضافت فاطمة زيارة الحجة نادية سعيد وحدّدت المرافق. إحضار نتائج تحليل السكر التراكمي.',
      status: VisitStatus.upcoming,
    ),
    VisitPlanEntity(
      appointmentId: 'visit_reaya_kamal',
      elderId: 'elder_kamal',
      elderName: 'كمال فاروق',
      doctorId: 'hosp_amal',
      doctorName: 'د. سلمى عبد العزيز',
      doctorType: 'باطنة ومتابعة دورية',
      hospitalName: 'مستشفى الأمل التخصصي',
      department: 'العيادات التخصصية',
      specialty: 'عام',
      dateTime: DateTime(2026, 11, 2, 11, 30),
      dateLabelAr: '2 نوفمبر 2026',
      dateLabelEn: 'Nov 2, 2026',
      timeLabelAr: '11:30 ص',
      timeLabelEn: '11:30 AM',
      address: 'هانوفيل، العجمي، الإسكندرية',
      companionName: 'طارق حسن',
      companionRelation: 'الابن · المرافق المحدد',
      companionPhone: '+20 11 9876 5432',
      familyNote: 'زيارة متابعة دورية سُجّلت في تطبيق العائلة.',
      status: VisitStatus.upcoming,
    ),
    VisitPlanEntity(
      appointmentId: 'visit_reaya_past',
      elderId: 'elder_nadia',
      elderName: 'الحجة نادية سعيد',
      doctorId: 'hosp_amal',
      doctorName: 'د. كريم منصور',
      doctorType: 'متابعة الضغط والسكري',
      hospitalName: 'مستشفى الأمل التخصصي',
      department: 'العيادات التخصصية',
      specialty: 'عام',
      dateTime: DateTime(2026, 10, 15, 10, 0),
      dateLabelAr: 'الخميس 15 أكتوبر 2026',
      dateLabelEn: 'Thu, Oct 15, 2026',
      timeLabelAr: '10:00 ص',
      timeLabelEn: '10:00 AM',
      address: 'هانوفيل، العجمي، الإسكندرية',
      companionName: 'فاطمة',
      companionRelation: 'الابنة · المرافق المحدد',
      companionPhone: '+20 10 1234 5678',
      familyNote:
          'تمت الزيارة بنجاح · ضغط الدم منتظم 128/80 وتثبيت جرعة أملوديبين.',
      status: VisitStatus.past,
    ),
  ];

  @override
  List<HospitalEntity> get allHospitals => List.unmodifiable(_hospitals);

  @override
  Stream<List<HospitalEntity>> watchHospitals() => _hospitalsController.stream;

  void _publishHospitals(List<HospitalEntity> next) {
    _hospitals = List<HospitalEntity>.unmodifiable(next);
    if (!_hospitalsController.isClosed) {
      _hospitalsController.add(_hospitals);
    }
  }

  void _applyRemoteHospitalUpsert(HospitalEntity incoming) {
    final exists = _hospitals.any((h) => h.providerId == incoming.providerId);
    if (exists) {
      _publishHospitals([
        for (final h in _hospitals)
          if (h.providerId == incoming.providerId) incoming else h,
      ]);
    } else {
      _publishHospitals([incoming, ..._hospitals]);
    }
  }

  void _applyRemoteVisitUpsert(VisitPlanEntity incoming) {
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
  }

  void _emitSyncError(String message) {
    if (!_syncErrorController.isClosed) {
      _syncErrorController.add(message);
    }
  }

  /// Hydrates private saved hospitals via `GET /api/hospitals/saved`.
  Future<void> hydrateHospitals({
    required String elderId,
    double? lat,
    double? lng,
    String specialty = 'الكل',
    String? query,
  }) async {
    if (!_apiClient.isLiveConfigured || elderId.isEmpty) return;
    final res = await _apiClient.fetchSavedHospitals(
      elderId: elderId,
      lat: lat,
      lng: lng,
      specialty: specialty,
      query: query,
    );
    res.fold(
      onSuccess: (json) {
        final rawList =
            json['saved_hospitals'] ??
            json['hospitals'] ??
            json['items'] ??
            json['data'] ??
            const [];
        if (rawList is List) {
          final fetched = rawList
              .whereType<Map>()
              .map(
                (m) => HospitalEntity.fromJson(
                  m.map((k, v) => MapEntry(k.toString(), v)),
                ),
              )
              .where((h) => h.providerId.isNotEmpty)
              .toList(growable: false);
          final others = _hospitals
              .where((h) => h.elderId != elderId)
              .toList();
          _publishHospitals([...others, ...fetched]);
        }
      },
      onFailure: (failure) => _emitSyncError(failure.message),
    );
  }

  /// Hydrates visits via `GET /api/appointments?elder_id=` (`{upcoming, past}` or flat list).
  Future<void> hydrateVisits({required String elderId}) async {
    if (!_apiClient.isLiveConfigured || elderId.isEmpty) return;
    final res = await _apiClient.fetchAppointments(elderId: elderId);
    res.fold(
      onSuccess: (json) {
        final parsed = <VisitPlanEntity>[];
        void appendList(dynamic raw, {VisitStatus? fallbackStatus}) {
          if (raw is! List) return;
          for (final item in raw.whereType<Map>()) {
            final map = item.map((k, v) => MapEntry(k.toString(), v));
            if (fallbackStatus != null && map['status'] == null) {
              map['status'] = fallbackStatus.name;
            }
            final entity = VisitPlanEntity.fromJson(map);
            if (entity.appointmentId.isNotEmpty) {
              parsed.add(entity);
            }
          }
        }

        if (json.containsKey('upcoming') || json.containsKey('past')) {
          appendList(json['upcoming'], fallbackStatus: VisitStatus.upcoming);
          appendList(json['past'], fallbackStatus: VisitStatus.past);
        } else {
          appendList(json['appointments'] ?? json['items'] ?? json['data']);
        }
        final others = _visits.where((v) => v.elderId != elderId).toList();
        _publishVisits([...others, ...parsed]);
      },
      onFailure: (failure) => _emitSyncError(failure.message),
    );
  }

  void resetForLogout() {
    _publishHospitals(
      _useDemoSeed ? List<HospitalEntity>.from(initialHospitals) : const [],
    );
    _publishVisits(
      _useDemoSeed ? List<VisitPlanEntity>.from(initialVisits) : const [],
    );
  }

  @override
  void addHospital(HospitalEntity hospital) {
    final localId = hospital.providerId;
    _publishHospitals([hospital, ..._hospitals]);
    unawaited(
      _apiClient.saveHospitalWithPayloadRemote(hospital.toJson()).then((res) {
        res.fold(
          onSuccess: (json) {
            final obj = json['hospital'] is Map
                ? (json['hospital'] as Map).map(
                    (k, v) => MapEntry(k.toString(), v),
                  )
                : json;
            final serverId =
                (obj['hospital_id'] ?? obj['provider_id'] ?? obj['id'])
                    ?.toString();
            if (serverId != null &&
                serverId.isNotEmpty &&
                serverId != localId) {
              _publishHospitals([
                for (final h in _hospitals)
                  if (h.providerId == localId)
                    h.copyWith(providerId: serverId)
                  else
                    h,
              ]);
            }
          },
          onFailure: (failure) => _emitSyncError(failure.message),
        );
      }),
    );
  }

  @override
  void updateHospital(HospitalEntity updated) {
    _publishHospitals([
      for (final h in _hospitals)
        if (h.providerId == updated.providerId) updated else h,
    ]);
    unawaited(
      _apiClient
          .updateHospitalRemote(updated.providerId, updated.toJson())
          .then(_reportRemoteResult),
    );
  }

  @override
  void deleteHospital(String providerId) {
    _publishHospitals(
      _hospitals.where((h) => h.providerId != providerId).toList(),
    );
    unawaited(
      _apiClient.deleteHospitalRemote(providerId).then(_reportRemoteResult),
    );
  }

  @override
  List<HospitalEntity> filterHospitals({
    String specialty = 'الكل',
    String query = '',
    String? elderId,
    bool only24hEmergency = false,
  }) {
    final normSpec = ArabicDigits.normalizeArabicSearch(specialty);
    final normQuery = ArabicDigits.normalizeArabicSearch(query);
    final isAll = normSpec.isEmpty || normSpec == 'الكل' || normSpec == 'all';

    return _hospitals
        .where((hosp) {
          if (elderId != null && elderId.isNotEmpty && hosp.elderId != elderId) {
            return false;
          }
          if (only24hEmergency && !hosp.is24hEmergency) {
            return false;
          }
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
      onFailure: (failure) => _emitSyncError(failure.message),
    );
  }

  @override
  void addVisit(VisitPlanEntity visit) {
    final localId = visit.appointmentId;
    _publishVisits([visit, ..._visits]);
    unawaited(
      _apiClient.createVisitPlanWithPayloadRemote(visit.toJson()).then((res) {
        res.fold(
          onSuccess: (json) {
            final obj = json['appointment'] is Map
                ? (json['appointment'] as Map).map(
                    (k, v) => MapEntry(k.toString(), v),
                  )
                : (json['visit'] is Map
                      ? (json['visit'] as Map).map(
                          (k, v) => MapEntry(k.toString(), v),
                        )
                      : json);
            final serverId =
                (obj['appointment_id'] ?? obj['visit_id'] ?? obj['id'])
                    ?.toString();
            if (serverId != null &&
                serverId.isNotEmpty &&
                serverId != localId) {
              _publishVisits([
                for (final v in _visits)
                  if (v.appointmentId == localId)
                    v.copyWith(appointmentId: serverId)
                  else
                    v,
              ]);
            }
          },
          onFailure: (failure) => _emitSyncError(failure.message),
        );
      }),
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
    unawaited(
      _apiClient.cancelVisitPlanRemote(appointmentId).then(_reportRemoteResult),
    );
  }

  @override
  void dispose() {
    _socketSub?.cancel();
    _hospitalsSocketSub?.cancel();
    _hospitalsController.close();
    _visitsController.close();
    _syncErrorController.close();
  }
}
