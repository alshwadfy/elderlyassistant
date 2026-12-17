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
import 'package:elderlyassistant/features/family/presentation/screens/family_saved_hospitals_screen.dart';
import 'package:elderlyassistant/features/family/presentation/screens/family_visits_list_screen.dart';
import 'package:elderlyassistant/features/family/presentation/screens/safe_location_screen.dart';
import 'package:elderlyassistant/features/family/presentation/screens/senior_medical_card_screen.dart';
import 'package:elderlyassistant/features/family/presentation/screens/weekly_report_screen.dart';
import 'package:elderlyassistant/features/healthcare/data/repositories/healthcare_repository_impl.dart';
import 'package:elderlyassistant/features/healthcare/domain/entities/hospital_entity.dart';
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

        expect(selectedCubit.state.activeElder.name, equals('الحجة نادية سعيد'));
        selectedCubit.selectElder('elder_kamal');
        expect(selectedCubit.state.activeElder.name, equals('كمال فاروق'));

        final nadiaCard = medicalCubit.profileFor('elder_nadia');
        medicalCubit.updateProfile(nadiaCard.copyWith(bloodType: 'AB+'));
        expect(
          medicalCubit.profileFor('elder_nadia').bloodType,
          equals('AB+'),
        );

        final zone = safeZoneCubit.zoneFor('elder_nadia');
        safeZoneCubit.updateSafeZone(
          zone.copyWith(
            homeAddress: '24 شارع البيطاش، العجمي',
            radiusMeters: 250,
          ),
        );
        expect(safeZoneCubit.zoneFor('elder_nadia').radiusMeters, equals(250));
        expect(
          repo.linkedElders
              .firstWhere((e) => e.elderId == 'elder_nadia')
              .homeAddress,
          equals('24 شارع البيطاش، العجمي'),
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

    test(
      'Caregiver private SavedHospitals CRUD updates elder list and isolates per elderId',
      () async {
        final repo = HealthcareRepositoryImpl();
        final cubit = HospitalsCubit(repository: repo);

        final initialCount = cubit.state.length;
        expect(initialCount, equals(3));

        // Positive: Caregiver adds a private hospital with coordinates & phone for elder_nadia
        cubit.addHospital(
          const HospitalEntity(
            providerId: 'hosp_dar_alfouad',
            elderId: 'elder_nadia',
            addedByCaregiverName: 'فاطمة حسن',
            name: 'مستشفى دار الفؤاد',
            type: 'القلب والطوارئ',
            address: 'طريق النصر، مدينة نصر',
            distanceKm: 4.5,
            estimatedMinutes: 11,
            latitude: 30.0715,
            longitude: 31.3412,
            specialties: ['عيادة القلب'],
            phone: '+20 2 16370',
          ),
        );
        expect(cubit.state.length, equals(initialCount + 1));
        expect(
          cubit.state.first.name,
          equals('مستشفى دار الفؤاد'),
        );

        // Positive: Caregiver edits hospital phone & coordinates
        cubit.updateHospital(
          cubit.state.first.copyWith(phone: '+20 2 2419 9999', latitude: 30.0801),
        );
        expect(cubit.state.first.phone, equals('+20 2 2419 9999'));
        expect(cubit.state.first.latitude, equals(30.0801));

        // Negative / Isolation check: filtering for elder_kamal does NOT expose elder_nadia's private hospitals!
        cubit.filter(elderId: 'elder_kamal');
        expect(cubit.state, isEmpty);

        // Reset to elder_nadia and delete the newly added hospital
        cubit.filter(elderId: 'elder_nadia');
        expect(cubit.state.length, equals(initialCount + 1));
        cubit.deleteHospital('hosp_dar_alfouad');
        expect(cubit.state.length, equals(initialCount));

        await cubit.close();
        repo.dispose();
      },
    );

    testWidgets(
      'FamilySavedHospitalsScreen lets caregiver add a private hospital that syncs to HospitalsCubit',
      (tester) async {
        await tester.pumpWidget(
          const RafiqAppProviders(
            child: MyApp(homeOverride: FamilySavedHospitalsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('المستشفيات المسجّلة'), findsOneWidget);
        await tester.tap(find.byKey(const Key('open_add_hospital_sheet_btn')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('caregiver_hosp_name_field')),
          'مركز القلب التخصصي',
        );
        await tester.enterText(
          find.byKey(const Key('caregiver_hosp_phone_field')),
          '0224159900',
        );
        await tester.ensureVisible(
          find.byKey(const Key('caregiver_save_hospital_btn')),
        );
        await tester.tap(find.byKey(const Key('caregiver_save_hospital_btn')));
        await tester.pumpAndSettle();

        expect(find.text('مركز القلب التخصصي'), findsOneWidget);
      },
    );
  });
}
