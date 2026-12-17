import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/maps/rafiq_map_view.dart';
import '../../../../core/services/external_launcher_service.dart';
import '../../../../core/services/tts_service.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_emergency_bar.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/rafiq_sky_header.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../emergency/presentation/screens/emergency_screen.dart';
import '../../../family/presentation/cubit/family_cubits.dart';
import '../../../settings/presentation/cubit/app_settings_cubit.dart';
import '../cubit/way_home_cubit.dart';
import 'way_home_arrived_screen.dart';

/// Help Me Find My Way Home (`ساعدني أرجع للبيت`) matching Figma v4 `117:1608`:
/// - Real Google Maps integration (`RafiqMapView`) with walking route polyline,
///   destination marker, and live elder GPS marker
/// - Tactile `navigationStep()` vibration on step advance & `confirm()` on arrival
/// - Live `GET /api/way-home/route` + `TtsService` voice guidance
class WayHomeScreen extends StatefulWidget {
  const WayHomeScreen({super.key});

  @override
  State<WayHomeScreen> createState() => _WayHomeScreenState();
}

class _WayHomeScreenState extends State<WayHomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = context.read<AuthCubit>().state;
      final settings = context.read<AppSettingsCubit>().state;
      final cubit = context.read<WayHomeCubit>();
      final isHospitalDest = cubit.state.destinationName != null;
      unawaited(
        cubit.loadLiveRoute(
          elderId: auth.userId.isNotEmpty ? auth.userId : 'elder_nadia',
          destination: cubit.state.destinationPoint,
          destinationName: cubit.state.destinationName,
          destinationAddress: cubit.state.destinationAddress ?? auth.homeAddress,
          mode: isHospitalDest ? 'driving' : 'walking',
          locationConsentEnabled: settings.locationWhileUsingEnabled,
        ),
      );
    });
  }

  void _speakStep(BuildContext context, WayHomeStep step) {
    final settings = context.read<AppSettingsCubit>().state;
    final isArabic = settings.isArabic;
    final text =
        '${step.instruction(isArabic: isArabic)}. ${step.subInstruction(isArabic: isArabic)}';
    unawaited(
      TtsService.of(context).speak(
        text,
        isArabic: isArabic,
        speechRate: settings.numericSpeechRate,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final wayHome = context.watch<WayHomeCubit>().state;
    final cubit = context.read<WayHomeCubit>();
    final homeAddress = context.select<AuthCubit, String>(
      (b) => b.state.homeAddress,
    );
    final primaryContact = context
        .watch<FamilyContactsCubit>()
        .state
        .firstOrNull;
    final step = wayHome.currentStep;

    final isHospitalDest = wayHome.destinationName != null;
    final destTitle =
        wayHome.destinationName ?? (l10n.isArabic ? 'المنزل' : 'Home');
    final destAddress = wayHome.destinationAddress ?? homeAddress;

    void handleAdvanceStep() {
      cubit.advanceStep();
      final nextState = cubit.state;
      if (nextState.hasArrived) {
        VibrationService.of(context).confirm();
      } else {
        VibrationService.of(context).navigationStep();
      }
      if (nextState.isVoiceGuidanceActive) {
        _speakStep(context, nextState.currentStep);
      }
    }

    final mapMarkers = <RafiqMapMarker>[
      RafiqMapMarker(
        id: 'destination',
        point: wayHome.destinationPoint,
        title: destTitle,
        subtitle: destAddress,
        color: c.success,
        isHome: !isHospitalDest,
      ),
      RafiqMapMarker(
        id: 'elder_pos',
        point: wayHome.currentPosition,
        title: wayHome.hasArrived
            ? (l10n.isArabic ? 'وصلت ✓' : 'Arrived ✓')
            : (l10n.isArabic ? 'أنت هنا' : 'You'),
        color: c.primary,
        isElder: true,
      ),
    ];

    final mapRoutes = <RafiqMapRoute>[
      RafiqMapRoute(
        id: 'way_home_walk',
        points: wayHome.routePolyline,
        color: c.primary,
        width: 5.5,
      ),
    ];

    return RafiqMeshScaffold(
      body: Column(
        children: [
          RafiqSkyHeader(
            title: l10n.wayHomeTitle,
            subtitle: l10n.wayHomeSub,
            onBack: () => Navigator.of(context).maybePop(),
            backLabel: l10n.homeTab,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RafiqMapView(
                    center: wayHome.currentPosition,
                    zoom: 16.0,
                    height: 236,
                    showMyLocationDot: true,
                    markers: mapMarkers,
                    routes: mapRoutes,
                    onTapMap: handleAdvanceStep,
                    topEndOverlay: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SafeTap(
                          minHeight: 48,
                          minWidth: 48,
                          borderRadius: BorderRadius.circular(999),
                          semanticLabel: l10n.openInGoogleMaps,
                          onTap: () {
                            ExternalLauncherService.of(
                              context,
                            ).openGoogleMapsDirections(
                              destLat: wayHome.destinationPoint.latitude,
                              destLng: wayHome.destinationPoint.longitude,
                              travelMode: isHospitalDest
                                  ? 'driving'
                                  : 'walking',
                            );
                          },
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: c.surface.withValues(alpha: 0.94),
                              shape: BoxShape.circle,
                              border: Border.all(color: c.cardBorder),
                            ),
                            child: Icon(
                              Icons.open_in_new_rounded,
                              size: 19,
                              color: c.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SafeTap(
                          minHeight: 48,
                          borderRadius: BorderRadius.circular(999),
                          haptic: HapticPattern.navigationStep,
                          onTap: handleAdvanceStep,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: c.surface.withValues(alpha: 0.94),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: c.cardBorder),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.directions_walk_rounded,
                                  size: 18,
                                  color: c.primary,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  wayHome.hasArrived
                                      ? (l10n.isArabic
                                            ? 'إعادة المسار'
                                            : 'Restart')
                                      : (l10n.isArabic
                                            ? 'تقدّم خطوة'
                                            : 'Next Step'),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: c.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  RafiqFrostedCard(
                    padding: const EdgeInsets.all(16),
                    borderRadius: 22,
                    borderColor: c.primary.withValues(alpha: 0.40),
                    child: Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: wayHome.hasArrived ? c.success : c.primary,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            wayHome.hasArrived
                                ? Icons.check_rounded
                                : Icons.arrow_upward_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.digits(
                                  step.instruction(isArabic: l10n.isArabic),
                                ),
                                style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  color: c.textPrimary,
                                ),
                              ),
                              Text(
                                l10n.digits(
                                  step.subInstruction(isArabic: l10n.isArabic),
                                ),
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                  color: c.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  RafiqFrostedCard(
                    padding: const EdgeInsets.all(16),
                    borderRadius: 20,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                destTitle,
                                style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  color: c.textPrimary,
                                ),
                              ),
                              Text(
                                l10n.digits(destAddress),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: c.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          wayHome.distanceSummary(isArabic: l10n.isArabic),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: c.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (wayHome.hasArrived) ...[
                    RafiqGradientButton(
                      key: const Key('way_home_confirm_arrival_btn'),
                      label: l10n.isArabic
                          ? 'تأكيد الوصول للمنزل'
                          : 'Confirm Safe Arrival',
                      icon: Icons.home_rounded,
                      gradientColors: [c.success, const Color(0xFF059669)],
                      onPressed: () {
                        VibrationService.of(context).confirm();
                        SafeNavigator.push(
                          context,
                          WayHomeArrivedScreen(homeAddress: destAddress),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (wayHome.isVoiceGuidanceActive)
                    SizedBox(
                      height: 58,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          VibrationService.of(context).tap();
                          cubit.toggleVoiceGuidance();
                          unawaited(TtsService.of(context).stop());
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: c.success,
                          foregroundColor: Colors.white,
                          shape: const StadiumBorder(),
                        ),
                        icon: const Icon(Icons.volume_up_rounded),
                        label: Text(
                          l10n.isArabic
                              ? 'التوجيه الصوتي يعمل الآن'
                              : 'Voice Guidance Active',
                        ),
                      ),
                    )
                  else
                    RafiqGradientButton(
                      label: l10n.isArabic
                          ? 'ابدأ التوجيه الصوتي'
                          : 'Start Voice Guidance',
                      icon: Icons.navigation_rounded,
                      onPressed: () {
                        VibrationService.of(context).confirm();
                        cubit.toggleVoiceGuidance();
                        _speakStep(context, step);
                      },
                    ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 54,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        VibrationService.of(context).tap();
                        final name = primaryContact?.name ?? 'فاطمة';
                        final phone =
                            primaryContact?.phone ?? '+20 10 1234 5678';
                        ExternalLauncherService.of(context).dialPhone(phone);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(l10n.callingMsg(name, phone))),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        backgroundColor: c.surface.withValues(alpha: 0.86),
                        shape: const StadiumBorder(),
                      ),
                      icon: Icon(Icons.phone_in_talk_rounded, color: c.primary),
                      label: Text(
                        l10n.isArabic ? 'اتصل بعائلتي' : 'Call Family',
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  RafiqEmergencyButton(
                    onPressed: () =>
                        SafeNavigator.push(context, const EmergencyScreen()),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
