import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/repositories/healthcare_repository_impl.dart';
import '../../domain/entities/hospital_entity.dart';
import '../../domain/entities/visit_plan_entity.dart';
import '../../domain/repositories/healthcare_repository.dart';

class HospitalsCubit extends Cubit<List<HospitalEntity>> {
  HospitalsCubit({HealthcareRepository? repository})
    : _repository = repository ?? HealthcareRepositoryImpl(),
      super((repository ?? HealthcareRepositoryImpl()).allHospitals);

  final HealthcareRepository _repository;

  void filter({String specialty = 'الكل', String query = ''}) {
    emit(_repository.filterHospitals(specialty: specialty, query: query));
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
