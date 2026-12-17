import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/services/local_notification_service.dart';
import '../../data/repositories/medication_repository_impl.dart';
import '../../domain/entities/reminder_entity.dart';
import '../../domain/repositories/medication_repository.dart';

/// Medication & Daily Routine Timeline Cubit (`أدويتي`, Elder Home & Family Portal).
///
/// Subscribes purely to `MedicationRepository.watchReminders()` (`sync: true`)
/// so every repository change produces **exactly one** deterministic state emission,
/// and reconciles offline local medication alarms via `LocalNotificationService`.
class MedicationsCubit extends Cubit<List<ReminderEntity>> {
  MedicationsCubit({
    MedicationRepository? repository,
    LocalNotificationService? localNotificationService,
    bool Function()? isArabicProvider,
    bool Function()? notificationsEnabledProvider,
  }) : this._(
         repository ?? MedicationRepositoryImpl(),
         ownsRepository: repository == null,
         localNotificationService: localNotificationService,
         isArabicProvider: isArabicProvider,
         notificationsEnabledProvider: notificationsEnabledProvider,
       );

  MedicationsCubit._(
    this._repository, {
    required bool ownsRepository,
    LocalNotificationService? localNotificationService,
    bool Function()? isArabicProvider,
    bool Function()? notificationsEnabledProvider,
  }) : _ownsRepository = ownsRepository,
       _localNotifications = localNotificationService,
       _isArabicProvider = isArabicProvider,
       _notificationsEnabledProvider = notificationsEnabledProvider,
       super(_repository.currentReminders) {
    _sub = _repository.watchReminders().listen((items) {
      if (!isClosed) {
        emit(items);
        _scheduleOfflineAlarms(items);
      }
    });
    _scheduleOfflineAlarms(_repository.currentReminders);
  }

  final MedicationRepository _repository;
  final bool _ownsRepository;
  final LocalNotificationService? _localNotifications;
  final bool Function()? _isArabicProvider;
  final bool Function()? _notificationsEnabledProvider;
  StreamSubscription<List<ReminderEntity>>? _sub;

  void _scheduleOfflineAlarms(List<ReminderEntity> items) {
    final svc = _localNotifications;
    if (svc == null) return;
    unawaited(
      svc.syncMedicationReminders(
        items,
        isArabic: _isArabicProvider?.call() ?? true,
        enabled: _notificationsEnabledProvider?.call() ?? true,
      ),
    );
  }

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
    String elderId = 'elder_nadia',
  }) {
    return _repository.logDoseByMedicationName(
      medicationQuery,
      elderId: elderId,
    );
  }

  void refillStock(String reminderId, {int addCount = 30}) {
    _repository.refillStock(reminderId, addCount: addCount);
  }

  void snoozeReminder(String reminderId, {int minutes = 10}) {
    _repository.snoozeReminder(reminderId, minutes: minutes);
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
