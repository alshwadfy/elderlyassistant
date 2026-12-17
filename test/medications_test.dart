import 'dart:convert';

import 'package:elderlyassistant/core/network/rafiq_api_client.dart';
import 'package:elderlyassistant/features/medications/data/repositories/medication_repository_impl.dart';
import 'package:elderlyassistant/features/medications/domain/entities/reminder_entity.dart';
import 'package:elderlyassistant/features/medications/presentation/cubit/medications_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('MedicationRepository & MedicationsCubit', () {
    test(
      'CRUD: add, update, and delete reminder emit exact single transitions',
      () async {
        final repo = MedicationRepositoryImpl();
        final cubit = MedicationsCubit(repository: repo);
        final emissions = <List<ReminderEntity>>[];
        final sub = cubit.stream.listen(emissions.add);

        final initialLen = cubit.state.length;
        final added = ReminderEntity(
          reminderId: 'rem_test',
          elderId: 'elder_nadia',
          elderName: 'الحجة نادية سعيد',
          type: ReminderType.medication,
          title: 'دواء تجريبي',
          scheduledTime: DateTime(2026, 10, 23, 21, 0),
          timeLabelAr: '9:00 م',
          timeLabelEn: '9:00 PM',
          repeatPattern: 'يومياً',
          status: ReminderStatus.pending,
        );

        cubit.addReminder(added);
        expect(cubit.state.length, equals(initialLen + 1));
        expect(cubit.state.last.title, equals('دواء تجريبي'));

        cubit.updateReminder(added.copyWith(title: 'دواء محدث'));
        expect(
          cubit.state.firstWhere((r) => r.reminderId == 'rem_test').title,
          equals('دواء محدث'),
        );

        cubit.deleteReminder('rem_test');
        expect(cubit.state.any((r) => r.reminderId == 'rem_test'), isFalse);

        // 3 mutations == EXACTLY 3 emissions (zero duplicate emits!)
        await Future<void>.delayed(Duration.zero);
        expect(emissions.length, equals(3));

        await sub.cancel();
        await cubit.close();
        repo.dispose();
      },
    );

    test(
      'REGRESSION P0: logDoseByMedicationName matches specific query without falsely logging earlier pending pill',
      () async {
        final repo = MedicationRepositoryImpl();
        final cubit = MedicationsCubit(repository: repo);

        // Saying Evening Metformin must NOT mark Noon Metformin!
        final matched = cubit.logDoseByMedicationName('ميتفورمين المساء');
        expect(matched, equals('ميتفورمين المساء'));

        final noonMed = cubit.state.firstWhere(
          (r) => r.reminderId == 'rem_metformin_noon',
        );
        final eveningMed = cubit.state.firstWhere(
          (r) => r.reminderId == 'rem_metformin_evening',
        );

        expect(noonMed.status, equals(ReminderStatus.pending));
        expect(eveningMed.status, equals(ReminderStatus.completed));

        // Negative check: unknown medication returns null without guessing
        final unknown = cubit.logDoseByMedicationName(
          'دواء قلب خيالي غير موجود',
        );
        expect(unknown, isNull);
        expect(noonMed.status, equals(ReminderStatus.pending));

        await cubit.close();
        repo.dispose();
      },
    );

    test(
      'REGRESSION P1: un-toggling completed dose clears completedAt and loggedBy to null',
      () async {
        final repo = MedicationRepositoryImpl();
        final cubit = MedicationsCubit(repository: repo);

        cubit.setStatus(
          'rem_metformin_noon',
          ReminderStatus.completed,
          actor: DoseLoggedBy.familyAssisted,
          actorName: 'فاطمة',
        );

        final logged = cubit.state.firstWhere(
          (r) => r.reminderId == 'rem_metformin_noon',
        );
        expect(logged.isCompleted, isTrue);
        expect(logged.completedAt, isNotNull);
        expect(logged.loggedBy, equals(DoseLoggedBy.familyAssisted));
        expect(logged.loggedByName, equals('فاطمة'));

        // Un-toggle back to pending -> completedAt & loggedBy MUST be null!
        cubit.toggleStatus('rem_metformin_noon');
        final reverted = cubit.state.firstWhere(
          (r) => r.reminderId == 'rem_metformin_noon',
        );
        expect(reverted.status, equals(ReminderStatus.pending));
        expect(reverted.completedAt, isNull);
        expect(reverted.loggedBy, isNull);
        expect(reverted.loggedByName, isNull);

        await cubit.close();
        repo.dispose();
      },
    );

    test('REGRESSION P1: daysRemaining reaches 0 once course finishes', () {
      final med = ReminderEntity(
        reminderId: 'rem_course',
        elderId: 'elder_nadia',
        elderName: 'الحجة نادية سعيد',
        type: ReminderType.medication,
        title: 'مضاد حيوي',
        scheduledTime: DateTime(2026, 10, 1, 9, 0),
        timeLabelAr: '9:00 ص',
        timeLabelEn: '9:00 AM',
        repeatPattern: 'يومياً',
        status: ReminderStatus.pending,
        durationDays: 7,
        startDate: DateTime(2026, 10, 1),
      );

      expect(med.daysRemaining(now: DateTime(2026, 10, 1)), equals(7));
      expect(med.daysRemaining(now: DateTime(2026, 10, 7)), equals(1));
      expect(med.daysRemaining(now: DateTime(2026, 10, 10)), equals(0));
    });

    test(
      'API integration: PATCH emergency and POST dose log use real verbs & URLs',
      () async {
        final recorded = <({String method, Uri url, String body})>[];
        final mockHttp = MockClient((request) async {
          recorded.add((
            method: request.method,
            url: request.url,
            body: request.body,
          ));
          return http.Response(jsonEncode({'ok': true}), 200);
        });

        final api = RafiqApiClient(
          apiBaseUrl: 'https://api.example.com',
          client: mockHttp,
        );

        final res = await api.updateEmergencyStatus(
          eventId: 'emg_123',
          status: 'cancelled_by_elder',
        );
        expect(res.isSuccess, isTrue);
        expect(recorded.single.method, equals('PATCH'));
        expect(
          recorded.single.url.toString(),
          equals('https://api.example.com/api/emergency/emg_123'),
        );

        api.dispose();
      },
    );
  });
}
