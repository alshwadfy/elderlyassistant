import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/maps/rafiq_map_view.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../auth/domain/entities/auth_session.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../domain/entities/family_portal_models.dart';
import '../cubit/family_cubits.dart';
import 'family_portal_header.dart';

/// Saved Home Address (`1411:12214` `عنوان المنزل`) for foreground `ساعدني أرجع للبيت`:
/// - Privacy-first shield banner (`الموقع يُشارك فقط بإذن الوالد أو عند الطوارئ · لا تتبّع مستمر`)
/// - Google Maps (`RafiqMapView`) showing ONLY the saved Home pin (zero background geofencing)
/// - Tap-to-move Home pin, foreground GPS shortcut & `تحديث عنوان المنزل` dialog
class SafeLocationScreen extends StatelessWidget {
  const SafeLocationScreen({super.key});

  void _saveHomeCoordinates(
    BuildContext context, {
    required String elderId,
    required SafeZoneConfig currentZone,
    required GeoPoint point,
  }) {
    final l10n = context.l10n;
    VibrationService.of(context).confirm();
    context.read<SafeZoneCubit>().updateSafeZone(
      currentZone.copyWith(
        centerLat: point.latitude,
        centerLng: point.longitude,
      ),
    );
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            l10n.isArabic
                ? 'تم تحديث إحداثيات المنزل على الخريطة ✓'
                : 'Home pin coordinates updated on map ✓',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _useCurrentGpsForHome(
    BuildContext context, {
    required String elderId,
    required SafeZoneConfig currentZone,
  }) async {
    final fallback = GeoPoint(currentZone.centerLat, currentZone.centerLng);
    final point = await LocationService.of(
      context,
    ).getCurrentOrFallback(fallback: fallback);
    if (!context.mounted) return;
    _saveHomeCoordinates(
      context,
      elderId: elderId,
      currentZone: currentZone,
      point: point,
    );
  }

  Future<void> _showUpdateAddressDialog(
    BuildContext context, {
    required String elderId,
    required String currentAddress,
  }) async {
    final updated = await showDialog<String>(
      context: context,
      builder: (_) => _EditHomeAddressDialog(initialAddress: currentAddress),
    );
    if (updated != null && updated.isNotEmpty && context.mounted) {
      VibrationService.of(context).confirm();
      final zoneCubit = context.read<SafeZoneCubit>();
      final currentZone = zoneCubit.zoneFor(elderId);
      zoneCubit.updateSafeZone(currentZone.copyWith(homeAddress: updated));
      final auth = context.read<AuthCubit>();
      // Only mirror into AuthCubit.homeAddress when the Elder edits their own
      // address; never overwrite a caregiver's own address.
      if (auth.state.role == UserRole.elder) {
        auth.updateProfile(
          name: auth.state.userName,
          phone: auth.state.userPhone,
          homeAddress: updated,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final elder = context.watch<SelectedElderCubit>().state.activeElder;
    final zone = context.watch<SafeZoneCubit>().zoneFor(elder.elderId);
    final center = GeoPoint(zone.centerLat, zone.centerLng);

    return RafiqMeshScaffold(
      body: Column(
        children: [
          FamilyPortalHeader(
            title: l10n.homeAddressLabel,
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
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.locationPrivacyBannerTitle,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: c.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                l10n.locationPrivacyBannerSub,
                                style: TextStyle(
                                  fontSize: 12,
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
                  const SizedBox(height: 14),
                  RafiqMapView(
                    center: center,
                    zoom: 15.6,
                    height: 244,
                    showMyLocationDot: true,
                    onTapLatLng: (point) => _saveHomeCoordinates(
                      context,
                      elderId: elder.elderId,
                      currentZone: zone,
                      point: point,
                    ),
                    markers: [
                      RafiqMapMarker(
                        id: 'saved_home_pin',
                        point: center,
                        title: l10n.isArabic ? 'موقع المنزل المحفوظ' : 'Saved Home',
                        subtitle: zone.homeAddress,
                        color: c.success,
                        isHome: true,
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
                        l10n.isArabic ? 'موقع المنزل المحفوظ' : 'Saved Home',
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
                        Text(
                          l10n.isArabic
                              ? 'موقع المنزل المسجّل'
                              : 'Registered Home Address',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: c.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.digits(zone.homeAddress),
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          l10n.digits(zone.lastSeen(isArabic: l10n.isArabic)),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: c.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.isArabic
                              ? 'الإحداثيات المحفوظة: ${zone.centerLat.toStringAsFixed(4)}، ${zone.centerLng.toStringAsFixed(4)} · اضغط على الخريطة لتحريك الدبوس'
                              : 'Saved coordinates: ${zone.centerLat.toStringAsFixed(4)}, ${zone.centerLng.toStringAsFixed(4)} · Tap map to move pin',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: c.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: c.successSurface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: c.successBorder),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.home_rounded, color: c.success),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l10n.isArabic
                                          ? 'العنوان مفعّل للعودة'
                                          : 'Address Active for Way Home',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        color: c.success,
                                      ),
                                    ),
                                    Text(
                                      l10n.isArabic
                                          ? 'يُشغّل ميزة «ساعدني أرجع للبيت» ويرشد والدك صوتياً لهذا العنوان'
                                          : 'Powers "Help Me Find Way Home" foreground voice guidance',
                                      style: TextStyle(
                                        fontSize: 12.5,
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
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    key: const Key('use_current_gps_home_btn'),
                    onPressed: () => _useCurrentGpsForHome(
                      context,
                      elderId: elder.elderId,
                      currentZone: zone,
                    ),
                    icon: const Icon(Icons.my_location_rounded),
                    label: Text(
                      l10n.isArabic
                          ? 'تحديد موقع المنزل بموقعي الحالي (GPS)'
                          : 'Use My Current GPS Location',
                    ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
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

class _EditHomeAddressDialog extends StatefulWidget {
  const _EditHomeAddressDialog({required this.initialAddress});

  final String initialAddress;

  @override
  State<_EditHomeAddressDialog> createState() => _EditHomeAddressDialogState();
}

class _EditHomeAddressDialogState extends State<_EditHomeAddressDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialAddress);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.famUpdateHomeBtn),
      content: TextField(
        controller: _ctrl,
        decoration: InputDecoration(labelText: l10n.homeAddressLabel),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text.trim()),
          child: Text(l10n.saveChangesBtn),
        ),
      ],
    );
  }
}
