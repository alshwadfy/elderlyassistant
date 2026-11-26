import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/maps/rafiq_map_view.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../cubit/family_cubits.dart';
import 'family_portal_header.dart';

/// Safe Location & Geofence (`117:4763` / `223:4450` `الموقع الآمن للوالد`):
/// - Privacy-first shield banner (`مشاركة الموقع وقت الحاجة فقط`)
/// - Google Maps (`RafiqMapView`) with `RafiqMapZone` geofence circle (`100م | 150م | 250م`)
/// - `تحديث عنوان المنزل` dialog updating `SafeZoneCubit`, `LinkedEldersCubit` & `AuthCubit`
class SafeLocationScreen extends StatelessWidget {
  const SafeLocationScreen({super.key});

  Future<void> _showUpdateAddressDialog(
    BuildContext context, {
    required String elderId,
    required String currentAddress,
  }) async {
    final l10n = context.l10n;
    final ctrl = TextEditingController(text: currentAddress);
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.famUpdateHomeBtn),
        content: TextField(
          controller: ctrl,
          decoration: InputDecoration(labelText: l10n.homeAddressLabel),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.cancel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: Text(l10n.saveChangesBtn),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (updated != null && updated.isNotEmpty && context.mounted) {
      VibrationService.of(context).confirm();
      final zoneCubit = context.read<SafeZoneCubit>();
      final currentZone = zoneCubit.zoneFor(elderId);
      zoneCubit.updateSafeZone(currentZone.copyWith(homeAddress: updated));
      final auth = context.read<AuthCubit>();
      auth.updateProfile(
        name: auth.state.userName,
        phone: auth.state.userPhone,
        homeAddress: updated,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final elder = context.watch<SelectedElderCubit>().state.activeElder;
    final zone = context.watch<SafeZoneCubit>().zoneFor(elder.elderId);
    final zoneCubit = context.read<SafeZoneCubit>();

    final center = GeoPoint(zone.centerLat, zone.centerLng);

    return RafiqMeshScaffold(
      body: Column(
        children: [
          FamilyPortalHeader(
            title: l10n.famSafeLocTitle,
            subtitle: elder.name,
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RafiqFrostedCard(
                    padding: const EdgeInsets.all(14),
                    borderRadius: 18,
                    borderColor: c.primary.withValues(alpha: 0.35),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: c.primaryContainer,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.shield_outlined, color: c.primary),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            l10n.famSafeZonePrivacy,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  RafiqMapView(
                    center: center,
                    zoom: 15.6,
                    height: 244,
                    markers: [
                      RafiqMapMarker(
                        id: 'safe_home_center',
                        point: center,
                        title: l10n.isArabic ? 'منزل الوالد' : 'Elder Home',
                        subtitle: zone.homeAddress,
                        color: c.success,
                        isHome: true,
                      ),
                    ],
                    zones: [
                      RafiqMapZone(
                        id: 'home_geofence',
                        center: center,
                        radiusMeters: zone.radiusMeters.toDouble(),
                        strokeColor: c.success,
                        fillColor: c.success.withValues(alpha: 0.16),
                      ),
                    ],
                    topEndOverlay: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: c.surface.withValues(alpha: 0.94),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: c.successBorder),
                      ),
                      child: Text(
                        l10n.isArabic
                            ? 'نطاق المنزل · ${l10n.digits(zone.radiusMeters)} م'
                            : 'Home Zone · ${zone.radiusMeters} m',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: c.success,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  RafiqFrostedCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: c.success,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                l10n.digits(
                                  zone.lastSeen(isArabic: l10n.isArabic),
                                ),
                                style: TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w800,
                                  color: c.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.digits(zone.homeAddress),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: c.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          l10n.isArabic
                              ? 'قطر النطاق الآمن'
                              : 'Safe Zone Radius',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        RafiqSegmentedControl<int>(
                          selected: zone.radiusMeters,
                          items: [
                            (
                              value: 100,
                              label: l10n.isArabic ? '١٠٠ م' : '100 m',
                            ),
                            (
                              value: 150,
                              label: l10n.isArabic ? '١٥٠ م' : '150 m',
                            ),
                            (
                              value: 250,
                              label: l10n.isArabic ? '٢٥٠ م' : '250 m',
                            ),
                          ],
                          onChanged: (r) {
                            VibrationService.of(context).tap();
                            zoneCubit.updateSafeZone(
                              zone.copyWith(radiusMeters: r),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  RafiqGradientButton(
                    label: l10n.famUpdateHomeBtn,
                    icon: Icons.edit_location_alt_rounded,
                    onPressed: () => _showUpdateAddressDialog(
                      context,
                      elderId: elder.elderId,
                      currentAddress: zone.homeAddress,
                    ),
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
