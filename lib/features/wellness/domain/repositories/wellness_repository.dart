import '../entities/daily_habits_entity.dart';

abstract interface class WellnessRepository {
  Map<String, DailyHabitsEntity> get currentHabits;
  Stream<Map<String, DailyHabitsEntity>> watchHabits();
  DailyHabitsEntity habitsFor(String elderId);

  void logWaterCup(String elderId);
  void undoWaterCup(String elderId);
  void updateWaterPlan({
    required String elderId,
    required int goalCups,
    required bool reminderEnabled,
    required int intervalHours,
  });

  void logWalkingMinutes(String elderId, {int delta = 5});
  void undoWalkingMinutes(String elderId, {int delta = 5});
  void updateWalkingPlan({
    required String elderId,
    required int goalMinutes,
    required bool reminderEnabled,
    required int intervalHours,
  });

  void dispose();
}
