import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/app_config.dart';
import '../../core/network/rafiq_api_client.dart';
import '../../core/realtime/socket_cubit.dart';
import '../../core/realtime/socket_service.dart';
import '../../core/services/external_launcher_service.dart';
import '../../core/services/location_service.dart';
import '../../core/services/vibration_service.dart';
import '../../features/auth/data/repositories/auth_repository_impl.dart';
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
    this.clock,
  });

  final Widget child;
  final SharedPreferences? sharedPreferences;
  final RafiqApiClient? apiClient;
  final VibrationService? vibrationService;
  final LocationService? locationService;
  final ExternalLauncherService? externalLauncherService;
  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<VibrationService>(
          create: (_) => vibrationService ?? VibrationService(),
        ),
        RepositoryProvider<LocationService>(
          create: (_) => locationService ?? LocationService(),
        ),
        RepositoryProvider<ExternalLauncherService>(
          create: (_) => externalLauncherService ?? ExternalLauncherService(),
        ),
        RepositoryProvider<RafiqApiClient>(
          create: (_) => apiClient ?? RafiqApiClient(),
          dispose: (client) {
            if (apiClient == null) client.dispose();
          },
        ),
        RepositoryProvider<SocketService>(
          create: (_) => SocketService(serverUrl: AppConfig.socketUrl),
          dispose: (svc) => svc.dispose(),
        ),
        RepositoryProvider<SettingsRepository>(
          create: (_) => SettingsRepositoryImpl(
            preferences: sharedPreferences,
            clock: clock,
          ),
        ),
        RepositoryProvider<AuthRepository>(
          create: (_) => AuthRepositoryImpl(preferences: sharedPreferences),
        ),
        RepositoryProvider<FamilyRepository>(
          create: (_) => FamilyRepositoryImpl(),
          dispose: (repo) => repo.dispose(),
        ),
        RepositoryProvider<MedicationRepository>(
          create: (ctx) => MedicationRepositoryImpl(
            apiClient: ctx.read<RafiqApiClient>(),
            socketService: ctx.read<SocketService>(),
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
                create: (ctx) => AuthCubit(
                  repository: ctx.read<AuthRepository>(),
                  socketCubit: ctx.read<SocketCubit>(),
                  apiClient: ctx.read<RafiqApiClient>(),
                ),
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
              BlocProvider<MedicationsCubit>(
                create: (ctx) => MedicationsCubit(
                  repository: ctx.read<MedicationRepository>(),
                ),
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
              BlocProvider<WayHomeCubit>(create: (_) => WayHomeCubit()),
            ],
            child: child,
          );
        },
      ),
    );
  }
}
