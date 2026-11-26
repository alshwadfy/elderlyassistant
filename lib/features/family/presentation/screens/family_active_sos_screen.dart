import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/maps/rafiq_map_view.dart';
import '../../../../core/services/external_launcher_service.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../emergency/presentation/bloc/emergency_bloc.dart';
import 'family_portal_header.dart';
import 'senior_medical_card_screen.dart';

/// Active SOS Coordination (`223:4511` `في الطريق للوالد`):
/// - Live Google Maps driving route (`6 دقائق بالسيارة · 2.4 كم`)
/// - Quick access to Senior Medical Card (`البطاقة الطبية للوالد`) for paramedics
/// - `تم الاطمئنان — إغلاق البلاغ` resolves alert across Family & Elder streams
class FamilyActiveSosScreen extends StatefulWidget {
  const FamilyActiveSosScreen({super.key, required this.alertId});

  final String alertId;

  @override
  State<FamilyActiveSosScreen> createState() => _FamilyActiveSosScreenState();
}

class _FamilyActiveSosScreenState extends State<FamilyActiveSosScreen> {
  final TapThrottle _throttle = TapThrottle();

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final alerts = context.watch<FamilyAlertsCubit>().state;
    final alert =
        alerts.where((a) => a.alertId == widget.alertId).firstOrNull ??
        alerts.firstOrNull;

    const routePoints = <GeoPoint>[
      GeoPoint.caregiverApproachStart,
      GeoPoint(30.0802, 31.3284),
      GeoPoint(30.0850, 31.3248),
      GeoPoint.heliopolisHome,
    ];

    return RafiqMeshScaffold(
      body: Column(
        children: [
          FamilyPortalHeader(
            title: l10n.famActiveSosTitle,
            subtitle: l10n.isArabic
                ? 'تم إبلاغ العائلة بأنك في الطريق · 6 دقائق بالسيارة (2.4 كم)'
                : 'Family notified you are on the way · 6 min drive (2.4 km)',
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: c.successSurface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: c.successBorder, width: 1.5),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.verified_rounded, color: c.success),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            l10n.isArabic
                                ? 'يرى ${alert?.elderName ?? "حسن إبراهيم"} الآن رسالة طمأنة بأنك في الطريق إليه.'
                                : '${alert?.elderName ?? "Hassan"} sees that you are on your way.',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: c.success,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  RafiqMapView(
                    center: const GeoPoint(30.0825, 31.3275),
                    zoom: 14.2,
                    height: 230,
                    markers: [
                      RafiqMapMarker(
                        id: 'elder_sos_dest',
                        point: GeoPoint.heliopolisHome,
                        title: alert?.elderName ?? 'حسن إبراهيم',
                        subtitle:
                            alert?.address ??
                            '14 شارع الجلاء، مصر الجديدة، القاهرة',
                        color: c.emergency,
                        isElder: true,
                      ),
                      RafiqMapMarker(
                        id: 'caregiver_car',
                        point: GeoPoint.caregiverApproachStart,
                        title: l10n.isArabic ? 'موقعك' : 'You',
                        color: c.success,
                      ),
                    ],
                    routes: [
                      RafiqMapRoute(
                        id: 'sos_drive_route',
                        points: routePoints,
                        color: c.primary,
                        width: 5.5,
                      ),
                    ],
                    topEndOverlay: SafeTap(
                      minHeight: 48,
                      borderRadius: BorderRadius.circular(999),
                      onTap: () {
                        ExternalLauncherService.of(
                          context,
                        ).openGoogleMapsDirections(
                          destLat: GeoPoint.heliopolisHome.latitude,
                          destLng: GeoPoint.heliopolisHome.longitude,
                          travelMode: 'driving',
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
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
                              Icons.navigation_rounded,
                              size: 17,
                              color: c.primary,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              l10n.openInGoogleMaps,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: c.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SafeTap(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => SafeNavigator.push(
                      context,
                      const SeniorMedicalCardScreen(),
                    ),
                    child: RafiqFrostedCard(
                      padding: const EdgeInsets.all(16),
                      borderRadius: 20,
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: c.emergencySurface,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              Icons.medical_information_rounded,
                              color: c.emergency,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.famMedicalCardTitle,
                                  style: TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w800,
                                    color: c.textPrimary,
                                  ),
                                ),
                                Text(
                                  l10n.isArabic
                                      ? 'فصيلة الدم O+ · حساسية البنسلين · جاهزة للإسعاف'
                                      : 'Blood O+ · Penicillin allergy · Paramedic ready',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: c.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: c.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 52,
                          child: OutlinedButton.icon(
                            onPressed: () {
                              ExternalLauncherService.of(
                                context,
                              ).dialPhone('01001234567');
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    l10n.callingMsg(
                                      alert?.elderName ?? 'حسن إبراهيم',
                                      '0100 123 4567',
                                    ),
                                  ),
                                ),
                              );
                            },
                            style: OutlinedButton.styleFrom(
                              backgroundColor: c.surface,
                              shape: const StadiumBorder(),
                            ),
                            icon: Icon(
                              Icons.phone_in_talk_rounded,
                              color: c.primary,
                            ),
                            label: Text(
                              l10n.isArabic ? 'اتصال بالوالد' : 'Call Elder',
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SizedBox(
                          height: 52,
                          child: ElevatedButton.icon(
                            onPressed: () {
                              ExternalLauncherService.of(
                                context,
                              ).dialPhone('123');
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: c.emergency,
                              foregroundColor: Colors.white,
                              shape: const StadiumBorder(),
                            ),
                            icon: const Icon(Icons.emergency_rounded),
                            label: Text(l10n.isArabic ? 'الإسعاف 123' : '123'),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  RafiqGradientButton(
                    label: l10n.famResolveSosBtn,
                    icon: Icons.task_alt_rounded,
                    gradientColors: [c.success, const Color(0xFF059669)],
                    onPressed: () {
                      _throttle.run(() {
                        VibrationService.of(context).confirm();
                        if (alert != null) {
                          context.read<FamilyAlertsCubit>().resolveAlert(
                            alert.alertId,
                          );
                        }
                        Navigator.of(context).maybePop();
                      });
                    },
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
