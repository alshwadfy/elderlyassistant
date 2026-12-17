import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/external_launcher_service.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../auth/domain/entities/auth_session.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../healthcare/domain/entities/hospital_entity.dart';
import '../../../healthcare/presentation/cubit/healthcare_cubits.dart';
import '../cubit/family_cubits.dart';
import 'family_portal_header.dart';

/// Caregiver-Exclusive Saved Hospitals Screen (`المستشفيات المسجّلة للعائلة`):
/// - Approved caregivers add, edit, and delete private hospitals for their linked elder.
/// - Reads unfiltered per-elder hospitals from `HospitalsCubit.allSavedHospitals`.
/// - Uses `FamilyPortalHeader` (no Elder SOS pill) with AR/EN localization & delete confirm.
class FamilySavedHospitalsScreen extends StatelessWidget {
  const FamilySavedHospitalsScreen({super.key});

  void _openAddEditDialog(BuildContext context, {HospitalEntity? existing}) {
    final activeElder = context.read<SelectedElderCubit>().state.activeElder;
    final auth = context.read<AuthCubit>().state;
    final caregiverName =
        auth.role == UserRole.family ? auth.userName : 'فاطمة حسن';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.rafiqColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _HospitalEditorSheet(
        elderId: activeElder.elderId,
        elderName: activeElder.name,
        caregiverName: caregiverName,
        existing: existing,
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    HospitalEntity hosp,
  ) async {
    final l10n = context.l10n;
    final cubit = context.read<HospitalsCubit>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.deleteConfirmTitle),
        content: Text(l10n.deleteConfirmBody(hosp.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: context.rafiqColors.emergency,
            ),
            child: Text(l10n.deleteBtn),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      cubit.deleteHospital(hosp.providerId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final activeElder = context.watch<SelectedElderCubit>().state.activeElder;
    // Watch state for reactivity, then read unfiltered list so Elder search
    // queries never hide hospitals from the Caregiver editor!
    context.watch<HospitalsCubit>();
    final allHospitals = context.read<HospitalsCubit>().allSavedHospitals;
    final elderHospitals = allHospitals
        .where(
          (h) =>
              activeElder.elderId.isEmpty ||
              h.elderId == activeElder.elderId ||
              h.elderId.isEmpty,
        )
        .toList(growable: false);

    return RafiqMeshScaffold(
      body: Column(
        children: [
          FamilyPortalHeader(
            title: l10n.isArabic ? 'المستشفيات المسجّلة' : 'Saved Hospitals',
            subtitle: l10n.isArabic
                ? 'مستشفيات ${activeElder.name} الخاصة (إدارة مقدم الرعاية)'
                : 'Private saved hospitals for ${activeElder.name}',
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: c.primaryContainer,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: c.primary.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.lock_outline_rounded, color: c.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            l10n.isArabic
                                ? 'سجل عائلي خاص بـ ${activeElder.name}: يضيفه ويعدّله مقدم الرعاية فقط، ويظهر لكبير السن للقراءة والاتصال والاتجاهات دون أي اطلاع لمدير النظام.'
                                : 'Private family directory for ${activeElder.name}: managed by caregivers only and visible read-only on the elder device.',
                            style: TextStyle(
                              fontSize: 13.2,
                              fontWeight: FontWeight.w700,
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    key: const Key('open_add_hospital_sheet_btn'),
                    onPressed: () => _openAddEditDialog(context),
                    icon: const Icon(Icons.add_rounded),
                    label: Text(
                      l10n.isArabic
                          ? 'إضافة مستشفى جديد'
                          : 'Add New Hospital',
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (elderHospitals.isEmpty)
                    RafiqFrostedCard(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        l10n.isArabic
                            ? 'لم تُسجّل مستشفيات خاصة لـ ${activeElder.name} بعد. اضغط «إضافة مستشفى جديد» لإضافة المستشفيات المعتمدة لدى العائلة.'
                            : 'No private hospitals saved for ${activeElder.name} yet. Tap "Add New Hospital" to save trusted clinics.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: c.textSecondary,
                        ),
                      ),
                    )
                  else
                    for (final hosp in elderHospitals)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: RafiqFrostedCard(
                          padding: const EdgeInsets.all(16),
                          borderRadius: 20,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.local_hospital_rounded,
                                    color: c.primary,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      hosp.name,
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                        color: c.textPrimary,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    key: Key('edit_hosp_${hosp.providerId}'),
                                    tooltip: l10n.editBtn,
                                    onPressed: () => _openAddEditDialog(
                                      context,
                                      existing: hosp,
                                    ),
                                    icon: Icon(
                                      Icons.edit_outlined,
                                      color: c.primary,
                                    ),
                                  ),
                                  IconButton(
                                    key: Key('delete_hosp_${hosp.providerId}'),
                                    tooltip: l10n.deleteBtn,
                                    onPressed: () =>
                                        _confirmDelete(context, hosp),
                                    icon: Icon(
                                      Icons.delete_outline_rounded,
                                      color: c.emergency,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                hosp.type,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: c.primary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                hosp.address,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: c.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                l10n.isArabic
                                    ? 'الإحداثيات: (${hosp.latitude.toStringAsFixed(4)}, ${hosp.longitude.toStringAsFixed(4)}) · الهاتف: ${hosp.phone}'
                                    : 'Coords: (${hosp.latitude.toStringAsFixed(4)}, ${hosp.longitude.toStringAsFixed(4)}) · Phone: ${hosp.phone}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: c.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: SafeTap(
                                  onTap: () => ExternalLauncherService.of(
                                    context,
                                  ).dialPhone(hosp.phone),
                                  child: Text(
                                    l10n.isArabic
                                        ? '📞 اتصال بالمستشفى'
                                        : '📞 Call Hospital',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: c.success,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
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

class _HospitalEditorSheet extends StatefulWidget {
  const _HospitalEditorSheet({
    required this.elderId,
    required this.elderName,
    required this.caregiverName,
    this.existing,
  });

  final String elderId;
  final String elderName;
  final String caregiverName;
  final HospitalEntity? existing;

  @override
  State<_HospitalEditorSheet> createState() => _HospitalEditorSheetState();
}

class _HospitalEditorSheetState extends State<_HospitalEditorSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _specCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addrCtrl;
  late final TextEditingController _latCtrl;
  late final TextEditingController _lngCtrl;
  late bool _is24hEmergency;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameCtrl = TextEditingController(text: existing?.name ?? '');
    _specCtrl = TextEditingController(
      text: existing != null && existing.specialties.isNotEmpty
          ? existing.specialties.join('، ')
          : 'عيادة القلب، عام',
    );
    _phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    _addrCtrl = TextEditingController(text: existing?.address ?? '');
    _latCtrl = TextEditingController(
      text: (existing?.latitude ?? 31.0982).toStringAsFixed(4),
    );
    _lngCtrl = TextEditingController(
      text: (existing?.longitude ?? 29.7654).toStringAsFixed(4),
    );
    _is24hEmergency = existing?.is24hEmergency ?? false;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _specCtrl.dispose();
    _phoneCtrl.dispose();
    _addrCtrl.dispose();
    _latCtrl.dispose();
    _lngCtrl.dispose();
    super.dispose();
  }

  void _save() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    final specs = _specCtrl.text
        .split(RegExp(r'[,،]'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (_is24hEmergency && !specs.contains('طوارئ 24 ساعة')) {
      specs.add('طوارئ 24 ساعة');
    }
    final lat = double.tryParse(_latCtrl.text.trim()) ?? 31.0982;
    final lng = double.tryParse(_lngCtrl.text.trim()) ?? 29.7654;
    final phone = _phoneCtrl.text.trim().isEmpty
        ? '+20 3 4370 001'
        : _phoneCtrl.text.trim();
    final address = _addrCtrl.text.trim().isEmpty
        ? 'العجمي، الإسكندرية'
        : _addrCtrl.text.trim();

    final cubit = context.read<HospitalsCubit>();
    final existing = widget.existing;
    if (existing == null) {
      cubit.addHospital(
        HospitalEntity(
          providerId: 'hosp_${DateTime.now().millisecondsSinceEpoch}',
          elderId: widget.elderId.isEmpty ? 'elder_nadia' : widget.elderId,
          addedByCaregiverName: widget.caregiverName,
          name: name,
          type: specs.isEmpty ? 'عام' : specs.join(' • '),
          address: address,
          distanceKm: 1.8,
          estimatedMinutes: 6,
          latitude: lat,
          longitude: lng,
          specialties: specs.isEmpty ? const ['عام'] : specs,
          phone: phone,
          is24hEmergency: _is24hEmergency,
        ),
      );
    } else {
      cubit.updateHospital(
        existing.copyWith(
          name: name,
          type: specs.isEmpty ? existing.type : specs.join(' • '),
          address: address,
          latitude: lat,
          longitude: lng,
          specialties: specs.isEmpty ? existing.specialties : specs,
          phone: phone,
          is24hEmergency: _is24hEmergency,
        ),
      );
    }
    VibrationService.of(context).confirm();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final isNew = widget.existing == null;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isNew
                  ? (l10n.isArabic
                        ? 'إضافة مستشفى خاص لـ ${widget.elderName}'
                        : 'Add Private Hospital for ${widget.elderName}')
                  : (l10n.isArabic
                        ? 'تعديل بيانات المستشفى المسجّل'
                        : 'Edit Saved Hospital'),
              style: TextStyle(
                fontSize: 18.5,
                fontWeight: FontWeight.w800,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.isArabic
                  ? 'يظهر هذا المستشفى لـ ${widget.elderName} فقط في شاشة المستشفيات دون نشره لأي مستخدم آخر.'
                  : 'Visible privately to ${widget.elderName} only.',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: c.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key('caregiver_hosp_name_field'),
              controller: _nameCtrl,
              decoration: InputDecoration(
                labelText: l10n.isArabic
                    ? 'اسم المستشفى أو المركز الطبي'
                    : 'Hospital or Clinic Name',
                prefixIcon: const Icon(Icons.local_hospital_rounded),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('caregiver_hosp_specialty_field'),
              controller: _specCtrl,
              decoration: InputDecoration(
                labelText: l10n.isArabic
                    ? 'التخصصات المتابعة (مفصولة بفاصلة)'
                    : 'Specialties (comma-separated)',
                prefixIcon: const Icon(Icons.medical_services_rounded),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('caregiver_hosp_phone_field'),
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: l10n.isArabic
                    ? 'رقم هاتف المستشفى'
                    : 'Hospital Phone Number',
                prefixIcon: const Icon(Icons.phone_rounded),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('caregiver_hosp_address_field'),
              controller: _addrCtrl,
              decoration: InputDecoration(
                labelText: l10n.isArabic ? 'العنوان التفصيلي' : 'Street Address',
                prefixIcon: const Icon(Icons.place_rounded),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('caregiver_hosp_lat_field'),
                    controller: _latCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: l10n.isArabic ? 'خط العرض (Lat)' : 'Latitude',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    key: const Key('caregiver_hosp_lng_field'),
                    controller: _lngCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: l10n.isArabic ? 'خط الطول (Lng)' : 'Longitude',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Material(
              type: MaterialType.transparency,
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _is24hEmergency,
                onChanged: (v) => setState(() => _is24hEmergency = v),
                title: Text(
                  l10n.isArabic ? 'طوارئ 24 ساعة' : '24h Emergency',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const Key('caregiver_save_hospital_btn'),
              onPressed: _save,
              icon: const Icon(Icons.check_rounded),
              label: Text(
                isNew
                    ? (l10n.isArabic ? 'حفظ المستشفى ✓' : 'Save Hospital ✓')
                    : (l10n.isArabic ? 'حفظ التعديلات ✓' : 'Save Changes ✓'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
