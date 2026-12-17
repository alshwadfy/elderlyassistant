import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/repositories/healthcare_repository_impl.dart';
import '../../domain/entities/hospital_entity.dart';
import '../../domain/entities/visit_plan_entity.dart';
import '../../domain/repositories/healthcare_repository.dart';

class HospitalsCubit extends Cubit<List<HospitalEntity>> {
  HospitalsCubit({HealthcareRepository? repository})
    : this._(
        repository ?? HealthcareRepositoryImpl(),
        ownsRepository: repository == null,
      );

  HospitalsCubit._(this._repository, {required bool ownsRepository})
    : _ownsRepository = ownsRepository,
      super(_repository.allHospitals) {
    _sub = _repository.watchHospitals().listen((_) {
      if (!isClosed) {
        emit(
          _repository.filterHospitals(
            specialty: _activeSpecialty,
            query: _activeQuery,
            elderId: _activeElderId,
            only24hEmergency: _only24hEmergency,
          ),
        );
      }
    });
  }

  final HealthcareRepository _repository;
  final bool _ownsRepository;
  StreamSubscription<List<HospitalEntity>>? _sub;
  String _activeSpecialty = 'الكل';
  String _activeQuery = '';
  String? _activeElderId;
  bool _only24hEmergency = false;

  List<HospitalEntity> get allSavedHospitals => _repository.allHospitals;

  void filter({
    String specialty = 'الكل',
    String query = '',
    String? elderId,
    bool only24hEmergency = false,
  }) {
    _activeSpecialty = specialty;
    _activeQuery = query;
    _activeElderId = elderId;
    _only24hEmergency = only24hEmergency;
    emit(
      _repository.filterHospitals(
        specialty: specialty,
        query: query,
        elderId: elderId,
        only24hEmergency: only24hEmergency,
      ),
    );
  }

  void addHospital(HospitalEntity hospital) => _repository.addHospital(hospital);
  void updateHospital(HospitalEntity updated) =>
      _repository.updateHospital(updated);
  void deleteHospital(String providerId) =>
      _repository.deleteHospital(providerId);

  @override
  Future<void> close() async {
    await _sub?.cancel();
    if (_ownsRepository) _repository.dispose();
    return super.close();
  }
}

class VisitsCubit extends Cubit<List<VisitPlanEntity>> {
  VisitsCubit({HealthcareRepository? repository})
    : this._(
        repository ?? HealthcareRepositoryImpl(),
        ownsRepository: repository == null,
      );

  VisitsCubit._(this._repository, {required bool ownsRepository})
    : _ownsRepository = ownsRepository,
      super(_repository.currentVisits) {
    _sub = _repository.watchVisits().listen((items) {
      if (!isClosed) emit(items);
    });
  }

  final HealthcareRepository _repository;
  final bool _ownsRepository;
  StreamSubscription<List<VisitPlanEntity>>? _sub;

  void addVisit(VisitPlanEntity visit) => _repository.addVisit(visit);
  void updateVisit(VisitPlanEntity updated) => _repository.updateVisit(updated);
  void cancelVisit(String appointmentId) =>
      _repository.cancelVisit(appointmentId);
  void deleteVisit(String appointmentId) =>
      _repository.deleteVisit(appointmentId);

  @override
  Future<void> close() async {
    await _sub?.cancel();
    if (_ownsRepository) _repository.dispose();
    return super.close();
  }
}
