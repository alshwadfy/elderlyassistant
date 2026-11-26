import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/repositories/medication_repository_impl.dart';
import '../../domain/entities/reminder_entity.dart';
import '../../domain/repositories/medication_repository.dart';

/// Medication & Daily Routine Timeline Cubit (`أدويتي`, Elder Home & Family Portal).
///
/// Subscribes purely to `MedicationRepository.watchReminders()` (`sync: true`)
/// so every repository change produces **exactly one** deterministic state emission.
class MedicationsCubit extends Cubit<List<ReminderEntity>> {
  MedicationsCubit({MedicationRepository? repository})
    : this._(
        repository ?? MedicationRepositoryImpl(),
        ownsRepository: repository == null,
      );

  MedicationsCubit._(this._repository, {required bool ownsRepository})
    : _ownsRepository = ownsRepository,
      super(_repository.currentReminders) {
    _sub = _repository.watchReminders().listen((items) {
      if (!isClosed) emit(items);
    });
  }

  final MedicationRepository _repository;
  final bool _ownsRepository;
  StreamSubscription<List<ReminderEntity>>? _sub;

  void toggleStatus(
    String reminderId, {
    DoseLoggedBy actor = DoseLoggedBy.elder,
    String? actorName,
  }) {
    _repository.toggleStatus(reminderId, actor: actor, actorName: actorName);
  }

  void setStatus(
    String reminderId,
    ReminderStatus newStatus, {
    DoseLoggedBy actor = DoseLoggedBy.elder,
    String? actorName,
  }) {
    _repository.setStatus(
      reminderId,
      newStatus,
      actor: actor,
      actorName: actorName,
    );
  }

  String? logDoseByMedicationName(
    String? medicationQuery, {
    String elderId = 'elder_hassan',
  }) {
    return _repository.logDoseByMedicationName(
      medicationQuery,
      elderId: elderId,
    );
  }

  void refillStock(String reminderId, {int addCount = 30}) {
    _repository.refillStock(reminderId, addCount: addCount);
  }

  void addReminder(ReminderEntity reminder) {
    _repository.addReminder(reminder);
  }

  void updateReminder(ReminderEntity updated) {
    _repository.updateReminder(updated);
  }

  void deleteReminder(String reminderId) {
    _repository.deleteReminder(reminderId);
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    if (_ownsRepository) {
      _repository.dispose();
    }
    return super.close();
  }
}
