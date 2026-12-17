import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/repositories/wellness_repository_impl.dart';
import '../../domain/entities/daily_habits_entity.dart';
import '../../domain/repositories/wellness_repository.dart';

/// Reactive Water & Walking Habits Cubit (`سجلاتي` & `سجلات الوالد`).
class WellnessCubit extends Cubit<Map<String, DailyHabitsEntity>> {
  WellnessCubit({WellnessRepository? repository})
    : this._(
        repository ?? WellnessRepositoryImpl(),
        ownsRepository: repository == null,
      );

  WellnessCubit._(this._repository, {required bool ownsRepository})
    : _ownsRepository = ownsRepository,
      super(_repository.currentHabits) {
    _sub = _repository.watchHabits().listen((items) {
      if (!isClosed) emit(items);
    });
  }

  final WellnessRepository _repository;
  final bool _ownsRepository;
  StreamSubscription<Map<String, DailyHabitsEntity>>? _sub;

  DailyHabitsEntity habitsFor(String elderId) =>
      state[elderId] ?? _repository.habitsFor(elderId);

  void logWaterCup(String elderId) => _repository.logWaterCup(elderId);
  void undoWaterCup(String elderId) => _repository.undoWaterCup(elderId);

  void updateWaterPlan({
    required String elderId,
    required int goalCups,
    required bool reminderEnabled,
    required int intervalHours,
  }) {
    _repository.updateWaterPlan(
      elderId: elderId,
      goalCups: goalCups,
      reminderEnabled: reminderEnabled,
      intervalHours: intervalHours,
    );
  }

  void logWalkingMinutes(String elderId, {int delta = 5}) =>
      _repository.logWalkingMinutes(elderId, delta: delta);
  void undoWalkingMinutes(String elderId, {int delta = 5}) =>
      _repository.undoWalkingMinutes(elderId, delta: delta);

  void updateWalkingPlan({
    required String elderId,
    required int goalMinutes,
    required bool reminderEnabled,
    required int intervalHours,
  }) {
    _repository.updateWalkingPlan(
      elderId: elderId,
      goalMinutes: goalMinutes,
      reminderEnabled: reminderEnabled,
      intervalHours: intervalHours,
    );
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    if (_ownsRepository) _repository.dispose();
    return super.close();
  }
}
