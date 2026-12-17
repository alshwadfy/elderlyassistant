import 'dart:async';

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
import '../../domain/entities/hospital_entity.dart';
import '../../domain/entities/visit_plan_entity.dart';
import '../../domain/repositories/healthcare_repository.dart';
import '../cubit/healthcare_cubits.dart';
import 'next_visit_screen.dart';

/// Nearby Hospitals (`المستشفيات القريبة`) matching Figma v4 `223:436`:
/// - Interactive Google Map (`RafiqMapView`) showing nearby hospital pins + home pin
/// - Search bar + specialty filter chips + Next Visit frosted banner
/// - Hospital cards with Google Maps `الاتجاهات` & dialer `اتصال`
class HospitalsScreen extends StatefulWidget {
  const HospitalsScreen({super.key, this.onBackToHome});

  final VoidCallback? onBackToHome;

  @override
  State<HospitalsScreen> createState() => _HospitalsScreenState();
}

class _HospitalsScreenState extends State<HospitalsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedSpecialty = 'الكل';
  bool _only24hEmergency = false;
  StreamSubscription<String>? _syncErrSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _applyFilter();
      try {
        final repo = context.read<HealthcareRepository>();
        _syncErrSub = repo.watchSyncErrors().listen((err) {
          if (!mounted) return;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(err)));
        });
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    _syncErrSub?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  String _resolveElderId() {
    final auth = context.read<AuthCubit>().state;
    if (auth.role == UserRole.family) {
      final selected = context.read<SelectedElderCubit>().state.selectedElderId;
      return selected.isNotEmpty ? selected : 'elder_nadia';
    }
    return auth.userId.isNotEmpty ? auth.userId : 'elder_nadia';
  }

  void _applyFilter() {
    context.read<HospitalsCubit>().filter(
      specialty: _selectedSpecialty,
      query: _searchController.text,
      elderId: _resolveElderId(),
      only24hEmergency: _only24hEmergency,
    );
  }

  void _navigateToHospital(BuildContext context, HospitalEntity hospital) {
    VibrationService.of(context).navigationStep();
    context.read<WayHomeCubit>().setDestination(
      name: hospital.name,
      address: hospital.address,
      point: GeoPoint(hospital.latitude, hospital.longitude),
    );
    SafeNavigator.push(context, const WayHomeScreen());
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final elderId = _resolveElderId();
    final hospitals = context.watch<HospitalsCubit>().state;
    final upcomingVisit = context
        .watch<VisitsCubit>()
        .state
        .where((v) => v.elderId == elderId && v.status == VisitStatus.upcoming)
        .firstOrNull;

    final specialties = <(String key, String label)>[
      ('الكل', l10n.specAll),
      ('عام', l10n.specGeneral),
      ('القلب', l10n.specCardio),
      ('العيون', l10n.specEyes),
      ('العظام', l10n.specOrtho),
      ('الأسنان', l10n.specDental),
      ('الجلدية', l10n.specDerm),
    ];

    final mapMarkers = <RafiqMapMarker>[
      RafiqMapMarker(
        id: 'elder_home',
        point: GeoPoint.agamiHome,
        title: l10n.isArabic ? 'موقعي' : 'My Location',
        color: c.primary,
        isElder: true,
      ),
      for (final h in hospitals)
        RafiqMapMarker(
          id: h.providerId,
          point: GeoPoint(h.latitude, h.longitude),
          title: h.name,
          subtitle: h.distanceLabel(isArabic: l10n.isArabic),
          color: c.success,
          onTap: () => _navigateToHospital(context, h),
        ),
    ];

    return RafiqMeshScaffold(
      body: Column(
        children: [
          RafiqSkyHeader(
            title: l10n.hospitalsTitle,
            subtitle: l10n.hospitalsSub,
            onBack:
                widget.onBackToHome ?? () => Navigator.of(context).maybePop(),
            backLabel: l10n.homeTab,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _searchController,
                    builder: (context, value, _) {
                      return TextField(
                        controller: _searchController,
                        onChanged: (_) => _applyFilter(),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: l10n.hospitalSearchHint,
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            color: c.primary,
                          ),
                          suffixIcon: value.text.isNotEmpty
                              ? IconButton(
                                  onPressed: () {
                                    _searchController.clear();
                                    _applyFilter();
                                  },
                                  icon: const Icon(Icons.clear_rounded),
                                )
                              : null,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: FilterChip(
                            key: const Key('filter_24h_emergency_chip'),
                            label: Text(
                              l10n.isArabic ? 'طوارئ 24 ساعة' : '24h Emergency',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: _only24hEmergency
                                    ? Colors.white
                                    : c.emergency,
                              ),
                            ),
                            selected: _only24hEmergency,
                            selectedColor: c.emergency,
                            backgroundColor: c.emergencySurface,
                            showCheckmark: false,
                            side: BorderSide(color: c.emergencyBorder, width: 1.4),
                            shape: const StadiumBorder(),
                            onSelected: (sel) {
                              VibrationService.of(context).tap();
                              setState(() => _only24hEmergency = sel);
                              _applyFilter();
                            },
                          ),
                        ),
                        for (final spec in specialties)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(end: 8),
                            child: ChoiceChip(
                              label: Text(
                                spec.$2,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  color: _selectedSpecialty == spec.$1
                                      ? Colors.white
                                      : c.textPrimary,
                                ),
                              ),
                              selected: _selectedSpecialty == spec.$1,
                              selectedColor: c.primary,
                              backgroundColor: c.surface,
                              showCheckmark: false,
                              side: BorderSide(
                                color: _selectedSpecialty == spec.$1
                                    ? c.primary
                                    : c.cardBorder,
                                width: 1.4,
                              ),
                              shape: const StadiumBorder(),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              onSelected: (_) {
                                VibrationService.of(context).tap();
                                setState(() => _selectedSpecialty = spec.$1);
                                _applyFilter();
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  RafiqMapView(
                    center: GeoPoint.agamiHome,
                    zoom: 14.2,
                    height: 184,
                    showMyLocationDot: true,
                    markers: mapMarkers,
                  ),
                  const SizedBox(height: 12),
                  SafeTap(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () =>
                        SafeNavigator.push(context, const NextVisitScreen()),
                    child: RafiqFrostedCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      borderRadius: 20,
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: c.primaryContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.calendar_month_rounded,
                              color: c.primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.nextVisitTitle,
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: c.textPrimary,
                                  ),
                                ),
                                Text(
                                  upcomingVisit != null
                                      ? '${upcomingVisit.hospitalName} · ${upcomingVisit.companionName}'
                                      : l10n.nextVisitWhoAccompanies,
                                  style: TextStyle(
                                    fontSize: 13.5,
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
                  if (hospitals.isEmpty)
                    RafiqFrostedCard(
                      padding: const EdgeInsets.all(22),
                      borderRadius: 20,
                      child: Text(
                        l10n.noMatchingHospitals,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          color: c.textSecondary,
                        ),
                      ),
                    )
                  else
                    for (final hospital in hospitals)
                      _HospitalCard(
                        hospital: hospital,
                        onOpenDirections: () =>
                            _navigateToHospital(context, hospital),
                      ),
                  const SizedBox(height: 10),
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

class _HospitalCard extends StatelessWidget {
  const _HospitalCard({required this.hospital, required this.onOpenDirections});

  final HospitalEntity hospital;
  final VoidCallback onOpenDirections;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: RafiqFrostedCard(
        padding: const EdgeInsets.all(16),
        borderRadius: 22,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: c.primaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.medical_services_outlined,
                    color: c.primary,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hospital.name,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: c.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.digits(
                          hospital.distanceLabel(isArabic: l10n.isArabic),
                        ),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: c.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final spec in hospital.specialties)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: c.surfaceVariant.withValues(alpha: 0.8),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: c.cardBorder),
                    ),
                    child: Text(
                      spec,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: c.textPrimary,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: onOpenDirections,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: c.primary,
                        foregroundColor: Colors.white,
                        shape: const StadiumBorder(),
                      ),
                      icon: const Icon(Icons.directions_rounded, size: 18),
                      label: Text(l10n.directionsBtn),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        VibrationService.of(context).tap();
                        ExternalLauncherService.of(
                          context,
                        ).dialPhone(hospital.phone);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              l10n.callingMsg(hospital.name, hospital.phone),
                            ),
                          ),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        shape: const StadiumBorder(),
                      ),
                      icon: Icon(
                        Icons.phone_outlined,
                        size: 18,
                        color: c.primary,
                      ),
                      label: Text(l10n.callBtn),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
