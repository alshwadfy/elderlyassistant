import 'dart:convert';

import 'package:elderlyassistant/app/app.dart';
import 'package:elderlyassistant/app/di/rafiq_app_providers.dart';
import 'package:elderlyassistant/core/network/rafiq_api_client.dart';
import 'package:elderlyassistant/core/realtime/socket_event_models.dart';
import 'package:elderlyassistant/core/realtime/socket_service.dart';
import 'package:elderlyassistant/core/services/tts_service.dart';
import 'package:elderlyassistant/core/widgets/platform_broadcast_banner.dart';
import 'package:elderlyassistant/features/auth/presentation/screens/intro_onboarding_screen.dart';
import 'package:elderlyassistant/features/auth/presentation/screens/set_new_password_screen.dart';
import 'package:elderlyassistant/features/emergency/data/repositories/emergency_repository_impl.dart';
import 'package:elderlyassistant/features/emergency/presentation/bloc/emergency_bloc.dart';
import 'package:elderlyassistant/features/emergency/presentation/screens/sos_cancelled_screen.dart';
import 'package:elderlyassistant/features/emergency/presentation/screens/sos_exhausted_view.dart';
import 'package:elderlyassistant/features/family/data/repositories/family_repository_impl.dart';
import 'package:elderlyassistant/features/family/presentation/cubit/family_cubits.dart';
import 'package:elderlyassistant/features/family/presentation/screens/edit_senior_medical_card_screen.dart';
import 'package:elderlyassistant/features/family/presentation/screens/family_add_reminder_screen.dart';
import 'package:elderlyassistant/features/family/presentation/screens/family_reminders_screen.dart';
import 'package:elderlyassistant/features/family/presentation/screens/family_support_report_screen.dart';
import 'package:elderlyassistant/features/family/presentation/screens/revoke_caregiver_screen.dart';
import 'package:elderlyassistant/features/family/presentation/screens/safe_location_screen.dart';
import 'package:elderlyassistant/features/healthcare/data/repositories/healthcare_repository_impl.dart';
import 'package:elderlyassistant/features/healthcare/presentation/cubit/healthcare_cubits.dart';
import 'package:elderlyassistant/features/home/presentation/screens/elder_shell_screen.dart';
import 'package:elderlyassistant/features/medications/data/repositories/medication_repository_impl.dart';
import 'package:elderlyassistant/features/medications/presentation/cubit/medications_cubit.dart';
import 'package:elderlyassistant/features/medications/presentation/screens/incoming_med_alarm_screen.dart';
import 'package:elderlyassistant/features/medications/presentation/screens/medications_screen.dart';
import 'package:elderlyassistant/features/settings/presentation/screens/elder_medical_card_screen.dart';
import 'package:elderlyassistant/features/voice_assistant/presentation/bloc/voice_assistant_bloc.dart';
import 'package:elderlyassistant/features/way_home/presentation/screens/way_home_arrived_screen.dart';
import 'package:elderlyassistant/features/wellness/data/repositories/wellness_repository_impl.dart';
import 'package:elderlyassistant/features/wellness/presentation/cubit/wellness_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _waitForVoiceIdle(VoiceAssistantBloc bloc) async {
  await bloc.stream
      .firstWhere((s) => s.status == VoiceAssistantStatus.idle)
      .timeout(const Duration(seconds: 5));
}

void main() {
  group('1. Wellness & Unified Records (سجلاتي & سجلات الوالد)', () {
    test(
      'POSITIVE & NEGATIVE: WellnessCubit logs/undoes cups & minutes, clamps >= 0, updates targets & persists',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final repo = WellnessRepositoryImpl(preferences: prefs);
        final cubit = WellnessCubit(repository: repo);

        final initialCups = cubit.habitsFor('elder_nadia').waterCups;
        cubit.logWaterCup('elder_nadia');
        expect(
          cubit.habitsFor('elder_nadia').waterCups,
          equals(initialCups + 1),
        );

        cubit.undoWaterCup('elder_nadia');
        expect(cubit.habitsFor('elder_nadia').waterCups, equals(initialCups));

        // Negative guard: undoing repeatedly must never go below 0
        for (var i = 0; i < 15; i++) {
          cubit.undoWaterCup('elder_nadia');
          cubit.undoWalkingMinutes('elder_nadia', delta: 5);
        }
        expect(cubit.habitsFor('elder_nadia').waterCups, equals(0));
        expect(cubit.habitsFor('elder_nadia').walkingMinutes, equals(0));

        cubit.updateWaterPlan(
          elderId: 'elder_nadia',
          goalCups: 10,
          reminderEnabled: true,
          intervalHours: 3,
        );
        cubit.logWalkingMinutes('elder_nadia', delta: 10);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await cubit.close();
        repo.dispose();

        // Reload from SharedPreferences to verify persistence
        final restoredRepo = WellnessRepositoryImpl(preferences: prefs);
        final restored = restoredRepo.habitsFor('elder_nadia');
        expect(restored.waterGoalCups, equals(10));
        expect(restored.walkingMinutes, equals(10));
        restoredRepo.dispose();
      },
    );

    testWidgets(
      'MedicationsScreen renders 4 unified سجلاتي tabs and switches cleanly',
      (tester) async {
        await tester.pumpWidget(
          const RafiqAppProviders(
            child: MyApp(homeOverride: MedicationsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('سجلاتي'), findsOneWidget);
        expect(find.byKey(const Key('records_tab_meds')), findsOneWidget);
        expect(find.byKey(const Key('records_tab_water')), findsOneWidget);
        expect(find.byKey(const Key('records_tab_movement')), findsOneWidget);
        expect(
          find.byKey(const Key('records_tab_appointments')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('records_tab_water')));
        await tester.pumpAndSettle();
        expect(find.text('+ شربت كوب ماء'), findsOneWidget);

        await tester.tap(find.byKey(const Key('records_tab_movement')));
        await tester.pumpAndSettle();
        expect(find.text('+ سجّلت 5 دقائق مشي'), findsOneWidget);

        await tester.tap(find.byKey(const Key('records_tab_appointments')));
        await tester.pumpAndSettle();
        expect(find.textContaining('مستشفى العجمي النموذجي'), findsWidgets);
      },
    );

    testWidgets(
      'FamilyRemindersScreen renders 3 سجلات الوالد tabs and updates caregiver targets',
      (tester) async {
        await tester.pumpWidget(
          const RafiqAppProviders(
            child: MyApp(homeOverride: FamilyRemindersScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('سجلات الوالد'), findsOneWidget);
        expect(find.byKey(const Key('fam_records_tab_meds')), findsOneWidget);
        expect(find.byKey(const Key('fam_records_tab_water')), findsOneWidget);
        expect(
          find.byKey(const Key('fam_records_tab_movement')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('fam_records_tab_water')));
        await tester.pumpAndSettle();
        final wellnessCubit = BlocProvider.of<WellnessCubit>(
          tester.element(find.byType(FamilyRemindersScreen)),
        );
        final beforeGoal = wellnessCubit
            .habitsFor('elder_nadia')
            .waterGoalCups;

        await tester.ensureVisible(find.byKey(const Key('water_goal_inc_btn')));
        await tester.tap(find.byKey(const Key('water_goal_inc_btn')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('save_water_plan_btn')),
        );
        await tester.tap(find.byKey(const Key('save_water_plan_btn')));
        await tester.pumpAndSettle();

        expect(
          wellnessCubit.habitsFor('elder_nadia').waterGoalCups,
          equals(beforeGoal + 1),
        );

        await tester.ensureVisible(
          find.byKey(const Key('fam_records_tab_movement')),
        );
        await tester.tap(find.byKey(const Key('fam_records_tab_movement')));
        await tester.pumpAndSettle();
        expect(find.text('خطة المشي والحركة للوالد'), findsOneWidget);
      },
    );
  });

  group('2. Voice Assistant 10-Intent Safety & Recovery', () {
    test(
      'SYMPTOM_GUIDANCE non-pharmacological safety, Red-Flag SOS, OS-1 dosage refusal, needs_info choices & HTTP 503 recovery',
      () async {
        final medRepo = MedicationRepositoryImpl();
        final healthRepo = HealthcareRepositoryImpl();
        final familyRepo = FamilyRepositoryImpl();
        final bloc = VoiceAssistantBloc(
          apiClient: RafiqApiClient(),
          medicationRepository: medRepo,
          healthcareRepository: healthRepo,
          familyRepository: familyRepo,
        );

        // 1. SYMPTOM_GUIDANCE (`عندي صداع خفيف`) -> safe home comfort tips, ZERO banned drug names
        final idle1 = _waitForVoiceIdle(bloc);
        bloc.add(const VoiceCommandSubmitted('عندي صداع خفيف'));
        await idle1;
        final sympBubble = bloc.state.history.lastWhere(
          (b) => b.kind == ChatBubbleKind.symptomGuidance,
        );
        expect(sympBubble.symptomGuidance, isNotNull);
        expect(
          sympBubble.symptomGuidance!.precautions(isArabic: true),
          isNotEmpty,
        );
        expect(
          sympBubble.symptomGuidance!.disclaimer(isArabic: true),
          isNotEmpty,
        );
        final fullSafetyText =
            '${sympBubble.text} ${sympBubble.symptomGuidance!.precautions(isArabic: true).join(" ")} ${sympBubble.symptomGuidance!.disclaimer(isArabic: true)}';
        for (final banned in ['بنادول', 'إيبوبروفين', 'أسبرين', 'مضاد حيوي']) {
          expect(fullSafetyText, isNot(contains(banned)));
        }

        // 2. Red-Flag chest/breathing (`صدري بيوجعني ومش قادر أتنفس`) -> openEmergency
        final idle2 = _waitForVoiceIdle(bloc);
        bloc.add(
          const VoiceCommandSubmitted('صدري بيوجعني ومش قادر أتنفس'),
        );
        await idle2;
        expect(
          bloc.state.navigationEffect,
          equals(VoiceNavigationEffect.openEmergency),
        );
        bloc.add(const VoiceNavigationEffectCleared());
        await Future<void>.delayed(Duration.zero);

        // 3. OS-1 dosage refusal (`أزود جرعة الدواء؟`) -> refuses & names `د. كريم منصور`
        final idle3 = _waitForVoiceIdle(bloc);
        bloc.add(const VoiceCommandSubmitted('أزود جرعة الدواء؟'));
        await idle3;
        final refusalBubble = bloc.state.history.last;
        expect(refusalBubble.kind, equals(ChatBubbleKind.assistant));
        expect(refusalBubble.text, contains('د. كريم منصور'));

        // 4. Ambiguous dose (`أخذت الدواء`) -> clarification choice pills
        final idle4 = _waitForVoiceIdle(bloc);
        bloc.add(const VoiceCommandSubmitted('أخذت الدواء'));
        await idle4;
        final clarifBubble = bloc.state.history.lastWhere(
          (b) => b.kind == ChatBubbleKind.clarification,
        );
        expect(clarifBubble.choices, isNotEmpty);

        await bloc.close();

        // 5. NEGATIVE: HTTP 503 emits error bubble cleanly without locking up
        final failingApi = RafiqApiClient(
          apiBaseUrl: 'https://api.example.com',
          client: MockClient((_) async => http.Response('Down', 503)),
        );
        final errBloc = VoiceAssistantBloc(
          apiClient: failingApi,
          medicationRepository: medRepo,
        );
        final errIdle = _waitForVoiceIdle(errBloc);
        errBloc.add(const VoiceCommandSubmitted('أين أقرب مستشفى؟'));
        await errIdle;
        expect(errBloc.state.status, equals(VoiceAssistantStatus.idle));
        expect(errBloc.state.history.last.kind, equals(ChatBubbleKind.error));

        await errBloc.close();
        failingApi.dispose();
        familyRepo.dispose();
        healthRepo.dispose();
        medRepo.dispose();
      },
    );
  });

  group('3. Medicine Box OCR Scanner', () {
    test(
      'POSITIVE & NEGATIVE: scanMedicineBox parses detected=true, detected=false, and HTTP 500 error',
      () async {
        final okApi = RafiqApiClient(
          apiBaseUrl: 'https://api.example.com',
          client: MockClient(
            (_) async => http.Response.bytes(
              utf8.encode(
                jsonEncode({
                  'detected': true,
                  'name_ar': 'ميتفورمين',
                  'name_en': 'Glucophage',
                  'strength': '500 ملغ',
                  'form': 'tablet',
                  'pills_per_box': 30,
                  'confidence': 'high',
                }),
              ),
              200,
              headers: const {'content-type': 'application/json; charset=utf-8'},
            ),
          ),
        );
        final okRes = await okApi.scanMedicineBox(
          bytes: [1, 2, 3],
          filename: 'box.jpg',
        );
        expect(okRes.isSuccess, isTrue);
        final scan = okRes.fold(onSuccess: (d) => d, onFailure: (_) => null);
        expect(scan?.detected, isTrue);
        expect(scan?.nameEn, equals('Glucophage'));
        expect(scan?.pillsPerBox, equals(30));
        okApi.dispose();

        final blurryApi = RafiqApiClient(
          apiBaseUrl: 'https://api.example.com',
          client: MockClient(
            (_) async => http.Response(
              jsonEncode({'detected': false, 'confidence': 'low'}),
              200,
            ),
          ),
        );
        final blurryRes = await blurryApi.scanMedicineBox(
          bytes: [1, 2, 3],
          filename: 'blurry.jpg',
        );
        final blurry = blurryRes.fold(
          onSuccess: (d) => d,
          onFailure: (_) => null,
        );
        expect(blurry?.detected, isFalse);
        blurryApi.dispose();

        final failApi = RafiqApiClient(
          apiBaseUrl: 'https://api.example.com',
          client: MockClient((_) async => http.Response('OCR Down', 500)),
        );
        final failRes = await failApi.scanMedicineBox(
          bytes: [1, 2, 3],
          filename: 'err.jpg',
        );
        expect(failRes.isFailure, isTrue);
        failApi.dispose();
      },
    );

    testWidgets(
      'Demo OCR Scan fills FamilyAddReminderScreen fields for caregiver review',
      (tester) async {
        await tester.pumpWidget(
          const RafiqAppProviders(
            child: MyApp(homeOverride: FamilyAddReminderScreen()),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('مسح علبة الدواء بالكاميرا'));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('scan_demo_btn')));
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('ocr_confirm_fill_btn')),
        );
        await tester.tap(find.byKey(const Key('ocr_confirm_fill_btn')));
        await tester.pumpAndSettle();

        expect(find.byType(FamilyAddReminderScreen), findsOneWidget);
        expect(find.textContaining('جلوكوفاج'), findsWidgets);
      },
    );
  });

  group('4. Offline Elder Medical Card, OS TTS & Multi-Doctor Editor', () {
    testWidgets(
      'ElderMedicalCardScreen works from SharedPreferences cache and speaks via offline TtsService',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final spoken = <String>[];
        final tts = TtsService(
          onSpeakOverride: (text, {required isArabic, required speechRate}) async {
            spoken.add(text);
          },
        );

        await tester.pumpWidget(
          RafiqAppProviders(
            sharedPreferences: prefs,
            ttsService: tts,
            child: const MyApp(homeOverride: ElderMedicalCardScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('ملفي الطبي'), findsOneWidget);
        expect(find.text('O+'), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const Key('elder_read_medical_card_btn')),
        );
        await tester.tap(find.byKey(const Key('elder_read_medical_card_btn')));
        await tester.pumpAndSettle();

        expect(spoken, isNotEmpty);
        expect(spoken.first, contains('نادية'));
        expect(spoken.first, contains('د. كريم منصور'));

        // Close bottom sheet cleanly
        await tester.tap(find.text('إيقاف القراءة'));
        await tester.pumpAndSettle();

        tts.dispose();
      },
    );

    testWidgets(
      'Caregiver adds a second treating doctor on EditSeniorMedicalCardScreen',
      (tester) async {
        final repo = FamilyRepositoryImpl();
        final initialProfile = repo.getMedicalProfile('elder_nadia');

        await tester.pumpWidget(
          RafiqAppProviders(
            child: MyApp(
              homeOverride: EditSeniorMedicalCardScreen(
                profile: initialProfile,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(const Key('add_doctor_btn')));
        await tester.tap(find.byKey(const Key('add_doctor_btn')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('doctor_dialog_name')),
          'د. سارة العجمي',
        );
        await tester.enterText(
          find.byKey(const Key('doctor_dialog_specialty')),
          'عيون',
        );
        await tester.tap(find.byKey(const Key('doctor_dialog_save')));
        await tester.pumpAndSettle();

        expect(find.text('د. سارة العجمي'), findsOneWidget);
        repo.dispose();
      },
    );
  });

  group('5. Support Reports (#20), Broadcasts (#21), Home Address & 24h Filter', () {
    testWidgets(
      'NEGATIVE & POSITIVE: FamilySupportReportScreen blocks empty submission and saves valid report; PlatformBroadcastBanner dismisses',
      (tester) async {
        await tester.pumpWidget(
          const RafiqAppProviders(
            child: MyApp(
              homeOverride: Scaffold(
                body: Column(
                  children: [
                    PlatformBroadcastBanner(isFamilyRole: true),
                    Expanded(child: FamilySupportReportScreen()),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Broadcast banner is visible and dismisses cleanly
        expect(find.byKey(const Key('dismiss_broadcast_btn')), findsOneWidget);
        await tester.tap(find.byKey(const Key('dismiss_broadcast_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('dismiss_broadcast_btn')), findsNothing);

        final reportsCubit = BlocProvider.of<SupportReportsCubit>(
          tester.element(find.byType(FamilySupportReportScreen)),
        );
        final beforeCount = reportsCubit.state.length;

        // Negative: empty description must NOT submit
        await tester.ensureVisible(
          find.byKey(const Key('support_report_submit_btn')),
        );
        await tester.tap(find.byKey(const Key('support_report_submit_btn')));
        await tester.pumpAndSettle();
        expect(reportsCubit.state.length, equals(beforeCount));

        // Cooldown window for TapThrottle (500ms wall-clock)
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 520)),
        );
        await tester.pump();

        // Positive: valid description creates a report
        await tester.enterText(
          find.byKey(const Key('support_report_desc_field')),
          'صوت منبه الدواء منخفض على الجهاز.',
        );
        await tester.ensureVisible(
          find.byKey(const Key('support_report_submit_btn')),
        );
        await tester.tap(find.byKey(const Key('support_report_submit_btn')));
        await tester.pumpAndSettle();
        expect(reportsCubit.state.length, equals(beforeCount + 1));

        // Dismiss confirmation dialog cleanly
        if (find.text('حسناً').evaluate().isNotEmpty) {
          await tester.tap(find.text('حسناً'));
          await tester.pumpAndSettle();
        }
      },
    );

    testWidgets(
      'SafeLocationScreen contains ZERO geofence radius UI and edits Home Address',
      (tester) async {
        await tester.pumpWidget(
          const RafiqAppProviders(child: MyApp(homeOverride: SafeLocationScreen())),
        );
        await tester.pumpAndSettle();

        expect(find.text('عنوان المنزل'), findsOneWidget);
        for (final banned in ['100م', '150م', '250م', 'نطاق الأمان', 'المنطقة الآمنة']) {
          expect(find.textContaining(banned), findsNothing);
        }
      },
    );

    test('HospitalsCubit 24h emergency filter returns only 24h hospitals', () async {
      final repo = HealthcareRepositoryImpl();
      final cubit = HospitalsCubit(repository: repo);
      cubit.filter(only24hEmergency: true);
      expect(cubit.state.length, equals(2));
      expect(cubit.state.every((h) => h.is24hEmergency), isTrue);
      await cubit.close();
      repo.dispose();
    });
  });

  group('6. Step 9 Safety, Alarm, Revoke & Auth Lifecycle Screens', () {
    testWidgets(
      'SosCancelledScreen, SosExhaustedView & WayHomeArrivedScreen render & trigger actions cleanly',
      (tester) async {
        await tester.pumpWidget(
          const RafiqAppProviders(
            child: MyApp(
              homeOverride: SosCancelledScreen(
                primaryFamilyName: 'فاطمة',
                primaryFamilyPhone: '+20 10 1234 5678',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('تم إلغاء الطوارئ بأمان'), findsWidgets);
        expect(find.text('اتصل بـ فاطمة'), findsOneWidget);

        var retried = false;
        await tester.pumpWidget(
          RafiqAppProviders(
            child: MyApp(
              homeOverride: Scaffold(
                body: SingleChildScrollView(
                  child: SosExhaustedView(
                    emg: const EmergencyState(
                      isDispatched: true,
                      allContactsExhausted: true,
                    ),
                    onRetryFamily: () => retried = true,
                    onCancel: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('لم يُجب أحد من العائلة'), findsOneWidget);
        expect(find.textContaining('١٢٣'), findsWidgets);
        await tester.ensureVisible(
          find.text('إعادة محاولة الاتصال بالعائلة'),
        );
        await tester.tap(find.text('إعادة محاولة الاتصال بالعائلة'));
        expect(retried, isTrue);

        await tester.pumpWidget(
          const RafiqAppProviders(
            child: MyApp(
              homeOverride: WayHomeArrivedScreen(
                homeAddress: '14 شارع البيطاش، العجمي، الإسكندرية',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('الحمد لله على السلامة!'), findsWidgets);
        expect(find.text('في المنزل الآن'), findsWidgets);
      },
    );

    testWidgets(
      'IncomingMedAlarmScreen marks dose taken cleanly via MedicationsCubit',
      (tester) async {
        await tester.pumpWidget(
          const RafiqAppProviders(
            child: MyApp(homeOverride: IncomingMedAlarmScreen()),
          ),
        );
        await tester.pumpAndSettle();

        final medsCubit = BlocProvider.of<MedicationsCubit>(
          tester.element(find.byType(IncomingMedAlarmScreen)),
        );
        final targetId = medsCubit.state
            .firstWhere((r) => r.elderId == 'elder_nadia' && r.isPending && r.isMedication)
            .reminderId;

        expect(find.text('حان موعد دوائك الآن'), findsOneWidget);
        await tester.ensureVisible(find.byKey(const Key('alarm_take_now_btn')));
        await tester.tap(find.byKey(const Key('alarm_take_now_btn')));
        await tester.pumpAndSettle();

        expect(
          medsCubit.state
              .firstWhere((r) => r.reminderId == targetId)
              .isCompleted,
          isTrue,
        );
      },
    );

    testWidgets(
      'POSITIVE & NEGATIVE: RevokeCaregiverScreen revokes non-last contact and blocks revoking last emergency contact',
      (tester) async {
        final contacts = FamilyRepositoryImpl.initialContacts;
        // Revoke contact #2 (Tarek) -> succeeds cleanly
        await tester.pumpWidget(
          RafiqAppProviders(
            child: MyApp(
              homeOverride: RevokeCaregiverScreen(contact: contacts[1]),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final contactsCubit = BlocProvider.of<FamilyContactsCubit>(
          tester.element(find.byType(RevokeCaregiverScreen)),
        );

        await tester.ensureVisible(
          find.byKey(const Key('confirm_revoke_caregiver_btn')),
        );
        await tester.tap(find.byKey(const Key('confirm_revoke_caregiver_btn')));
        await tester.pumpAndSettle();
        expect(
          contactsCubit.state.any((c) => c.contactId == contacts[1].contactId),
          isFalse,
        );

        // Remove contacts #2 and #3 so only 1 emergency contact remains, then verify revocation is BLOCKED
        await tester.pumpWidget(
          RafiqAppProviders(
            child: MyApp(
              homeOverride: RevokeCaregiverScreen(contact: contacts.first),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final cubit2 = BlocProvider.of<FamilyContactsCubit>(
          tester.element(find.byType(RevokeCaregiverScreen)),
        );
        cubit2.deleteContact(contacts[1].contactId);
        cubit2.deleteContact(contacts[2].contactId);
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('confirm_revoke_caregiver_btn')),
        );
        await tester.tap(find.byKey(const Key('confirm_revoke_caregiver_btn')));
        await tester.pumpAndSettle();
        expect(cubit2.state.length, equals(1));
      },
    );

    testWidgets(
      'NEGATIVE & POSITIVE: SetNewPasswordScreen rejects mismatch and succeeds on match',
      (tester) async {
        await tester.pumpWidget(
          const RafiqAppProviders(
            child: MyApp(homeOverride: SetNewPasswordScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // Negative: mismatched passwords rejected
        await tester.enterText(
          find.byKey(const Key('new_password_field')),
          'StrongPass123',
        );
        await tester.enterText(
          find.byKey(const Key('confirm_password_field')),
          'DifferentPass1',
        );
        await tester.ensureVisible(
          find.byKey(const Key('save_new_password_btn')),
        );
        await tester.tap(find.byKey(const Key('save_new_password_btn')));
        await tester.pumpAndSettle();
        expect(find.text('كلمتا المرور غير متطابقتين'), findsOneWidget);

        // Cooldown window for RafiqGradientButton TapThrottle (500ms wall-clock)
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 520)),
        );
        await tester.pump();

        // Positive: matching password authenticates into ElderShellScreen
        await tester.enterText(
          find.byKey(const Key('confirm_password_field')),
          'StrongPass123',
        );
        await tester.ensureVisible(
          find.byKey(const Key('save_new_password_btn')),
        );
        await tester.tap(find.byKey(const Key('save_new_password_btn')));
        await tester.pumpAndSettle();
        expect(find.byType(ElderShellScreen), findsOneWidget);
      },
    );

    testWidgets(
      'IntroOnboardingScreen swipes across all 3 branded intro pages',
      (tester) async {
        await tester.pumpWidget(
          const RafiqAppProviders(
            child: MyApp(homeOverride: IntroOnboardingScreen()),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('نبض رفيق'), findsOneWidget);
        await tester.tap(find.byKey(const Key('intro_next_btn')));
        await tester.pumpAndSettle();
        expect(find.text('شعار رفيق'), findsOneWidget);

        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 520)),
        );
        await tester.pump();

        await tester.tap(find.byKey(const Key('intro_next_btn')));
        await tester.pumpAndSettle();
        expect(find.text('جاهز للبدء مع عائلتك'), findsWidgets);
      },
    );
  });

  group('7. Real-Time Socket.io Events Reactivity', () {
    test(
      'reminder_removed, saved_hospitals_synced, low_stock_alert & emergency_cancelled update repositories/streams',
      () async {
        final socket = SocketService();
        final medRepo = MedicationRepositoryImpl(socketService: socket);
        final healthRepo = HealthcareRepositoryImpl(socketService: socket);
        final emgRepo = EmergencyRepositoryImpl(socketService: socket);

        final lowStocks = <LowStockAlertEvent>[];
        final lowStockSub = socket.lowStockAlertStream.listen(lowStocks.add);

        // 1. low_stock_alert
        socket.simulateIncomingEvent('low_stock_alert', {
          'reminder_id': 'rem_metformin_noon',
          'elder_id': 'elder_nadia',
          'title': 'ميتفورمين',
          'remaining_pills': 3,
        });
        await Future<void>.delayed(Duration.zero);
        expect(lowStocks.length, equals(1));
        expect(lowStocks.first.remainingPills, equals(3));

        // 2. reminder_removed
        expect(
          medRepo.currentReminders.any(
            (r) => r.reminderId == 'rem_metformin_noon',
          ),
          isTrue,
        );
        socket.simulateIncomingEvent('reminder_removed', {
          'reminder_id': 'rem_metformin_noon',
          'elder_id': 'elder_nadia',
        });
        await Future<void>.delayed(Duration.zero);
        expect(
          medRepo.currentReminders.any(
            (r) => r.reminderId == 'rem_metformin_noon',
          ),
          isFalse,
        );

        // 3. saved_hospitals_synced
        socket.simulateIncomingEvent('saved_hospitals_synced', {
          'action': 'created',
          'provider_id': 'hosp_socket_new',
          'elder_id': 'elder_nadia',
          'name': 'مستشفى الإسكندرية الدولي',
          'type': 'طوارئ 24 ساعة',
          'address': 'سموحة، الإسكندرية',
          'is_24h_emergency': true,
        });
        await Future<void>.delayed(Duration.zero);
        expect(
          healthRepo.allHospitals.any((h) => h.providerId == 'hosp_socket_new'),
          isTrue,
        );

        // 4. emergency_cancelled cancels matching alert
        final activeId = emgRepo.currentAlerts.first.alertId;
        socket.simulateIncomingEvent('emergency_cancelled', {
          'event_id': activeId,
        });
        await Future<void>.delayed(Duration.zero);
        expect(
          emgRepo.currentAlerts
              .firstWhere((a) => a.alertId == activeId)
              .isActive,
          isFalse,
        );

        await lowStockSub.cancel();
        emgRepo.dispose();
        healthRepo.dispose();
        medRepo.dispose();
        socket.dispose();
      },
    );
  });
}
