import 'package:elderlyassistant/core/network/rafiq_api_client.dart';
import 'package:elderlyassistant/core/realtime/socket_service.dart';
import 'package:elderlyassistant/features/family/data/repositories/family_repository_impl.dart';
import 'package:elderlyassistant/features/healthcare/data/repositories/healthcare_repository_impl.dart';
import 'package:elderlyassistant/features/healthcare/presentation/cubit/healthcare_cubits.dart';
import 'package:elderlyassistant/features/medications/data/repositories/medication_repository_impl.dart';
import 'package:elderlyassistant/features/medications/presentation/cubit/medications_cubit.dart';
import 'package:elderlyassistant/features/voice_assistant/presentation/bloc/voice_assistant_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Future<void> _waitForIdle(VoiceAssistantBloc bloc) async {
  await bloc.stream
      .firstWhere((s) => s.status == VoiceAssistantStatus.idle)
      .timeout(const Duration(seconds: 5));
}

void main() {
  group('VoiceAssistantBloc', () {
    test(
      'LOG_DOSE, FIND_HOSPITAL filter, CALL_FAMILY live contact, EMERGENCY & WAY_HOME navigation',
      () async {
        final medRepo = MedicationRepositoryImpl();
        final healthRepo = HealthcareRepositoryImpl();
        final familyRepo = FamilyRepositoryImpl();
        final medsCubit = MedicationsCubit(repository: medRepo);
        final bloc = VoiceAssistantBloc(
          apiClient: RafiqApiClient(),
          medicationRepository: medRepo,
          healthcareRepository: healthRepo,
          familyRepository: familyRepo,
        );

        // 1. LOG_DOSE for evening Metformin logs exact dose via reactive repo
        final idle1 = _waitForIdle(bloc);
        bloc.add(const VoiceCommandSubmitted('أخذت حبة ميتفورمين المساء'));
        await idle1;
        expect(bloc.state.status, equals(VoiceAssistantStatus.idle));
        expect(
          medsCubit.state
              .firstWhere((r) => r.reminderId == 'rem_metformin_evening')
              .isCompleted,
          isTrue,
        );

        // 2. FIND_HOSPITAL with Ophthalmology (`عيون`) filters Al-Amal & Al-Nour
        final idle2 = _waitForIdle(bloc);
        bloc.add(const VoiceCommandSubmitted('أقرب مستشفى للعيون؟'));
        await idle2;
        final lastDoctorsBubble = bloc.state.history.lastWhere(
          (b) => b.kind == ChatBubbleKind.doctors,
        );
        expect(lastDoctorsBubble.doctors.length, equals(2));
        expect(
          lastDoctorsBubble.doctors.first.name,
          equals('مستشفى الأمل التخصصي'),
        );

        // 3. CALL_FAMILY resolves requested contact (`طارق`) & emits dialPhone effect
        final idle3 = _waitForIdle(bloc);
        bloc.add(const VoiceCommandSubmitted('اتصل بطارق'));
        await idle3;
        final callBubble = bloc.state.history.lastWhere(
          (b) => b.kind == ChatBubbleKind.familyCall,
        );
        expect(callBubble.text, contains('طارق'));
        expect(callBubble.actionPhone, equals('+20 11 9876 5432'));
        expect(
          bloc.state.navigationEffect,
          equals(VoiceNavigationEffect.dialPhone),
        );
        expect(bloc.state.pendingDialPhone, equals('+20 11 9876 5432'));
        bloc.add(const VoiceNavigationEffectCleared());
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.pendingDialPhone, isNull);

        // 3B. CHECK_APPOINTMENTS queries upcoming VisitPlanEntity from HealthcareRepository
        final idle3b = _waitForIdle(bloc);
        bloc.add(
          const VoiceCommandSubmitted('متى موعد زيارتي القادمة للطبيب؟'),
        );
        await idle3b;
        final apptBubble = bloc.state.history.lastWhere(
          (b) => b.kind == ChatBubbleKind.appointmentInfo,
        );
        expect(apptBubble.text, contains('مستشفى العجمي النموذجي'));
        expect(apptBubble.text, contains('د. كريم منصور'));
        expect(apptBubble.visitPlan?.companionName, contains('فاطمة'));

        // 4. WAY_HOME & EMERGENCY emit navigation effects
        final idle4 = _waitForIdle(bloc);
        bloc.add(const VoiceCommandSubmitted('ساعدني أرجع للبيت'));
        await idle4;
        expect(bloc.state.status, equals(VoiceAssistantStatus.idle));
        expect(
          bloc.state.navigationEffect,
          equals(VoiceNavigationEffect.openWayHome),
        );
        bloc.add(const VoiceNavigationEffectCleared());
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.navigationEffect, equals(VoiceNavigationEffect.none));

        final idle5 = _waitForIdle(bloc);
        bloc.add(const VoiceCommandSubmitted('أحتاج إسعاف طوارئ'));
        await idle5;
        expect(
          bloc.state.navigationEffect,
          equals(VoiceNavigationEffect.openEmergency),
        );

        await bloc.close();
        await medsCubit.close();
        familyRepo.dispose();
        healthRepo.dispose();
        medRepo.dispose();
      },
    );

    test(
      'REGRESSION P0: HTTP error recovers cleanly to idle (no processing lockup)',
      () async {
        final failingClient = MockClient(
          (_) async => http.Response('Service Unavailable', 503),
        );
        final apiClient = RafiqApiClient(
          apiBaseUrl: 'https://api.example.com',
          client: failingClient,
        );
        final medRepo = MedicationRepositoryImpl();
        final bloc = VoiceAssistantBloc(
          apiClient: apiClient,
          medicationRepository: medRepo,
        );

        final idle = _waitForIdle(bloc);
        bloc.add(const VoiceCommandSubmitted('أين أقرب مستشفى؟'));
        await idle;

        expect(bloc.state.status, equals(VoiceAssistantStatus.idle));
        expect(bloc.state.history.last.kind, equals(ChatBubbleKind.error));

        await bloc.close();
        medRepo.dispose();
        apiClient.dispose();
      },
    );

    test(
      'CREATE_REMINDER & CHECK_REMINDERS intents + Socket reminder_synced & visit_plan_synced',
      () async {
        final socket = SocketService();
        final medRepo = MedicationRepositoryImpl(socketService: socket);
        final healthRepo = HealthcareRepositoryImpl(socketService: socket);
        final medsCubit = MedicationsCubit(repository: medRepo);
        final visitsCubit = VisitsCubit(repository: healthRepo);
        final bloc = VoiceAssistantBloc(
          apiClient: RafiqApiClient(),
          medicationRepository: medRepo,
          healthcareRepository: healthRepo,
        );

        final beforePendingCount = medsCubit.state
            .where((r) => r.elderId == 'elder_nadia' && r.isPending)
            .length;

        // CHECK_REMINDERS reports upcoming reminders without marking any completed
        final idle1 = _waitForIdle(bloc);
        bloc.add(const VoiceCommandSubmitted('ما هي أدويتي القادمة؟'));
        await idle1;
        expect(bloc.state.status, equals(VoiceAssistantStatus.idle));
        expect(
          medsCubit.state
              .where((r) => r.elderId == 'elder_nadia' && r.isPending)
              .length,
          equals(beforePendingCount),
        );
        expect(bloc.state.history.last.text, contains('تذكيرات قادمة'));

        // CREATE_REMINDER adds a new reminder to MedicationRepository
        final idle2 = _waitForIdle(bloc);
        bloc.add(
          const VoiceCommandSubmitted('ذكّرني بفيتامين د الساعة 5 مساءً'),
        );
        await idle2;
        expect(medsCubit.state.any((r) => r.title == 'فيتامين'), isTrue);

        // Socket synchronization for remote caregiver reminder & visit plan
        socket.simulateIncomingEvent('reminder_synced', {
          'reminder_id': 'rem_socket_zinc',
          'elder_id': 'elder_nadia',
          'elder_name': 'الحجة نادية سعيد',
          'type': 'medication',
          'title': 'زنك 25 ملغ',
          'scheduled_time': '2026-10-23T21:00:00.000',
          'time_label_ar': '9:00 م',
          'time_label_en': '9:00 PM',
          'repeat_pattern': 'يومياً',
          'status': 'pending',
        });
        socket.simulateIncomingEvent('visit_plan_synced', {
          'appointment_id': 'visit_socket_eyes',
          'elder_id': 'elder_nadia',
          'elder_name': 'الحجة نادية سعيد',
          'provider_id': 'hosp_amal',
          'doctor_name': 'د. منى شوقي',
          'hospital_name': 'مستشفى الأمل التخصصي',
          'department': 'عيادة العيون',
          'specialty': 'العيون',
          'scheduled_at': '2026-11-10T10:30:00.000',
          'date_label_ar': '10 نوفمبر 2026',
          'date_label_en': 'Nov 10, 2026',
          'time_label_ar': '10:30 ص',
          'time_label_en': '10:30 AM',
          'address': 'هانوفيل، العجمي، الإسكندرية',
          'companion_name': 'فاطمة حسن',
          'companion_relation': 'الابنة · المرافق المحدد',
          'status': 'upcoming',
        });

        await Future<void>.delayed(Duration.zero);
        expect(medsCubit.state.any((r) => r.title == 'زنك 25 ملغ'), isTrue);
        expect(
          visitsCubit.state.any((v) => v.appointmentId == 'visit_socket_eyes'),
          isTrue,
        );

        await bloc.close();
        await medsCubit.close();
        await visitsCubit.close();
        healthRepo.dispose();
        medRepo.dispose();
        socket.dispose();
      },
    );
  });
}
