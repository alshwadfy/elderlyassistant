import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/app_config.dart';
import '../../core/network/rafiq_api_client.dart';
import '../../core/realtime/socket_cubit.dart';
import '../../core/realtime/socket_service.dart';
import '../../core/services/external_launcher_service.dart';
import '../../core/services/local_notification_service.dart';
import '../../core/services/location_service.dart';
import '../../core/services/medicine_scanner_service.dart';
import '../../core/services/push_device_service.dart';
import '../../core/services/secure_token_storage.dart';
import '../../core/services/tts_service.dart';
import '../../core/services/vibration_service.dart';
import '../../core/services/voice_audio_service.dart';
import '../../features/auth/data/repositories/auth_repository_impl.dart';
import '../../features/auth/domain/entities/auth_session.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/auth/presentation/cubit/auth_cubit.dart';
import '../../features/check_in/presentation/cubit/daily_check_in_cubit.dart';
import '../../features/emergency/data/repositories/emergency_repository_impl.dart';
import '../../features/emergency/domain/repositories/emergency_repository.dart';
import '../../features/emergency/presentation/bloc/emergency_bloc.dart';
import '../../features/family/data/repositories/family_repository_impl.dart';
import '../../features/family/domain/repositories/family_repository.dart';
import '../../features/family/presentation/cubit/family_cubits.dart';
import '../../features/healthcare/data/repositories/healthcare_repository_impl.dart';
import '../../features/healthcare/domain/repositories/healthcare_repository.dart';
import '../../features/healthcare/presentation/cubit/healthcare_cubits.dart';
import '../../features/medications/data/repositories/medication_repository_impl.dart';
import '../../features/medications/domain/repositories/medication_repository.dart';
import '../../features/medications/presentation/cubit/medications_cubit.dart';
import '../../features/settings/data/repositories/settings_repository_impl.dart';
import '../../features/settings/domain/repositories/settings_repository.dart';
import '../../features/settings/presentation/cubit/app_settings_cubit.dart';
import '../../features/voice_assistant/presentation/bloc/voice_assistant_bloc.dart';
import '../../features/way_home/presentation/cubit/way_home_cubit.dart';
import '../../features/wellness/data/repositories/wellness_repository_impl.dart';
import '../../features/wellness/domain/repositories/wellness_repository.dart';
import '../../features/wellness/presentation/cubit/wellness_cubit.dart';

/// Root Feature-Based Clean Architecture Dependency Injection Tree for Rafiq (رفيق).
class RafiqAppProviders extends StatelessWidget {
  const RafiqAppProviders({
    super.key,
    required this.child,
    this.sharedPreferences,
    this.apiClient,
    this.vibrationService,
    this.locationService,
    this.externalLauncherService,
    this.ttsService,
    this.voiceAudioService,
    this.medicineScannerService,
    this.localNotificationService,
    this.secureTokenStorage,
    this.pushDeviceService,
    this.familyRepository,
    this.clock,
  });

  final Widget child;
  final SharedPreferences? sharedPreferences;
  final RafiqApiClient? apiClient;
  final VibrationService? vibrationService;
  final LocationService? locationService;
  final ExternalLauncherService? externalLauncherService;
  final TtsService? ttsService;
  final VoiceAudioService? voiceAudioService;
  final MedicineScannerService? medicineScannerService;
  final LocalNotificationService? localNotificationService;
  final SecureTokenStorage? secureTokenStorage;
  final PushDeviceService? pushDeviceService;
  final FamilyRepository? familyRepository;
  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<SecureTokenStorage>(
          create: (_) =>
              secureTokenStorage ??
              SecureTokenStorage(preferences: sharedPreferences),
        ),
        RepositoryProvider<VibrationService>(
          create: (_) => vibrationService ?? VibrationService(),
        ),
        RepositoryProvider<LocationService>(
          create: (_) => locationService ?? LocationService(),
        ),
        RepositoryProvider<ExternalLauncherService>(
          create: (_) => externalLauncherService ?? ExternalLauncherService(),
        ),
        RepositoryProvider<TtsService>(
          create: (_) => ttsService ?? TtsService(),
          dispose: (svc) {
            if (ttsService == null) svc.dispose();
          },
        ),
        RepositoryProvider<VoiceAudioService>(
          create: (_) => voiceAudioService ?? VoiceAudioService(),
          dispose: (svc) {
            if (voiceAudioService == null) svc.dispose();
          },
        ),
        RepositoryProvider<LocalNotificationService>(
          create: (_) => localNotificationService ?? LocalNotificationService(),
        ),
        RepositoryProvider<RafiqApiClient>(
          create: (ctx) {
            final storage = ctx.read<SecureTokenStorage>();
            return apiClient ??
                RafiqApiClient(
                  authTokenProvider: () => storage.cachedAccessToken,
                  refreshTokenProvider: () => storage.cachedRefreshToken,
                );
          },
          dispose: (client) {
            if (apiClient == null) client.dispose();
          },
        ),
        RepositoryProvider<PushDeviceService>(
          create: (ctx) =>
              pushDeviceService ??
              PushDeviceService(
                apiClient: ctx.read<RafiqApiClient>(),
                tokenStorage: ctx.read<SecureTokenStorage>(),
              ),
        ),
        RepositoryProvider<MedicineScannerService>(
          create: (ctx) =>
              medicineScannerService ??
              MedicineScannerService(apiClient: ctx.read<RafiqApiClient>()),
        ),
        RepositoryProvider<SocketService>(
          create: (ctx) {
            final storage = ctx.read<SecureTokenStorage>();
            return SocketService(
              serverUrl: AppConfig.socketUrl,
              authTokenProvider: () => storage.cachedAccessToken,
            );
          },
          dispose: (svc) => svc.dispose(),
        ),
        RepositoryProvider<SettingsRepository>(
          create: (_) => SettingsRepositoryImpl(
            preferences: sharedPreferences,
            clock: clock,
          ),
        ),
        RepositoryProvider<AuthRepository>(
          create: (ctx) => AuthRepositoryImpl(
            preferences: sharedPreferences,
            tokenStorage: ctx.read<SecureTokenStorage>(),
          ),
        ),
        RepositoryProvider<FamilyRepository>(
          create: (ctx) =>
              familyRepository ??
              FamilyRepositoryImpl(
                preferences: sharedPreferences,
                apiClient: ctx.read<RafiqApiClient>(),
                socketService: ctx.read<SocketService>(),
              ),
          dispose: (repo) {
            if (familyRepository == null) repo.dispose();
          },
        ),
        RepositoryProvider<WellnessRepository>(
          create: (_) => WellnessRepositoryImpl(preferences: sharedPreferences),
          dispose: (repo) => repo.dispose(),
        ),
        RepositoryProvider<MedicationRepository>(
          create: (ctx) => MedicationRepositoryImpl(
            apiClient: ctx.read<RafiqApiClient>(),
            socketService: ctx.read<SocketService>(),
            preferences: sharedPreferences,
          ),
          dispose: (repo) => repo.dispose(),
        ),
        RepositoryProvider<HealthcareRepository>(
          create: (ctx) => HealthcareRepositoryImpl(
            apiClient: ctx.read<RafiqApiClient>(),
            socketService: ctx.read<SocketService>(),
          ),
          dispose: (repo) => repo.dispose(),
        ),
        RepositoryProvider<EmergencyRepository>(
          create: (ctx) => EmergencyRepositoryImpl(
            apiClient: ctx.read<RafiqApiClient>(),
            socketService: ctx.read<SocketService>(),
          ),
          dispose: (repo) => repo.dispose(),
        ),
      ],
      child: Builder(
        builder: (context) {
          return MultiBlocProvider(
            providers: [
              BlocProvider<SocketCubit>(
                create: (ctx) =>
                    SocketCubit(service: ctx.read<SocketService>()),
              ),
              BlocProvider<AppSettingsCubit>(
                create: (ctx) {
                  final cubit = AppSettingsCubit(
                    repository: ctx.read<SettingsRepository>(),
                    apiClient: ctx.read<RafiqApiClient>(),
                    clock: clock,
                  );
                  if (vibrationService == null) {
                    ctx.read<VibrationService>().bindEnabledProvider(
                      () => cubit.state.pillVibration,
                    );
                  }
                  return cubit;
                },
              ),
              BlocProvider<AuthCubit>(
                create: (ctx) {
                  final api = ctx.read<RafiqApiClient>();
                  final socketService = ctx.read<SocketService>();
                  final familyRepo = ctx.read<FamilyRepository>();
                  final medRepo = ctx.read<MedicationRepository>();
                  final healthRepo = ctx.read<HealthcareRepository>();
                  final emgRepo = ctx.read<EmergencyRepository>();
                  final settingsCubit = ctx.read<AppSettingsCubit>();
                  final localNotifs = ctx.read<LocalNotificationService>();

                  final authCubit = AuthCubit(
                    repository: ctx.read<AuthRepository>(),
                    socketCubit: ctx.read<SocketCubit>(),
                    apiClient: api,
                    pushDeviceService: ctx.read<PushDeviceService>(),
                  );

                  // Reactive JWT & token-refresh bindings for HTTP + Socket.io
                  api.bindAuthCallbacks(
                    authTokenProvider: () => authCubit.state.authToken,
                    refreshTokenProvider: () => authCubit.state.refreshToken,
                    onTokensRefreshed: authCubit.updateRefreshedTokens,
                    onSessionExpired: authCubit.logout,
                  );
                  socketService.bindAuthTokenProvider(
                    () => authCubit.state.authToken,
                  );

                  // Live GET hydration on login/restore + full cleanup on logout
                  authCubit.bindSessionLifecycle(
                    onSessionAuthenticated: (session) async {
                      if (!api.isLiveConfigured) return;
                      String targetElderId = session.userId;
                      if (session.role == UserRole.family &&
                          familyRepo is FamilyRepositoryImpl) {
                        await familyRepo.hydrateLinkedElders();
                        targetElderId = familyRepo.selectedElderId;
                      }
                      final tasks = <Future<void>>[];
                      if (targetElderId.isNotEmpty) {
                        if (familyRepo is FamilyRepositoryImpl) {
                          tasks.add(familyRepo.hydrateAllForElder(targetElderId));
                        }
                        if (medRepo is MedicationRepositoryImpl) {
                          tasks.add(medRepo.hydrate(elderId: targetElderId));
                        }
                        if (healthRepo is HealthcareRepositoryImpl) {
                          tasks.add(
                            healthRepo.hydrateHospitals(elderId: targetElderId),
                          );
                          tasks.add(
                            healthRepo.hydrateVisits(elderId: targetElderId),
                          );
                        }
                        if (emgRepo is EmergencyRepositoryImpl) {
                          tasks.add(
                            emgRepo.hydrateActiveEmergency(
                              elderId: targetElderId,
                            ),
                          );
                        }
                      }
                      if (session.role == UserRole.elder) {
                        tasks.add(settingsCubit.hydrateVoiceSettings());
                      }
                      await Future.wait(tasks);
                    },
                    onSessionCleared: () async {
                      if (medRepo is MedicationRepositoryImpl) {
                        await medRepo.resetForLogout();
                      }
                      if (healthRepo is HealthcareRepositoryImpl) {
                        healthRepo.resetForLogout();
                      }
                      if (emgRepo is EmergencyRepositoryImpl) {
                        emgRepo.resetForLogout();
                      }
                      if (familyRepo is FamilyRepositoryImpl) {
                        await familyRepo.resetForLogout();
                      }
                      await localNotifs.cancelAll();
                    },
                  );

                  return authCubit;
                },
              ),
              BlocProvider<FamilyContactsCubit>(
                create: (ctx) => FamilyContactsCubit(
                  repository: ctx.read<FamilyRepository>(),
                ),
              ),
              BlocProvider<CaregiverRequestsCubit>(
                create: (ctx) => CaregiverRequestsCubit(
                  repository: ctx.read<FamilyRepository>(),
                ),
              ),
              BlocProvider<LinkedEldersCubit>(
                create: (ctx) =>
                    LinkedEldersCubit(repository: ctx.read<FamilyRepository>()),
              ),
              BlocProvider<SelectedElderCubit>(
                create: (ctx) => SelectedElderCubit(
                  repository: ctx.read<FamilyRepository>(),
                ),
              ),
              BlocProvider<SeniorMedicalCardCubit>(
                create: (ctx) => SeniorMedicalCardCubit(
                  repository: ctx.read<FamilyRepository>(),
                ),
              ),
              BlocProvider<SafeZoneCubit>(
                create: (ctx) =>
                    SafeZoneCubit(repository: ctx.read<FamilyRepository>()),
              ),
              BlocProvider<FamilyPermissionsCubit>(
                create: (ctx) => FamilyPermissionsCubit(
                  repository: ctx.read<FamilyRepository>(),
                ),
              ),
              BlocProvider<FamilyNotificationsCubit>(
                create: (ctx) => FamilyNotificationsCubit(
                  repository: ctx.read<FamilyRepository>(),
                ),
              ),
              BlocProvider<SupportReportsCubit>(
                create: (ctx) => SupportReportsCubit(
                  repository: ctx.read<FamilyRepository>(),
                ),
              ),
              BlocProvider<PlatformBroadcastsCubit>(
                create: (ctx) => PlatformBroadcastsCubit(
                  repository: ctx.read<FamilyRepository>(),
                ),
              ),
              BlocProvider<WellnessCubit>(
                create: (ctx) =>
                    WellnessCubit(repository: ctx.read<WellnessRepository>()),
              ),
              BlocProvider<MedicationsCubit>(
                create: (ctx) {
                  final settingsCubit = ctx.read<AppSettingsCubit>();
                  return MedicationsCubit(
                    repository: ctx.read<MedicationRepository>(),
                    localNotificationService:
                        ctx.read<LocalNotificationService>(),
                    isArabicProvider: () => settingsCubit.state.isArabic,
                    notificationsEnabledProvider: () =>
                        settingsCubit.state.notificationsEnabled,
                  );
                },
              ),
              BlocProvider<HospitalsCubit>(
                create: (ctx) => HospitalsCubit(
                  repository: ctx.read<HealthcareRepository>(),
                ),
              ),
              BlocProvider<VisitsCubit>(
                create: (ctx) =>
                    VisitsCubit(repository: ctx.read<HealthcareRepository>()),
              ),
              BlocProvider<EmergencyBloc>(
                create: (ctx) => EmergencyBloc(
                  repository: ctx.read<EmergencyRepository>(),
                  familyRepository: ctx.read<FamilyRepository>(),
                  locationService: ctx.read<LocationService>(),
                  apiClient: ctx.read<RafiqApiClient>(),
                ),
              ),
              BlocProvider<FamilyAlertsCubit>(
                create: (ctx) => FamilyAlertsCubit(
                  repository: ctx.read<EmergencyRepository>(),
                ),
              ),
              BlocProvider<VoiceAssistantBloc>(
                create: (ctx) => VoiceAssistantBloc(
                  apiClient: ctx.read<RafiqApiClient>(),
                  medicationRepository: ctx.read<MedicationRepository>(),
                  healthcareRepository: ctx.read<HealthcareRepository>(),
                  familyRepository: ctx.read<FamilyRepository>(),
                ),
              ),
              BlocProvider<DailyCheckInCubit>(
                create: (ctx) =>
                    DailyCheckInCubit(apiClient: ctx.read<RafiqApiClient>()),
              ),
              BlocProvider<WayHomeCubit>(
                create: (ctx) => WayHomeCubit(
                  apiClient: ctx.read<RafiqApiClient>(),
                  locationService: ctx.read<LocationService>(),
                ),
              ),
            ],
            child: child,
          );
        },
      ),
    );
  }
}
