import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/maps/rafiq_map_view.dart';
import '../../../../core/services/external_launcher_service.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_emergency_bar.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/rafiq_sky_header.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../auth/domain/entities/auth_session.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../emergency/presentation/screens/emergency_screen.dart';
import '../../../family/presentation/cubit/family_cubits.dart';
import '../../../way_home/presentation/cubit/way_home_cubit.dart';
import '../../../way_home/presentation/screens/way_home_screen.dart';
import '../../domain/entities/visit_plan_entity.dart';
import '../cubit/healthcare_cubits.dart';

/// Next Visit (`زيارتي القادمة`) matching Figma v4 `223:989` with Google Maps preview.
class NextVisitScreen extends StatelessWidget {
  const NextVisitScreen({super.key, this.visit});

  final VisitPlanEntity? visit;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final auth = context.watch<AuthCubit>().state;
    final selectedFamilyElderId = context.select<SelectedElderCubit, String>(
      (b) => b.state.selectedElderId,
    );
    final elderId = auth.role == UserRole.family
        ? (selectedFamilyElderId.isNotEmpty
              ? selectedFamilyElderId
              : 'elder_nadia')
        : (auth.userId.isNotEmpty ? auth.userId : 'elder_nadia');
    final visits = context
        .watch<VisitsCubit>()
        .state
        .where((v) => v.elderId == elderId)
        .toList(growable: false);
    final hospitals = context.watch<HospitalsCubit>().allSavedHospitals;
    final nextVisit =
        visit ??
        visits.where((v) => v.status == VisitStatus.upcoming).firstOrNull;

    final matchedHospital = nextVisit == null
        ? null
        : hospitals
              .where((h) => h.providerId == nextVisit.doctorId)
              .firstOrNull;
    final hospitalPoint = matchedHospital != null
        ? GeoPoint(matchedHospital.latitude, matchedHospital.longitude)
        : GeoPoint.agamiHome;

    return RafiqMeshScaffold(
      body: Column(
        children: [
          RafiqSkyHeader(
            title: l10n.nextVisitTitle,
            subtitle: l10n.nextVisitSub,
            onBack: () => Navigator.of(context).maybePop(),
            backLabel: l10n.back,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (nextVisit == null)
                    RafiqFrostedCard(
                      padding: const EdgeInsets.all(24),
                      borderRadius: 24,
                      child: Column(
                        children: [
                          Icon(
                            Icons.event_available_rounded,
                            size: 48,
                            color: c.primary,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            l10n.noUpcomingVisitTitle,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: c.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            l10n.noUpcomingVisitSub,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    RafiqFrostedCard(
                      padding: const EdgeInsets.all(18),
                      borderRadius: 24,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: c.primaryContainer,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  l10n.upcomingVisitBadge,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: c.primary,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: c.surfaceVariant,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: c.cardBorder),
                                ),
                                child: Text(
                                  l10n.familyRecordBadge,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: c.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  color: c.primaryContainer,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Icon(
                                  Icons.local_hospital_rounded,
                                  color: c.primary,
                                  size: 28,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      nextVisit.hospitalName,
                                      style: TextStyle(
                                        fontSize: 21,
                                        fontWeight: FontWeight.w800,
                                        color: c.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      '${nextVisit.department} · ${nextVisit.specialty}',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: c.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: _InfoPill(
                                  icon: Icons.calendar_today_rounded,
                                  label: l10n.digits(
                                    nextVisit.dateLabel(
                                      isArabic: l10n.isArabic,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              _InfoPill(
                                icon: Icons.access_time_filled_rounded,
                                label: l10n.digits(
                                  nextVisit.timeLabel(isArabic: l10n.isArabic),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          RafiqMapView(
                            center: hospitalPoint,
                            zoom: 15.0,
                            height: 156,
                            markers: [
                              RafiqMapMarker(
                                id: 'visit_hosp',
                                point: hospitalPoint,
                                title: nextVisit.hospitalName,
                                subtitle: nextVisit.address,
                                color: c.success,
                              ),
                              RafiqMapMarker(
                                id: 'home',
                                point: GeoPoint.heliopolisHome,
                                title: l10n.isArabic ? 'المنزل' : 'Home',
                                color: c.primary,
                                isHome: true,
                              ),
                            ],
                            routes: [
                              RafiqMapRoute(
                                id: 'visit_route',
                                points: [
                                  GeoPoint.heliopolisHome,
                                  hospitalPoint,
                                ],
                                color: c.primary,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: c.surfaceVariant.withValues(alpha: 0.8),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: c.cardBorder),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.location_on_rounded,
                                  color: c.primary,
                                  size: 24,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        l10n.placeLabel,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: c.textSecondary,
                                        ),
                                      ),
                                      Text(
                                        l10n.digits(nextVisit.address),
                                        style: TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w800,
                                          color: c.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            l10n.assignedCompanionLabel,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: c.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: c.primaryContainer,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: c.primary.withValues(alpha: 0.4),
                              ),
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 22,
                                  backgroundColor: c.primary,
                                  child: Text(
                                    nextVisit.companionName.isNotEmpty
                                        ? nextVisit
                                              .companionName
                                              .characters
                                              .first
                                        : 'ف',
                                    style: const TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        nextVisit.companionName,
                                        style: TextStyle(
                                          fontSize: 17.5,
                                          fontWeight: FontWeight.w800,
                                          color: c.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        nextVisit.companionRelation,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: c.primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: l10n.callBtn,
                                  onPressed: () {
                                    VibrationService.of(context).tap();
                                    ExternalLauncherService.of(
                                      context,
                                    ).dialPhone(nextVisit.companionPhone);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          l10n.callingMsg(
                                            nextVisit.companionName,
                                            nextVisit.companionPhone,
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                  icon: Icon(
                                    Icons.phone_in_talk_rounded,
                                    color: c.primary,
                                    size: 26,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: c.surfaceVariant.withValues(alpha: 0.8),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: c.cardBorder),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.info_outline_rounded,
                                  color: c.textSecondary,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    nextVisit.familyNote,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: c.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          RafiqGradientButton(
                            label: l10n.directionsBtn,
                            icon: Icons.directions_rounded,
                            onPressed: () {
                              VibrationService.of(context).navigationStep();
                              context.read<WayHomeCubit>().setDestination(
                                name: nextVisit.hospitalName,
                                address: nextVisit.address,
                                point: hospitalPoint,
                              );
                              SafeNavigator.push(
                                context,
                                const WayHomeScreen(),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 16),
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

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: c.surfaceVariant.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.cardBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: c.primary),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: c.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
