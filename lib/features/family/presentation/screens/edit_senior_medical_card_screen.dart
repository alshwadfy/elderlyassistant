import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../domain/entities/family_portal_models.dart';
import '../cubit/family_cubits.dart';
import 'family_portal_header.dart';

/// Edit Senior Medical Card (`1411:12438` `تعديل الملف الطبي للوالد`):
/// - Blood type selector
/// - Allergy severity (`خطورة عالية | خطورة متوسطة | خطورة خفيفة`)
/// - Accessibility Care Profile selector (`largeTextVoice`, `hearingImpairment`, `lowVision`, `motorSupport`)
/// - Multi-Doctor `1:N` CRUD (`+ إضافة طبيب آخر`, edit, delete)
class EditSeniorMedicalCardScreen extends StatefulWidget {
  const EditSeniorMedicalCardScreen({super.key, required this.profile});

  final SeniorMedicalProfile profile;

  @override
  State<EditSeniorMedicalCardScreen> createState() =>
      _EditSeniorMedicalCardScreenState();
}

class _EditSeniorMedicalCardScreenState
    extends State<EditSeniorMedicalCardScreen> {
  final TapThrottle _throttle = TapThrottle();
  static const List<String> _bloodTypes = [
    'O+',
    'O-',
    'A+',
    'A-',
    'B+',
    'B-',
    'AB+',
    'AB-',
  ];

  late String _bloodType;
  late AllergySeverity _allergySeverity;
  final Map<String, AllergySeverity> _perAllergySeverity = {};
  late AccessibilityCareProfile _careProfile;
  late List<TreatingDoctorItem> _doctors;
  late final TextEditingController _allergiesCtrl;
  late final TextEditingController _chronicCtrl;
  late final TextEditingController _notesCtrl;

  @override
  void initState() {
    super.initState();
    _bloodType = widget.profile.bloodType.trim().isNotEmpty
        ? widget.profile.bloodType.trim()
        : 'O+';
    _allergySeverity =
        widget.profile.effectiveAllergies.firstOrNull?.severity ??
        AllergySeverity.high;
    for (final item in widget.profile.effectiveAllergies) {
      _perAllergySeverity[item.name] = item.severity;
    }
    _careProfile = widget.profile.careProfile;
    _doctors = List<TreatingDoctorItem>.from(widget.profile.effectiveDoctors);
    _allergiesCtrl = TextEditingController(
      text: widget.profile.effectiveAllergies.map((a) => a.name).join('، '),
    );
    _chronicCtrl = TextEditingController(
      text: widget.profile.chronicConditions.join('، '),
    );
    _notesCtrl = TextEditingController(text: widget.profile.emergencyNotes);
  }

  @override
  void dispose() {
    _allergiesCtrl.dispose();
    _chronicCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  List<String> _splitTags(String raw) {
    return raw
        .split(RegExp(r'[,،\n]'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList(growable: false);
  }

  Future<void> _openDoctorDialog({TreatingDoctorItem? existing, int? index}) async {
    final saved = await showDialog<TreatingDoctorItem>(
      context: context,
      builder: (_) => _DoctorEditorDialog(
        existing: existing,
        defaultIsPrimary: _doctors.isEmpty,
      ),
    );

    if (saved != null && mounted) {
      setState(() {
        if (index != null) {
          _doctors[index] = saved;
        } else {
          _doctors.add(saved);
        }
      });
    }
  }

  void _save() {
    _throttle.run(() {
      VibrationService.of(context).confirm();
      final caregiverName = context.read<AuthCubit>().state.userName;
      final allergyNames = _splitTags(_allergiesCtrl.text);
      final allergyItems = allergyNames
          .map(
            (name) => AllergyItem(
              name: name,
              severity: _perAllergySeverity[name] ?? _allergySeverity,
            ),
          )
          .toList(growable: false);
      final primaryDoc =
          _doctors.where((d) => d.isPrimary).firstOrNull ?? _doctors.firstOrNull;

      final updated = widget.profile.copyWith(
        bloodType: _bloodType,
        allergies: allergyNames,
        allergyItems: allergyItems,
        chronicConditions: _splitTags(_chronicCtrl.text),
        doctors: List<TreatingDoctorItem>.unmodifiable(_doctors),
        doctorName: primaryDoc?.name ?? '',
        doctorSpecialty: primaryDoc?.specialty ?? '',
        doctorPhone: primaryDoc?.phone ?? '',
        careProfile: _careProfile,
        emergencyNotes: _notesCtrl.text.trim(),
        updatedAtAr: 'آخر تحديث: الآن · بواسطة $caregiverName',
        updatedAtEn: 'Last updated: Just now · by $caregiverName',
      );
      context.read<SeniorMedicalCardCubit>().updateProfile(updated);
      Navigator.of(context).maybePop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;

    return RafiqMeshScaffold(
      body: Column(
        children: [
          FamilyPortalHeader(
            title: l10n.famEditMedicalCardTitle,
            subtitle: l10n.isArabic
                ? 'تزامن فوري مع الوالد'
                : 'Syncs live to parent device',
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
              child: RafiqFrostedCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.famBloodTypeLabel,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final bt in _bloodTypes)
                          ChoiceChip(
                            label: Text(
                              bt,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: _bloodType == bt
                                    ? Colors.white
                                    : c.textPrimary,
                              ),
                            ),
                            selected: _bloodType == bt,
                            selectedColor: c.emergency,
                            showCheckmark: false,
                            onSelected: (_) {
                              VibrationService.of(context).tap();
                              setState(() => _bloodType = bt);
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      l10n.famAllergiesLabel,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _allergiesCtrl,
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final sev in AllergySeverity.values)
                          ChoiceChip(
                            label: Text(sev.label(isArabic: l10n.isArabic)),
                            selected: _allergySeverity == sev,
                            onSelected: (_) => setState(() {
                              _allergySeverity = sev;
                            }),
                          ),
                      ],
                    ),
                    if (_splitTags(_allergiesCtrl.text).length > 1) ...[
                      const SizedBox(height: 8),
                      for (final tag in _splitTags(_allergiesCtrl.text))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  tag,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: c.textPrimary,
                                  ),
                                ),
                              ),
                              DropdownButton<AllergySeverity>(
                                value:
                                    _perAllergySeverity[tag] ?? _allergySeverity,
                                underline: const SizedBox.shrink(),
                                items: [
                                  for (final sev in AllergySeverity.values)
                                    DropdownMenuItem(
                                      value: sev,
                                      child: Text(
                                        sev.label(isArabic: l10n.isArabic),
                                      ),
                                    ),
                                ],
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(
                                      () => _perAllergySeverity[tag] = val,
                                    );
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                    ],
                    const SizedBox(height: 14),
                    Text(
                      l10n.famChronicLabel,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(controller: _chronicCtrl),
                    const SizedBox(height: 14),
                    Text(
                      l10n.isArabic
                          ? 'ملف المساعدة وسهولة الاستخدام'
                          : 'Accessibility Care Profile',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final prof in AccessibilityCareProfile.values)
                          ChoiceChip(
                            label: Text(prof.title(isArabic: l10n.isArabic)),
                            selected: _careProfile == prof,
                            onSelected: (_) =>
                                setState(() => _careProfile = prof),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          l10n.isArabic
                              ? 'الأطباء المعالجون (${l10n.digits(_doctors.length)})'
                              : 'Treating Doctors (${_doctors.length})',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        TextButton.icon(
                          key: const Key('add_doctor_btn'),
                          onPressed: () => _openDoctorDialog(),
                          icon: const Icon(Icons.add_rounded),
                          label: Text(
                            l10n.isArabic
                                ? '+ إضافة طبيب آخر'
                                : '+ Add Doctor',
                          ),
                        ),
                      ],
                    ),
                    for (var i = 0; i < _doctors.length; i++)
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: c.surfaceVariant,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: c.cardBorder),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _doctors[i].name,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: c.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    '${_doctors[i].specialty} · ${_doctors[i].phone}',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: c.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: l10n.editBtn,
                              onPressed: () => _openDoctorDialog(
                                existing: _doctors[i],
                                index: i,
                              ),
                              icon: Icon(
                                Icons.edit_outlined,
                                color: c.primary,
                              ),
                            ),
                            if (_doctors.length > 1)
                              IconButton(
                                tooltip: l10n.deleteBtn,
                                onPressed: () =>
                                    setState(() => _doctors.removeAt(i)),
                                icon: Icon(
                                  Icons.delete_outline_rounded,
                                  color: c.emergency,
                                ),
                              ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 12),
                    Text(
                      l10n.famVisitNotesLabel,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(controller: _notesCtrl, maxLines: 2),
                    const SizedBox(height: 18),
                    RafiqGradientButton(
                      label: l10n.famSaveMedicalCardBtn,
                      icon: Icons.check_circle_outline_rounded,
                      onPressed: _save,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DoctorEditorDialog extends StatefulWidget {
  const _DoctorEditorDialog({
    required this.existing,
    required this.defaultIsPrimary,
  });

  final TreatingDoctorItem? existing;
  final bool defaultIsPrimary;

  @override
  State<_DoctorEditorDialog> createState() => _DoctorEditorDialogState();
}

class _DoctorEditorDialogState extends State<_DoctorEditorDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _specCtrl;
  late final TextEditingController _phoneCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _specCtrl = TextEditingController(
      text: widget.existing?.specialty ?? 'استشاري باطنة',
    );
    _phoneCtrl = TextEditingController(text: widget.existing?.phone ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _specCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final existing = widget.existing;
    return AlertDialog(
      title: Text(
        existing == null
            ? (l10n.isArabic ? 'إضافة طبيب معالج' : 'Add Treating Doctor')
            : (l10n.isArabic ? 'تعديل بيانات الطبيب' : 'Edit Doctor'),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('doctor_dialog_name'),
              controller: _nameCtrl,
              decoration: InputDecoration(
                labelText: l10n.famDoctorNameLabel,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('doctor_dialog_specialty'),
              controller: _specCtrl,
              decoration: InputDecoration(
                labelText: l10n.famSpecialtyLabel,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('doctor_dialog_phone'),
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: l10n.phoneLabel,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        ElevatedButton(
          key: const Key('doctor_dialog_save'),
          onPressed: () {
            if (_nameCtrl.text.trim().isEmpty) return;
            Navigator.of(context).pop(
              TreatingDoctorItem(
                doctorId:
                    existing?.doctorId ??
                    'doc_${DateTime.now().microsecondsSinceEpoch}',
                name: _nameCtrl.text.trim(),
                specialty: _specCtrl.text.trim(),
                phone: _phoneCtrl.text.trim().isEmpty
                    ? '0100-456-7890'
                    : _phoneCtrl.text.trim(),
                isPrimary: existing?.isPrimary ?? widget.defaultIsPrimary,
              ),
            );
          },
          child: Text(l10n.saveChangesBtn),
        ),
      ],
    );
  }
}
