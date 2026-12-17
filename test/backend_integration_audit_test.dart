import 'dart:convert';
import 'dart:typed_data';

import 'package:elderlyassistant/app/app.dart';
import 'package:elderlyassistant/app/di/rafiq_app_providers.dart';
import 'package:elderlyassistant/core/error/app_failure.dart';
import 'package:elderlyassistant/core/network/rafiq_api_client.dart';
import 'package:elderlyassistant/core/realtime/socket_service.dart';
import 'package:elderlyassistant/core/services/location_service.dart';
import 'package:elderlyassistant/core/services/push_device_service.dart';
import 'package:elderlyassistant/core/services/secure_token_storage.dart';
import 'package:elderlyassistant/core/services/voice_audio_service.dart';
import 'package:elderlyassistant/core/theme/app_theme.dart';
import 'package:elderlyassistant/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:elderlyassistant/features/auth/domain/entities/auth_session.dart';
import 'package:elderlyassistant/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:elderlyassistant/features/emergency/data/repositories/emergency_repository_impl.dart';
import 'package:elderlyassistant/features/emergency/presentation/bloc/emergency_bloc.dart';
import 'package:elderlyassistant/features/emergency/presentation/screens/sos_cancelled_screen.dart';
import 'package:elderlyassistant/features/family/data/repositories/family_repository_impl.dart';
import 'package:elderlyassistant/features/family/domain/entities/family_portal_models.dart';
import 'package:elderlyassistant/features/family/domain/entities/linked_elder_entity.dart';
import 'package:elderlyassistant/features/family/presentation/cubit/family_cubits.dart';
import 'package:elderlyassistant/features/family/presentation/screens/edit_senior_medical_card_screen.dart';
import 'package:elderlyassistant/features/family/presentation/screens/family_add_edit_visit_screen.dart';
import 'package:elderlyassistant/features/family/presentation/screens/family_add_reminder_screen.dart';
import 'package:elderlyassistant/features/family/presentation/screens/family_incoming_sos_screen.dart';
import 'package:elderlyassistant/features/family/presentation/screens/family_overview_screen.dart';
import 'package:elderlyassistant/features/family/presentation/screens/family_portal_header.dart';
import 'package:elderlyassistant/features/family/presentation/screens/family_reminders_screen.dart';
import 'package:elderlyassistant/features/family/presentation/screens/family_saved_hospitals_screen.dart';
import 'package:elderlyassistant/features/family/presentation/screens/family_shell_screen.dart';
import 'package:elderlyassistant/features/family/presentation/screens/safe_location_screen.dart';
import 'package:elderlyassistant/features/healthcare/data/repositories/healthcare_repository_impl.dart';
import 'package:elderlyassistant/features/healthcare/domain/entities/hospital_entity.dart';
import 'package:elderlyassistant/features/healthcare/domain/repositories/healthcare_repository.dart';
import 'package:elderlyassistant/features/medications/data/repositories/medication_repository_impl.dart';
import 'package:elderlyassistant/features/medications/domain/entities/reminder_entity.dart';
import 'package:elderlyassistant/features/medications/presentation/cubit/medications_cubit.dart';
import 'package:elderlyassistant/features/voice_assistant/presentation/bloc/voice_assistant_bloc.dart';
import 'package:elderlyassistant/features/way_home/presentation/cubit/way_home_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

final RegExp _uuidV4Regex = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);

const String _testBaseUrl = 'https://api.rafiq.test';
const String _testElderUuid = '550e8400-e29b-41d4-a716-446655440000';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Phase A — JWT, 401 Refresh, UUIDv4 Idempotency-Key & JSON Arrays', () {
    test(
      '401 triggers single POST /api/auth/refresh and retries mutation with identical UUIDv4 Idempotency-Key',
      () async {
        String accessToken = 'expired_jwt_1';
        String refreshToken = 'refresh_jwt_1';
        int refreshCalls = 0;
        final observedKeys = <String>[];
        final observedAuth = <String?>[];

        final mockClient = MockClient((request) async {
          if (request.url.path == '/api/auth/refresh') {
            refreshCalls++;
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            expect(body['refresh_token'], equals('refresh_jwt_1'));
            return http.Response(
              jsonEncode({
                'access_token': 'fresh_jwt_2',
                'refresh_token': 'refresh_jwt_2',
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/api/reminders' &&
              request.method == 'POST') {
            observedAuth.add(request.headers['Authorization']);
            observedKeys.add(request.headers['Idempotency-Key'] ?? '');
            if (request.headers['Authorization'] == 'Bearer expired_jwt_1') {
              return http.Response(
                jsonEncode({'code': 'UNAUTHORIZED', 'message_en': 'Expired'}),
                401,
              );
            }
            return http.Response(
              jsonEncode({'reminder_id': 'rem_server_99'}),
              201,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('{}', 404);
        });

        final api = RafiqApiClient(
          apiBaseUrl: _testBaseUrl,
          client: mockClient,
        );
        api.bindAuthCallbacks(
          authTokenProvider: () => accessToken,
          refreshTokenProvider: () => refreshToken,
          onTokensRefreshed: (newAccess, newRefresh) async {
            accessToken = newAccess;
            if (newRefresh != null) refreshToken = newRefresh;
          },
        );

        final res = await api.createReminderWithPayloadRemote({
          'elder_id': _testElderUuid,
          'title': 'جلوكوفاج',
          'time_of_day': '08:00',
          'timezone': 'Africa/Cairo',
        });

        expect(res, isA<Success<Map<String, dynamic>>>());
        expect(refreshCalls, equals(1));
        expect(
          observedAuth,
          equals(['Bearer expired_jwt_1', 'Bearer fresh_jwt_2']),
        );
        expect(observedKeys.length, equals(2));
        expect(_uuidV4Regex.hasMatch(observedKeys[0]), isTrue);
        expect(
          observedKeys[0],
          equals(observedKeys[1]),
          reason:
              'Retry after 401 refresh MUST preserve exact UUIDv4 Idempotency-Key',
        );
        expect(accessToken, equals('fresh_jwt_2'));
        expect(refreshToken, equals('refresh_jwt_2'));
        api.dispose();
      },
    );

    test(
      'NEGATIVE: failed refresh triggers onSessionExpired once and does not loop',
      () async {
        int refreshCalls = 0;
        bool expiredCalled = false;

        final mockClient = MockClient((request) async {
          if (request.url.path == '/api/auth/refresh') {
            refreshCalls++;
            return http.Response(
              jsonEncode({'code': 'INVALID_REFRESH', 'message_en': 'Revoked'}),
              401,
            );
          }
          return http.Response(
            jsonEncode({'code': 'UNAUTHORIZED', 'message_en': 'Invalid token'}),
            401,
          );
        });

        final api = RafiqApiClient(
          apiBaseUrl: _testBaseUrl,
          client: mockClient,
        );
        api.bindAuthCallbacks(
          authTokenProvider: () => 'bad_token',
          refreshTokenProvider: () => 'revoked_refresh',
          onSessionExpired: () async => expiredCalled = true,
        );

        final res = await api.fetchReminders(elderId: _testElderUuid);
        expect(res, isA<Failure<Map<String, dynamic>>>());
        expect(refreshCalls, equals(1));
        expect(expiredCalled, isTrue);
        api.dispose();
      },
    );

    test(
      'decodes top-level JSON array [...] responses and extracts error code envelopes',
      () async {
        final mockClient = MockClient((request) async {
          if (request.url.path == '/api/family/elders') {
            return http.Response(
              jsonEncode([
                {'elder_id': _testElderUuid, 'name': 'الحاجة نادية'},
              ]),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          if (request.url.path.contains('/emergency-contacts/')) {
            return http.Response(
              jsonEncode({
                'code': 'LAST_EMERGENCY_CONTACT',
                'message_ar': 'لا يمكن حذف آخر جهة اتصال للطوارئ',
                'message_en': 'Cannot delete the last emergency contact',
              }),
              409,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          return http.Response('{}', 404);
        });

        final api = RafiqApiClient(
          apiBaseUrl: _testBaseUrl,
          client: mockClient,
        );
        final listRes = await api.fetchLinkedElders();
        expect(listRes, isA<Success<Map<String, dynamic>>>());
        final items = (listRes as Success<Map<String, dynamic>>).data['items'];
        expect(items, isA<List>());
        expect((items as List).length, equals(1));

        final errRes = await api.deleteEmergencyContactRemote(
          elderId: _testElderUuid,
          contactId: 'c1',
          isArabic: true,
        );
        expect(errRes, isA<Failure<bool>>());
        final failure = (errRes as Failure<bool>).failure;
        expect(failure, isA<ServerFailure>());
        expect((failure as ServerFailure).code, equals('LAST_EMERGENCY_CONTACT'));
        expect(failure.statusCode, equals(409));
        expect(failure.message, contains('آخر جهة اتصال'));
        api.dispose();
      },
    );
  });

  group('Phase A — Live Auth Lifecycle, Role Parity & Ordered Logout', () {
    test(
      'register -> verify-otp (purpose=register) holds auth until onboarding finishes; login parses caregiver/family; ordered logout sends JWT before clearing',
      () async {
        final callOrder = <String>[];
        String? logoutAuthHeader;

        final mockClient = MockClient((request) async {
          callOrder.add('${request.method} ${request.url.path}');
          final body = request.body.isNotEmpty
              ? jsonDecode(request.body) as Map<String, dynamic>
              : <String, dynamic>{};

          if (request.url.path == '/api/auth/register') {
            return http.Response(
              jsonEncode({'user_id': _testElderUuid, 'otp_sent': true}),
              201,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/api/auth/verify-otp') {
            expect(body['purpose'], equals('register'));
            return http.Response(
              jsonEncode({
                'access_token': 'jwt_elder_1',
                'refresh_token': 'ref_elder_1',
                'pairing_code': '742918',
                'user': {
                  'user_id': _testElderUuid,
                  'name': 'نادية سعيد',
                  'phone': '+201001234567',
                  'role': 'elder',
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/api/auth/login') {
            return http.Response(
              jsonEncode({
                'access_token': 'jwt_fam_1',
                'refresh_token': 'ref_fam_1',
                'user': {
                  'user_id': 'caregiver-uuid-1',
                  'name': 'فاطمة حسن',
                  'phone': '+201009999999',
                  'role': 'caregiver',
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/api/devices' && request.method == 'POST') {
            return http.Response(
              jsonEncode({'device_id': 'dev_abc_123'}),
              201,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/api/devices/dev_abc_123' &&
              request.method == 'DELETE') {
            return http.Response(jsonEncode({'ok': true}), 200);
          }
          if (request.url.path == '/api/auth/logout') {
            logoutAuthHeader = request.headers['Authorization'];
            return http.Response(jsonEncode({'ok': true}), 200);
          }
          return http.Response('{}', 404);
        });

        final api = RafiqApiClient(
          apiBaseUrl: _testBaseUrl,
          client: mockClient,
        );
        final tokenStorage = SecureTokenStorage();
        final pushService = PushDeviceService(
          apiClient: api,
          tokenStorage: tokenStorage,
        );
        final repo = AuthRepositoryImpl(tokenStorage: tokenStorage);
        bool resetCallbackFired = false;

        final authCubit = AuthCubit(
          repository: repo,
          apiClient: api,
          pushDeviceService: pushService,
          onSessionCleared: () async {
            callOrder.add('RESET_REPOS');
            resetCallbackFired = true;
          },
        );
        api.bindAuthCallbacks(
          authTokenProvider: () => authCubit.state.authToken,
          refreshTokenProvider: () => authCubit.state.refreshToken,
        );

        // 1. Register + Verify OTP should NOT prematurely set isAuthenticated: true
        await authCubit.register(
          name: 'نادية سعيد',
          phone: '01001234567',
          password: 'Password123',
          role: UserRole.elder,
        );
        final verified = await authCubit.verifyCode(
          '123456',
          isPasswordReset: false,
        );
        expect(verified, isTrue);
        expect(authCubit.state.authToken, equals('jwt_elder_1'));
        expect(authCubit.state.pairingCode, equals('742918'));
        expect(
          authCubit.state.isAuthenticated,
          isFalse,
          reason: 'Must wait for PermissionsPrivacy/Onboarding completion',
        );

        authCubit.completeOnboardingAuthentication();
        expect(authCubit.state.isAuthenticated, isTrue);

        // 2. Login with backend role='caregiver' parses cleanly to UserRole.family
        final loginOk = await authCubit.loginWithPhone(
          phone: '01009999999',
          password: 'Password123',
        );
        expect(loginOk, isTrue);
        expect(authCubit.state.role, equals(UserRole.family));
        expect(authCubit.state.isAuthenticated, isTrue);

        // Register a push device so logout must unregister it
        await pushService.registerIfAvailable(explicitToken: 'fcm_token_xyz');

        // 3. Ordered logout: API logout with JWT -> unregister device -> reset repos -> clear
        callOrder.clear();
        await authCubit.logout();
        expect(logoutAuthHeader, equals('Bearer jwt_fam_1'));
        expect(resetCallbackFired, isTrue);
        expect(authCubit.state.isAuthenticated, isFalse);
        expect(authCubit.state.authToken, isNull);
        expect(
          callOrder.indexOf('POST /api/auth/logout'),
          lessThan(callOrder.indexOf('DELETE /api/devices/dev_abc_123')),
        );
        expect(
          callOrder.indexOf('DELETE /api/devices/dev_abc_123'),
          lessThan(callOrder.indexOf('RESET_REPOS')),
        );

        await authCubit.close();
        api.dispose();
      },
    );
  });

  group(
    'Phase A & B — Live Hydration, Server-ID Reconciliation, Offline Cache & Socket Non-Looping',
    () {
      test(
        'MedicationRepositoryImpl reconciles server reminder_id, caches offline for Airplane Mode, and applies socket events without echo loops',
        () async {
          int outboundWrites = 0;
          final mockClient = MockClient((request) async {
            if (request.url.path == '/api/reminders' &&
                request.method == 'POST') {
              outboundWrites++;
              final body = jsonDecode(request.body) as Map<String, dynamic>;
              expect(body['time_of_day'], equals('13:30'));
              expect(body['timezone'], equals('Africa/Cairo'));
              expect(
                _uuidV4Regex.hasMatch(request.headers['Idempotency-Key'] ?? ''),
                isTrue,
              );
              return http.Response(
                jsonEncode({'reminder_id': 'rem_srv_555'}),
                201,
                headers: {'content-type': 'application/json'},
              );
            }
            if (request.url.path.startsWith('/api/reminders/') &&
                request.method == 'DELETE') {
              outboundWrites++;
              return http.Response(jsonEncode({'ok': true}), 200);
            }
            return http.Response('{}', 200);
          });

          final prefs = await SharedPreferences.getInstance();
          final socket = SocketService();
          final api = RafiqApiClient(
            apiBaseUrl: _testBaseUrl,
            client: mockClient,
          );
          final repo = MedicationRepositoryImpl(
            socketService: socket,
            apiClient: api,
            preferences: prefs,
            useDemoSeed: false,
          );

          // Live mode must start empty (no fake demo seed)
          expect(repo.currentReminders, isEmpty);

          repo.addReminder(
            ReminderEntity(
              reminderId: 'rem_local_tmp_1',
              elderId: _testElderUuid,
              elderName: 'نادية',
              type: ReminderType.medication,
              title: 'أوميبرازول',
              scheduledTime: DateTime(2026, 5, 1, 13, 30),
              timeLabelAr: '1:30 م',
              timeLabelEn: '1:30 PM',
              repeatPattern: 'يومياً',
              status: ReminderStatus.pending,
            ),
          );
          await Future<void>.delayed(const Duration(milliseconds: 30));

          // Server ID reconciled cleanly
          expect(repo.currentReminders.length, equals(1));
          expect(repo.currentReminders.first.reminderId, equals('rem_srv_555'));
          expect(outboundWrites, equals(1));

          // Offline cache retained for Airplane Mode
          final freshOfflineRepo = MedicationRepositoryImpl(
            preferences: prefs,
            useDemoSeed: false,
          );
          expect(freshOfflineRepo.currentReminders.length, equals(1));
          expect(
            freshOfflineRepo.currentReminders.first.title,
            equals('أوميبرازول'),
          );
          freshOfflineRepo.dispose();

          // Socket.io remote events MUST NOT echo HTTP writes back to server
          socket.simulateIncomingEvent('reminder_synced', {
            'reminder_id': 'rem_srv_555',
            'elder_id': _testElderUuid,
            'elder_name': 'نادية',
            'type': 'medication',
            'title': 'أوميبرازول 20 ملغ',
            'time_of_day': '14:00',
            'status': 'pending',
          });
          socket.simulateIncomingEvent('reminder_removed', {
            'reminder_id': 'rem_srv_555',
            'elder_id': _testElderUuid,
          });
          await Future<void>.delayed(const Duration(milliseconds: 20));
          expect(repo.currentReminders, isEmpty);
          expect(
            outboundWrites,
            equals(1),
            reason: 'Socket events must not cause outbound HTTP echo loops',
          );

          repo.dispose();
          socket.dispose();
          api.dispose();
        },
      );

      test(
        'HealthcareRepositoryImpl parses {upcoming, past} visits, reconciles IDs, and refetches GET /api/hospitals/saved on saved_hospitals_synced',
        () async {
          int savedHospitalsGets = 0;
          final mockClient = MockClient((request) async {
            if (request.url.path == '/api/hospitals/saved' &&
                request.method == 'GET') {
              savedHospitalsGets++;
              return http.Response(
                jsonEncode({
                  'items': [
                    {
                      'hospital_id': 'hosp_srv_1',
                      'elder_id': _testElderUuid,
                      'name': 'مستشفى العجمي التخصصي',
                      'specialty': 'القلب',
                      'address': 'البيطاش، الإسكندرية',
                      'phone': '+2034331111',
                      'lat': 31.095,
                      'lng': 29.761,
                    },
                  ],
                }),
                200,
                headers: {'content-type': 'application/json; charset=utf-8'},
              );
            }
            if (request.url.path == '/api/appointments' &&
                request.method == 'GET') {
              return http.Response(
                jsonEncode({
                  'upcoming': [
                    {
                      'appointment_id': 'apt_up_1',
                      'elder_id': _testElderUuid,
                      'doctor_name': 'د. كريم منصور',
                      'specialty': 'القلب',
                      'hospital_name': 'مستشفى العجمي التخصصي',
                      'appointment_at': '2026-12-20T10:30:00Z',
                      'status': 'upcoming',
                    },
                  ],
                  'past': [
                    {
                      'appointment_id': 'apt_past_1',
                      'elder_id': _testElderUuid,
                      'doctor_name': 'د. سلوى حسن',
                      'specialty': 'الباطنة',
                      'hospital_name': 'مركز النور',
                      'appointment_at': '2026-10-01T09:00:00Z',
                      'status': 'past',
                    },
                  ],
                }),
                200,
                headers: {'content-type': 'application/json; charset=utf-8'},
              );
            }
            if (request.url.path == '/api/hospitals' &&
                request.method == 'POST') {
              return http.Response(
                jsonEncode({'hospital_id': 'hosp_srv_created'}),
                201,
                headers: {'content-type': 'application/json'},
              );
            }
            return http.Response('{}', 200);
          });

          final socket = SocketService();
          final api = RafiqApiClient(
            apiBaseUrl: _testBaseUrl,
            client: mockClient,
          );
          final repo = HealthcareRepositoryImpl(
            socketService: socket,
            apiClient: api,
            useDemoSeed: false,
          );

          await repo.hydrateVisits(elderId: _testElderUuid);
          expect(repo.currentVisits.length, equals(2));
          expect(
            repo.currentVisits.any((v) => v.appointmentId == 'apt_up_1'),
            isTrue,
          );
          expect(
            repo.currentVisits.any((v) => v.appointmentId == 'apt_past_1'),
            isTrue,
          );

          // Server ID reconciliation on hospital add
          repo.addHospital(
            const HospitalEntity(
              providerId: 'local_hosp_1',
              elderId: _testElderUuid,
              name: 'مركز جديد',
              type: 'الباطنة',
              address: 'الإسكندرية',
              distanceKm: 1.2,
              estimatedMinutes: 5,
              latitude: 31.09,
              longitude: 29.76,
            ),
          );
          await Future<void>.delayed(const Duration(milliseconds: 30));
          expect(
            repo.allHospitals.any((h) => h.providerId == 'hosp_srv_created'),
            isTrue,
          );

          // Live saved_hospitals_synced signal with {elder_id} triggers GET refetch
          socket.simulateIncomingEvent('saved_hospitals_synced', {
            'elder_id': _testElderUuid,
          });
          await Future<void>.delayed(const Duration(milliseconds: 30));
          expect(savedHospitalsGets, greaterThanOrEqualTo(1));
          expect(
            repo.allHospitals.any((h) => h.providerId == 'hosp_srv_1'),
            isTrue,
          );

          repo.dispose();
          socket.dispose();
          api.dispose();
        },
      );

      test(
        'FamilyRepositoryImpl handles PUT medical-card 503 stub gracefully, reverts DELETE contact on 409, and guards empty maps',
        () async {
          final mockClient = MockClient((request) async {
            if (request.url.path.endsWith('/medical-card') &&
                request.method == 'PUT') {
              return http.Response(
                jsonEncode({
                  'code': 'NOT_IMPLEMENTED',
                  'message_en': 'Medical card update stub (PR #5)',
                }),
                503,
                headers: {'content-type': 'application/json'},
              );
            }
            if (request.url.path.contains('/emergency-contacts/') &&
                request.method == 'DELETE') {
              return http.Response(
                jsonEncode({
                  'code': 'LAST_EMERGENCY_CONTACT',
                  'message_ar': 'لا يمكن حذف آخر جهة اتصال للطوارئ',
                }),
                409,
                headers: {'content-type': 'application/json; charset=utf-8'},
              );
            }
            if (request.url.path == '/api/support-reports' &&
                request.method == 'POST') {
              return http.Response(
                jsonEncode({'message_en': 'Server overloaded'}),
                500,
                headers: {'content-type': 'application/json'},
              );
            }
            return http.Response('{}', 200);
          });

          final api = RafiqApiClient(
            apiBaseUrl: _testBaseUrl,
            client: mockClient,
          );
          final repo = FamilyRepositoryImpl(
            apiClient: api,
            useDemoSeed: false,
          );
          final syncErrors = <String>[];
          final sub = repo.watchSyncErrors().listen(syncErrors.add);

          // Guard empty maps (must not throw StateError)
          final emptyProfile = repo.getMedicalProfile(_testElderUuid);
          expect(emptyProfile.elderId, equals(_testElderUuid));
          final emptyZone = repo.getSafeZone(_testElderUuid);
          expect(emptyZone.elderId, equals(_testElderUuid));

          // 503 medical-card stub must keep local cache intact without crashing
          repo.updateMedicalProfile(emptyProfile.copyWith(bloodType: 'AB-'));
          await Future<void>.delayed(const Duration(milliseconds: 30));
          expect(
            repo.getMedicalProfile(_testElderUuid).bloodType,
            equals('AB-'),
          );
          expect(syncErrors, isNotEmpty);

          // 409 delete contact: 1) single contact blocked with bilingual error;
          // 2) second contact deleted -> server 409 rolls back & surfaces error
          syncErrors.clear();
          repo.addContact(
            name: 'فاطمة',
            relation: 'الابنة',
            phone: '+201001111111',
          );
          await Future<void>.delayed(const Duration(milliseconds: 20));
          final firstContactId = repo.currentContacts.first.contactId;
          expect(repo.deleteContact(firstContactId), isFalse);
          expect(syncErrors.join(' '), contains('آخر جهة اتصال'));

          // Add second contact so client sends HTTP DELETE, then verify 409 rollback
          syncErrors.clear();
          repo.addContact(
            name: 'طارق',
            relation: 'الابن',
            phone: '+201002222222',
          );
          await Future<void>.delayed(const Duration(milliseconds: 20));
          final secondContactId = repo.currentContacts.last.contactId;
          repo.deleteContact(secondContactId);
          await Future<void>.delayed(const Duration(milliseconds: 30));
          expect(
            repo.currentContacts.any((c) => c.contactId == secondContactId),
            isTrue,
            reason: 'HTTP 409 must restore deleted contact',
          );
          expect(syncErrors.join(' '), contains('آخر جهة اتصال'));

          // Live support report HTTP 500 must throw real ServerFailure instead of faking success
          await expectLater(
            () => repo.submitSupportReport(
              category: SupportReportCategory.alerts,
              description: 'Test failure path',
            ),
            throwsA(isA<ServerFailure>()),
          );

          await sub.cancel();
          repo.dispose();
          api.dispose();
        },
      );

      test(
        'EmergencyRepositoryImpl applies remote socket ack/cancel without HTTP echo loops & EmergencyBloc enforces 15s countdown + wasDispatchedBeforeCancel',
        () async {
          int patchCalls = 0;
          int locationLogs = 0;
          final mockClient = MockClient((request) async {
            if (request.url.path == '/api/locations/log') {
              locationLogs++;
              return http.Response(jsonEncode({'ok': true}), 201);
            }
            if (request.url.path == '/api/emergency/trigger') {
              return http.Response(
                jsonEncode({'event_id': 'sos_srv_777'}),
                201,
                headers: {'content-type': 'application/json'},
              );
            }
            if (request.url.path.startsWith('/api/emergency/') &&
                request.method == 'PATCH') {
              patchCalls++;
              return http.Response(jsonEncode({'ok': true}), 200);
            }
            return http.Response('{}', 200);
          });

          final socket = SocketService();
          final api = RafiqApiClient(
            apiBaseUrl: _testBaseUrl,
            client: mockClient,
          );
          final emgRepo = EmergencyRepositoryImpl(
            socketService: socket,
            apiClient: api,
            useDemoSeed: false,
          );
          final famRepo = FamilyRepositoryImpl();

          // Live mode never seeds a fake active SOS
          expect(emgRepo.currentAlerts, isEmpty);

          final bloc = EmergencyBloc(
            repository: emgRepo,
            familyRepository: famRepo,
            apiClient: api,
            locationService: LocationService(
              positionProvider: () async => const GeoPoint(31.095, 29.761),
            ),
          );

          bloc.add(const EmergencySessionStarted(elderId: _testElderUuid));
          await Future<void>.delayed(Duration.zero);
          expect(bloc.state.countdownSeconds, equals(15));

          bloc.add(const EmergencyDispatchedImmediately());
          await Future<void>.delayed(const Duration(milliseconds: 40));
          expect(bloc.state.isDispatched, isTrue);
          expect(bloc.state.eventId, equals('sos_srv_777'));
          expect(locationLogs, equals(1));

          // Remote socket acknowledgement MUST NOT echo PATCH back
          socket.simulateIncomingEvent('emergency_acknowledged', {
            'event_id': 'sos_srv_777',
            'responder_name': 'فاطمة',
            'timestamp': DateTime.now().toIso8601String(),
          });
          await Future<void>.delayed(const Duration(milliseconds: 20));
          expect(patchCalls, equals(0));
          expect(bloc.state.connectedContactName, equals('فاطمة'));

          // Cancelling after dispatch sets wasDispatchedBeforeCancel == true
          bloc.add(const EmergencyCancelled());
          await Future<void>.delayed(const Duration(milliseconds: 30));
          expect(bloc.state.isCancelled, isTrue);
          expect(bloc.state.wasDispatchedBeforeCancel, isTrue);
          expect(patchCalls, equals(1));

          await bloc.close();
          emgRepo.dispose();
          famRepo.dispose();
          socket.dispose();
          api.dispose();
        },
      );
    },
  );

  group(
    'Phase C — Voice Assistant No Double-Execution, 503 SOS Fallback, WAV Header & WayHome Route',
    () {
      test(
        'VoiceAssistantBloc does NOT double-execute LOG_DOSE in live mode, handles pending confirmation, and triggers local SOS fallback on 503',
        () async {
          int reminderPostCount = 0;
          int logDosePostCount = 0;
          int voiceInteractCalls = 0;

          final mockClient = MockClient((request) async {
            if (request.url.path == '/api/reminders' &&
                request.method == 'POST') {
              reminderPostCount++;
              return http.Response(jsonEncode({'reminder_id': 'dup'}), 201);
            }
            if (request.url.path.endsWith('/log-dose')) {
              logDosePostCount++;
              return http.Response(jsonEncode({'ok': true}), 200);
            }
            if (request.url.path == '/api/voice/interact') {
              voiceInteractCalls++;
              final body = jsonDecode(request.body) as Map<String, dynamic>;
              final text = (body['transcript'] ?? body['text'] ?? '').toString();
              if (text.contains('أخدت')) {
                return http.Response(
                  jsonEncode({
                    'session_id': 'sess_live_1',
                    'intent': 'LOG_DOSE',
                    'status': 'executed',
                    'reply_text': 'تم تسجيل جرعة الجلوكوفاج بنجاح',
                    'result': {'reminder_id': 'rem_metformin_noon'},
                  }),
                  200,
                  headers: {'content-type': 'application/json; charset=utf-8'},
                );
              }
              if (text.contains('ذكرني')) {
                return http.Response(
                  jsonEncode({
                    'session_id': 'sess_live_1',
                    'intent': 'CREATE_REMINDER',
                    'status': 'pending',
                    'needs_confirmation': true,
                    'reply_text': 'أؤكد إضافة تذكير جديد الساعة 9؟',
                  }),
                  200,
                  headers: {'content-type': 'application/json; charset=utf-8'},
                );
              }
              // Simulate 503 AI_UNAVAILABLE for emergency phrase
              return http.Response(
                jsonEncode({
                  'code': 'AI_UNAVAILABLE',
                  'message_ar': 'المساعد الصوتي غير متاح مؤقتاً',
                }),
                503,
                headers: {'content-type': 'application/json; charset=utf-8'},
              );
            }
            return http.Response('{}', 404);
          });

          final api = RafiqApiClient(
            apiBaseUrl: _testBaseUrl,
            client: mockClient,
          );
          final medRepo = MedicationRepositoryImpl(
            apiClient: api,
            useDemoSeed: true,
          );
          final healthRepo = HealthcareRepositoryImpl();
          final famRepo = FamilyRepositoryImpl();

          final bloc = VoiceAssistantBloc(
            apiClient: api,
            medicationRepository: medRepo,
            healthcareRepository: healthRepo,
            familyRepository: famRepo,
          );

          // 1. Live LOG_DOSE reconciles locally WITHOUT echoing HTTP POST /log-dose
          bloc.add(
            const VoiceCommandSubmitted(
              'أخدت دواء السكر',
              userId: _testElderUuid,
              firstName: 'نادية',
            ),
          );
          await bloc.stream.firstWhere(
            (s) => s.status == VoiceAssistantStatus.idle,
          );
          expect(voiceInteractCalls, equals(1));
          expect(logDosePostCount, equals(0));
          expect(
            medRepo.currentReminders
                .firstWhere((r) => r.reminderId == 'rem_metformin_noon')
                .isCompleted,
            isTrue,
          );

          // 2. Live needs_confirmation (pending) MUST NOT create a reminder
          final countBefore = medRepo.currentReminders.length;
          bloc.add(
            const VoiceCommandSubmitted(
              'ذكرني بدواء الضغط الساعة 9',
              userId: _testElderUuid,
              firstName: 'نادية',
            ),
          );
          await bloc.stream.firstWhere(
            (s) => s.status == VoiceAssistantStatus.idle,
          );
          expect(medRepo.currentReminders.length, equals(countBefore));
          expect(reminderPostCount, equals(0));

          // 3. NEGATIVE: 503 AI_UNAVAILABLE + emergency keyword MUST trigger local SOS fallback
          bloc.add(
            const VoiceCommandSubmitted(
              'صدري بيوجعني ومش قادر أتنفس',
              userId: _testElderUuid,
              firstName: 'نادية',
            ),
          );
          await bloc.stream.firstWhere(
            (s) => s.navigationEffect == VoiceNavigationEffect.openEmergency,
          );
          expect(
            bloc.state.navigationEffect,
            equals(VoiceNavigationEffect.openEmergency),
          );

          await bloc.close();
          medRepo.dispose();
          healthRepo.dispose();
          famRepo.dispose();
          api.dispose();
        },
      );

      test(
        'VoiceAudioService builds valid 44-byte RIFF/WAVE PCM16 16kHz mono header & RafiqApiClient uploads multipart audio_file + meta',
        () async {
          final pcm = Uint8List.fromList(List<int>.filled(320, 0x12));
          final wav = VoiceAudioService.buildWavPcm16Mono16k(pcm);
          expect(wav.length, equals(44 + 320));
          expect(ascii.decode(wav.sublist(0, 4)), equals('RIFF'));
          expect(ascii.decode(wav.sublist(8, 12)), equals('WAVE'));
          expect(ascii.decode(wav.sublist(12, 16)), equals('fmt '));
          expect(ascii.decode(wav.sublist(36, 40)), equals('data'));

          String? capturedContentType;
          String? capturedIdempKey;
          final mockClient = MockClient((request) async {
            capturedContentType = request.headers['content-type'];
            capturedIdempKey = request.headers['Idempotency-Key'];
            return http.Response(
              jsonEncode({
                'session_id': 'sess_audio_1',
                'transcript': 'ميعاد دواء السكر امتى',
                'intent': 'QUERY_REMINDER',
                'status': 'executed',
                'reply_text': 'دواء السكر الساعة 1:30 ظهراً',
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          });

          final api = RafiqApiClient(
            apiBaseUrl: _testBaseUrl,
            client: mockClient,
          );
          final res = await api.processVoiceAudioInteraction(
            wavBytes: wav,
            userId: _testElderUuid,
            voicePersona: 'warm',
            speechRate: 1.0,
            elderContext: {'first_name': 'نادية'},
          );

          expect(res, isA<Success<AiVoiceApiResponse>>());
          expect(capturedContentType, contains('multipart/form-data'));
          expect(_uuidV4Regex.hasMatch(capturedIdempKey ?? ''), isTrue);
          expect(
            (res as Success<AiVoiceApiResponse>).data.transcript,
            equals('ميعاد دواء السكر امتى'),
          );
          api.dispose();
        },
      );

      test(
        'WayHomeCubit.loadLiveRoute calls POST /api/locations/log and GET /api/way-home/route',
        () async {
          final calledPaths = <String>[];
          final mockClient = MockClient((request) async {
            calledPaths.add('${request.method} ${request.url.path}');
            if (request.url.path == '/api/locations/log') {
              return http.Response(jsonEncode({'ok': true}), 201);
            }
            if (request.url.path == '/api/way-home/route') {
              return http.Response(
                jsonEncode({
                  'distance_meters': 450,
                  'eta_minutes': 6,
                  'steps': [
                    {
                      'instruction_ar': 'امشِ للأمام 200 متر',
                      'instruction_en': 'Walk straight 200m',
                      'distance_meters': 200,
                      'minutes_remaining': 6,
                    },
                    {
                      'instruction_ar': 'لف يمين عند الصيدلية',
                      'instruction_en': 'Turn right at pharmacy',
                      'distance_meters': 250,
                      'minutes_remaining': 3,
                    },
                  ],
                }),
                200,
                headers: {'content-type': 'application/json; charset=utf-8'},
              );
            }
            return http.Response('{}', 404);
          });

          final api = RafiqApiClient(
            apiBaseUrl: _testBaseUrl,
            client: mockClient,
          );
          final cubit = WayHomeCubit(
            apiClient: api,
            locationService: LocationService(
              positionProvider: () async => const GeoPoint(31.091, 29.757),
            ),
          );

          await cubit.loadLiveRoute(elderId: _testElderUuid);
          expect(calledPaths, contains('POST /api/locations/log'));
          expect(calledPaths, contains('GET /api/way-home/route'));
          expect(
            cubit.state.activeSteps.first.instructionAr,
            equals('امشِ للأمام 200 متر'),
          );

          await cubit.close();
          api.dispose();
        },
      );
    },
  );

  group(
    'Phase B — Crash Guards, Clinical Blood Types, Arabic Ligatures & Navigation Parity',
    () {
      test(
        'AppTheme strictly locks Arabic letterSpacing to 0.0 even when user increases spacing',
        () {
          final arabicTheme = AppTheme.themeFor(
            brightness: Brightness.light,
            highContrast: false,
            letterSpacing: 1.5,
            isArabic: true,
          );
          expect(arabicTheme.textTheme.bodyLarge?.letterSpacing, equals(0.0));
          expect(
            arabicTheme.textTheme.headlineMedium?.letterSpacing,
            equals(0.0),
          );
          expect(arabicTheme.textTheme.titleMedium?.letterSpacing, equals(0.0));
        },
      );

      test(
        'LinkedEldersState never throws StateError when elders list is empty',
        () {
          const empty = LinkedEldersState(
            selectedElderId: '',
            elders: <LinkedElderEntity>[],
          );
          expect(empty.hasElders, isFalse);
          expect(empty.activeElderOrNull, isNull);
          expect(() => empty.activeElder, returnsNormally);
        },
      );

      testWidgets(
        'FamilyOverviewScreen renders clean empty-state prompt when no elders are linked',
        (tester) async {
          final emptyFamRepo = FamilyRepositoryImpl(useDemoSeed: false);
          await tester.pumpWidget(
            RafiqAppProviders(
              familyRepository: emptyFamRepo,
              child: MyApp(
                homeOverride: FamilyOverviewScreen(onSwitchTab: (_) {}),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byType(FamilyOverviewScreen), findsOneWidget);
          expect(
            find.textContaining('لا يوجد حساب كبير سن مرتبط بعد'),
            findsOneWidget,
          );

          await tester.pumpWidget(const SizedBox.shrink());
          emptyFamRepo.dispose();
        },
      );

      testWidgets(
        'FamilyAddEditVisitScreen & FamilySavedHospitalsScreen handle empty hospitals cleanly and SavedHospitals uses FamilyPortalHeader',
        (tester) async {
          await tester.pumpWidget(
            const RafiqAppProviders(
              child: MyApp(homeOverride: FamilySavedHospitalsScreen()),
            ),
          );
          await tester.pumpAndSettle();

          final healthRepo =
              RepositoryProvider.of<HealthcareRepository>(
                    tester.element(find.byType(FamilySavedHospitalsScreen)),
                  )
                  as HealthcareRepositoryImpl;
          healthRepo.resetForLogout();
          await tester.pumpAndSettle();
          expect(find.byType(FamilyPortalHeader), findsOneWidget);

          await tester.pumpWidget(
            const RafiqAppProviders(
              child: MyApp(homeOverride: FamilyAddEditVisitScreen()),
            ),
          );
          await tester.pumpAndSettle();
          final healthRepo2 =
              RepositoryProvider.of<HealthcareRepository>(
                    tester.element(find.byType(FamilyAddEditVisitScreen)),
                  )
                  as HealthcareRepositoryImpl;
          healthRepo2.resetForLogout();
          await tester.pumpAndSettle();
          expect(find.byType(FamilyAddEditVisitScreen), findsOneWidget);
        },
      );

      testWidgets(
        'EditSeniorMedicalCardScreen includes B- and AB- blood types without silently overwriting to O+',
        (tester) async {
          const seedProfile = SeniorMedicalProfile(
            elderId: 'elder_nadia',
            bloodType: 'O+',
            allergies: ['البنسلين'],
            allergyItems: [AllergyItem(name: 'البنسلين')],
            chronicConditions: ['ضغط الدم'],
            doctors: [],
            emergencyNotes: '',
            updatedAtAr: 'اليوم',
            updatedAtEn: 'Today',
          );

          await tester.pumpWidget(
            const RafiqAppProviders(
              child: MyApp(
                homeOverride: EditSeniorMedicalCardScreen(profile: seedProfile),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('B-'), findsOneWidget);
          expect(find.text('AB-'), findsOneWidget);

          await tester.ensureVisible(find.text('AB-'));
          await tester.tap(find.text('AB-'));
          await tester.pump();

          final cardCubit = BlocProvider.of<SeniorMedicalCardCubit>(
            tester.element(find.byType(EditSeniorMedicalCardScreen)),
          );
          await tester.ensureVisible(find.text('حفظ البطاقة الطبية'));
          await tester.tap(find.text('حفظ البطاقة الطبية'));
          await tester.pumpAndSettle();

          expect(cardCubit.profileFor('elder_nadia').bloodType, equals('AB-'));
        },
      );

      testWidgets(
        'FamilyShellScreen auto-pushes FamilyIncomingSosScreen on live Socket.io alert_triggered',
        (tester) async {
          await tester.pumpWidget(
            const RafiqAppProviders(
              child: MyApp(homeOverride: FamilyShellScreen()),
            ),
          );
          await tester.pump();

          final socket = RepositoryProvider.of<SocketService>(
            tester.element(find.byType(FamilyShellScreen)),
          );
          socket.simulateIncomingEvent('alert_triggered', {
            'event_id': 'sos_live_push_1',
            'elder_id': 'elder_nadia',
            'elder_name': 'الحاجة نادية سعيد',
            'alert_type': 'sos',
            'severity': 'critical',
            'lat': 31.095,
            'lng': 29.761,
            'address': 'العجمي، الإسكندرية',
            'timestamp': DateTime.now().toIso8601String(),
          });
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));

          expect(find.byType(FamilyIncomingSosScreen), findsOneWidget);

          // Dispose periodic escalation timer cleanly before exiting test.
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );

      testWidgets(
        'SafeLocationScreen edited by caregiver does NOT overwrite caregiver AuthCubit.homeAddress',
        (tester) async {
          await tester.pumpWidget(
            const RafiqAppProviders(
              child: MyApp(homeOverride: SafeLocationScreen()),
            ),
          );
          await tester.pumpAndSettle();

          final authCubit = BlocProvider.of<AuthCubit>(
            tester.element(find.byType(SafeLocationScreen)),
          );
          authCubit.switchActiveRole(UserRole.family);
          authCubit.updateProfile(
            name: 'فاطمة حسن',
            phone: '01001112222',
            homeAddress: 'عنوان فاطمة الشخصي',
          );
          await tester.pump();

          await tester.ensureVisible(find.text('تحديث عنوان المنزل'));
          await tester.tap(find.text('تحديث عنوان المنزل'));
          await tester.pumpAndSettle();

          await tester.enterText(
            find.descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(TextField),
            ),
            'عنوان الوالدة الجديد بالعجمي',
          );
          await tester.tap(find.text('حفظ التغييرات'));
          await tester.pumpAndSettle();

          expect(authCubit.state.homeAddress, equals('عنوان فاطمة الشخصي'));
          final zoneCubit = BlocProvider.of<SafeZoneCubit>(
            tester.element(find.byType(SafeLocationScreen)),
          );
          expect(
            zoneCubit.zoneFor('elder_nadia').homeAddress,
            equals('عنوان الوالدة الجديد بالعجمي'),
          );
        },
      );

      testWidgets(
        'FamilyAddReminderScreen supports capsule form and parses real scheduled time; FamilyRemindersScreen deletes reminder cleanly',
        (tester) async {
          await tester.pumpWidget(
            const RafiqAppProviders(
              child: MyApp(homeOverride: FamilyAddReminderScreen()),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('كبسولة'), findsOneWidget);
          await tester.ensureVisible(find.text('كبسولة'));
          await tester.tap(find.text('كبسولة'));
          await tester.pump();

          final fields = find.byType(TextField);
          await tester.enterText(fields.at(0), 'كالسيوم جديد');
          await tester.enterText(fields.at(2), '1:30 م');

          final medsCubit = BlocProvider.of<MedicationsCubit>(
            tester.element(find.byType(FamilyAddReminderScreen)),
          );
          await tester.ensureVisible(find.text('حفظ الدواء'));
          await tester.tap(find.text('حفظ الدواء'));
          await tester.pumpAndSettle();

          final created = medsCubit.state.firstWhere(
            (r) => r.title == 'كالسيوم جديد',
          );
          expect(created.dosageForm, equals('capsule'));
          expect(created.scheduledTime.hour, equals(13));
          expect(created.scheduledTime.minute, equals(30));

          // Now test caregiver delete on FamilyRemindersScreen
          await tester.pumpWidget(
            const RafiqAppProviders(
              child: MyApp(homeOverride: FamilyRemindersScreen()),
            ),
          );
          await tester.pumpAndSettle();

          final remCubit = BlocProvider.of<MedicationsCubit>(
            tester.element(find.byType(FamilyRemindersScreen)),
          );
          final firstId = remCubit.state
              .firstWhere((r) => r.elderId == 'elder_nadia')
              .reminderId;
          final delFinder = find.byKey(Key('delete_rem_$firstId'));
          await tester.ensureVisible(delFinder);
          await tester.tap(delFinder);
          await tester.pumpAndSettle();

          await tester.tap(
            find.descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(ElevatedButton),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            remCubit.state.any((r) => r.reminderId == firstId),
            isFalse,
          );
        },
      );

      testWidgets(
        'SosCancelledScreen differentiates pre-dispatch vs already-dispatched cancellation copy',
        (tester) async {
          await tester.pumpWidget(
            const RafiqAppProviders(
              child: MyApp(
                homeOverride: SosCancelledScreen(wasAlreadyDispatched: true),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.textContaining('أُرسل إشعار إلغاء فوري لعائلتك'),
            findsOneWidget,
          );
        },
      );

      test(
        'SecureTokenStorage.hydrate() loads cold-start tokens synchronously into cached getters and clearAll() empties them',
        () async {
          SharedPreferences.setMockInitialValues(<String, Object>{
            'rafiq_secure_access_token': 'cold_access_jwt',
            'rafiq_secure_refresh_token': 'cold_refresh_jwt',
            'rafiq_secure_pairing_code': '654321',
            'rafiq_secure_device_id': 'dev_uuid_99',
          });
          final prefs = await SharedPreferences.getInstance();
          final storage = SecureTokenStorage(
            preferences: prefs,
            useSecureStorage: false,
          );

          await storage.hydrate();

          expect(storage.cachedAccessToken, equals('cold_access_jwt'));
          expect(storage.cachedRefreshToken, equals('cold_refresh_jwt'));
          expect(storage.cachedPairingCode, equals('654321'));
          expect(storage.cachedDeviceId, equals('dev_uuid_99'));

          await storage.clearAll();

          expect(storage.cachedAccessToken, isNull);
          expect(storage.cachedRefreshToken, isNull);
          expect(storage.cachedPairingCode, isNull);
          expect(storage.cachedDeviceId, isNull);
        },
      );
    },
  );
}
