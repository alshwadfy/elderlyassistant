import 'package:elderlyassistant/app/app.dart';
import 'package:elderlyassistant/app/di/rafiq_app_providers.dart';
import 'package:elderlyassistant/core/maps/rafiq_map_view.dart';
import 'package:elderlyassistant/core/network/rafiq_api_client.dart';
import 'package:elderlyassistant/features/emergency/data/repositories/emergency_repository_impl.dart';
import 'package:elderlyassistant/features/emergency/presentation/bloc/emergency_bloc.dart';
import 'package:elderlyassistant/features/family/data/repositories/family_repository_impl.dart';
import 'package:elderlyassistant/features/family/presentation/cubit/family_cubits.dart';
import 'package:elderlyassistant/features/family/presentation/screens/family_active_sos_screen.dart';
import 'package:elderlyassistant/features/family/presentation/screens/family_incoming_sos_screen.dart';
import 'package:elderlyassistant/features/family/presentation/screens/family_linking_screen.dart';
import 'package:elderlyassistant/features/family/presentation/screens/family_visits_list_screen.dart';
import 'package:elderlyassistant/features/family/presentation/screens/safe_location_screen.dart';
import 'package:elderlyassistant/features/family/presentation/screens/senior_medical_card_screen.dart';
import 'package:elderlyassistant/features/family/presentation/screens/weekly_report_screen.dart';
import 'package:elderlyassistant/features/healthcare/presentation/cubit/healthcare_cubits.dart';
import 'package:elderlyassistant/features/medications/data/repositories/medication_repository_impl.dart';
import 'package:elderlyassistant/features/medications/domain/entities/reminder_entity.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('Family Portal v4 Repositories, Streams & Screens', () {
    test(
      'MedicationRepositoryImpl tracks pill stock, refills bottle, and emits remote sync errors',
      () async {
        final failingApi = RafiqApiClient(
          apiBaseUrl: 'https://api.example.com',
          client: MockClient(
            (_) async => http.Response('Gateway Timeout', 504),
          ),
        );
        final repo = MedicationRepositoryImpl(apiClient: failingApi);
        final syncErrors = <String>[];
        final errSub = repo.watchSyncErrors().listen(syncErrors.add);

        final metformin = repo.currentReminders.firstWhere(
          (r) => r.reminderId == 'rem_metformin_noon',
        );
        expect(metformin.remainingPills, equals(4));
        expect(metformin.isLowStock, isTrue);

        // Completing dose decrements remaining pills from 4 -> 3
        repo.setStatus('rem_metformin_noon', ReminderStatus.completed);
        final afterDose = repo.currentReminders.firstWhere(
          (r) => r.reminderId == 'rem_metformin_noon',
        );
        expect(afterDose.remainingPills, equals(3));

        // Refill adds +30 pills -> 33 (no longer low stock)
        repo.refillStock('rem_metformin_noon', addCount: 30);
        final refilled = repo.currentReminders.firstWhere(
          (r) => r.reminderId == 'rem_metformin_noon',
        );
        expect(refilled.remainingPills, equals(33));
        expect(refilled.isLowStock, isFalse);

        await Future<void>.delayed(const Duration(milliseconds: 30));
        // Negative check: HTTP 504 errors were captured on watchSyncErrors (not silently swallowed!)
        expect(syncErrors, isNotEmpty);
        expect(syncErrors.first, contains('504'));

        await errSub.cancel();
        repo.dispose();
        failingApi.dispose();
      },
    );

    test(
      'Reordering priority contacts in FamilyContactsCubit updates EmergencyBloc priority #1 live',
      () async {
        final familyRepo = FamilyRepositoryImpl();
        final emgRepo = EmergencyRepositoryImpl(initialSeed: const []);
        final contactsCubit = FamilyContactsCubit(repository: familyRepo);
        final emgBloc = EmergencyBloc(
          repository: emgRepo,
          familyRepository: familyRepo,
        );

        expect(contactsCubit.state.first.name, equals('فاطمة'));
        expect(contactsCubit.state[1].name, equals('طارق'));

        // Move Tarek (index 1) up to Priority #1 (index 0)
        contactsCubit.reorderContacts(1, 0);
        await Future<void>.delayed(Duration.zero);

        expect(contactsCubit.state.first.name, equals('طارق'));
        expect(contactsCubit.state.first.priorityOrder, equals(1));
        expect(emgBloc.state.primaryContact?.name, equals('طارق'));

        await emgBloc.close();
        await contactsCubit.close();
        emgRepo.dispose();
        familyRepo.dispose();
      },
    );

    test(
      'SelectedElderCubit, SeniorMedicalCardCubit, SafeZoneCubit & CaregiverRequestsCubit stream updates',
      () async {
        final repo = FamilyRepositoryImpl();
        final selectedCubit = SelectedElderCubit(repository: repo);
        final medicalCubit = SeniorMedicalCardCubit(repository: repo);
        final safeZoneCubit = SafeZoneCubit(repository: repo);
        final requestsCubit = CaregiverRequestsCubit(repository: repo);

        expect(selectedCubit.state.activeElder.name, equals('حسن إبراهيم'));
        selectedCubit.selectElder('elder_kamal');
        expect(selectedCubit.state.activeElder.name, equals('كمال فاروق'));

        final hassanCard = medicalCubit.profileFor('elder_hassan');
        medicalCubit.updateProfile(hassanCard.copyWith(bloodType: 'AB+'));
        expect(
          medicalCubit.profileFor('elder_hassan').bloodType,
          equals('AB+'),
        );

        final zone = safeZoneCubit.zoneFor('elder_hassan');
        safeZoneCubit.updateSafeZone(
          zone.copyWith(
            homeAddress: '90 شارع النزهة، مصر الجديدة',
            radiusMeters: 250,
          ),
        );
        expect(safeZoneCubit.zoneFor('elder_hassan').radiusMeters, equals(250));
        expect(
          repo.linkedElders
              .firstWhere((e) => e.elderId == 'elder_hassan')
              .homeAddress,
          equals('90 شارع النزهة، مصر الجديدة'),
        );

        final req = requestsCubit.submitLinkRequest(
          elderCodeOrPhone: 'RFQ-4829',
          caregiverName: 'سارة حسن',
          role: 'الابنة',
          phone: '01007778899',
        );
        expect(requestsCubit.state.first.requestId, equals(req.requestId));

        await selectedCubit.close();
        await medicalCubit.close();
        await safeZoneCubit.close();
        await requestsCubit.close();
        repo.dispose();
      },
    );

    testWidgets(
      'FamilyIncomingSosScreen acknowledges alert -> FamilyActiveSosScreen resolves alert cleanly',
      (tester) async {
        final alert = EmergencyRepositoryImpl.defaultInitialAlerts.first;
        await tester.pumpWidget(
          RafiqAppProviders(
            child: MyApp(homeOverride: FamilyIncomingSosScreen(alert: alert)),
          ),
        );
        await tester.pump();

        expect(find.text('تنبيه طوارئ وارد'), findsOneWidget);
        expect(find.byType(RafiqMapView), findsOneWidget);

        await tester.ensureVisible(find.text('استجبت — أنا في الطريق'));
        await tester.tap(find.text('استجبت — أنا في الطريق'));
        await tester.pumpAndSettle();

        expect(find.byType(FamilyActiveSosScreen), findsOneWidget);
        expect(find.text('في الطريق للوالد'), findsOneWidget);

        final alertsCubit = BlocProvider.of<FamilyAlertsCubit>(
          tester.element(find.byType(FamilyActiveSosScreen)),
        );
        expect(alertsCubit.state.first.isAcknowledged, isTrue);

        await tester.ensureVisible(find.text('تم الاطمئنان — إغلاق البلاغ'));
        await tester.tap(find.text('تم الاطمئنان — إغلاق البلاغ'));
        await tester.pumpAndSettle();
        expect(alertsCubit.state.first.isActive, isFalse);
      },
    );

    testWidgets(
      'SafeLocationScreen, WeeklyReportScreen, SeniorMedicalCardScreen, FamilyVisitsListScreen & FamilyLinkingScreen render cleanly',
      (tester) async {
        for (final screen in <Widget>[
          const SafeLocationScreen(),
          const WeeklyReportScreen(),
          const SeniorMedicalCardScreen(),
          const FamilyVisitsListScreen(),
          const FamilyLinkingScreen(),
        ]) {
          await tester.pumpWidget(
            RafiqAppProviders(child: MyApp(homeOverride: screen)),
          );
          await tester.pumpAndSettle();
        }

        // On FamilyLinkingScreen, submit link request and verify SnackBar
        await tester.ensureVisible(find.text('إرسال طلب الربط'));
        await tester.tap(find.text('إرسال طلب الربط'));
        await tester.pumpAndSettle();
        expect(find.textContaining('تم إرسال طلب الربط'), findsOneWidget);

        // Verify VisitsCubit still holds valid upcoming visits
        final visits = BlocProvider.of<VisitsCubit>(
          tester.element(find.byType(FamilyLinkingScreen)),
        ).state;
        expect(visits, isNotEmpty);
      },
    );
  });
}
