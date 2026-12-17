import '../entities/reminder_entity.dart';

/// Single-source-of-truth reactive contract for medications, routines & activities.
abstract interface class MedicationRepository {
  List<ReminderEntity> get currentReminders;
  Stream<List<ReminderEntity>> watchReminders();
  Stream<String> watchSyncErrors();

  void toggleStatus(
    String reminderId, {
    DoseLoggedBy actor = DoseLoggedBy.elder,
    String? actorName,
  });

  void setStatus(
    String reminderId,
    ReminderStatus newStatus, {
    DoseLoggedBy actor = DoseLoggedBy.elder,
    String? actorName,
  });

  /// Matches spoken medication name safely (two-pass: exact/fuzzy match first;
  /// only falls back to earliest pending medication if `medicationQuery` is empty).
  /// Returns the matched reminder title, or `null` if a non-empty query matched nothing.
  String? logDoseByMedicationName(
    String? medicationQuery, {
    String elderId = 'elder_nadia',
  });

  void refillStock(String reminderId, {int addCount = 30});
  void snoozeReminder(String reminderId, {int minutes = 10});

  void addReminder(ReminderEntity reminder);
  void updateReminder(ReminderEntity updated);
  void deleteReminder(String reminderId);
  void dispose();
}
