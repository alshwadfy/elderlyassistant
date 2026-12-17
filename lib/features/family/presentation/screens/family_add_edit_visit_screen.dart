import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/utils/arabic_digits.dart';
import '../../../../core/utils/date_formatters.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../healthcare/domain/entities/visit_plan_entity.dart';
import '../../../healthcare/presentation/cubit/healthcare_cubits.dart';
import '../cubit/family_cubits.dart';
import 'family_portal_header.dart';

/// Add / Edit Medical Visit (`223:3805` `إضافة / تعديل زيارة طبية`)
/// Syncs directly with `VisitsCubit` (`HealthcareRepository`), updating Elder's `NextVisitScreen` live!
class FamilyAddEditVisitScreen extends StatefulWidget {
  const FamilyAddEditVisitScreen({super.key, this.existingVisit});

  final VisitPlanEntity? existingVisit;

  @override
  State<FamilyAddEditVisitScreen> createState() =>
      _FamilyAddEditVisitScreenState();
}

class _FamilyAddEditVisitScreenState extends State<FamilyAddEditVisitScreen> {
  final TapThrottle _throttle = TapThrottle();
  late final TextEditingController _doctorCtrl;
  late final TextEditingController _specialtyCtrl;
  late final TextEditingController _customHospitalCtrl;
  late final TextEditingController _dateCtrl;
  late final TextEditingController _timeCtrl;
  late final TextEditingController _noteCtrl;

  late String _selectedHospitalId;
  late String _selectedCompanionName;

  @override
  void initState() {
    super.initState();
    final v = widget.existingVisit;
    final defaultDate = DateTime.now().add(const Duration(days: 7));
    _doctorCtrl = TextEditingController(text: v?.doctorName ?? 'د. كريم منصور');
    _specialtyCtrl = TextEditingController(text: v?.specialty ?? 'القلب');
    _customHospitalCtrl = TextEditingController(
      text: v?.hospitalName ?? '',
    );
    _dateCtrl = TextEditingController(
      text:
          v?.dateLabelAr ??
          '${defaultDate.year}-${defaultDate.month.toString().padLeft(2, '0')}-${defaultDate.day.toString().padLeft(2, '0')}',
    );
    _timeCtrl = TextEditingController(text: v?.timeLabelAr ?? '10:30 ص');
    _noteCtrl = TextEditingController(
      text: v?.familyNote ?? 'إحضار نتائج الفحوصات وقائمة الأدوية الحالية.',
    );
    _selectedHospitalId = v?.doctorId ?? 'hosp_agami';
    _selectedCompanionName = v?.companionName ?? 'فاطمة';
  }

  @override
  void dispose() {
    _doctorCtrl.dispose();
    _specialtyCtrl.dispose();
    _customHospitalCtrl.dispose();
    _dateCtrl.dispose();
    _timeCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  DateTime _parseVisitDateTime(String dateRaw, String timeRaw) {
    final fallback = DateTime.now().add(const Duration(days: 7));
    final asciiDate = ArabicDigits.toWesternDigits(dateRaw.trim());
    final asciiTime = ArabicDigits.toWesternDigits(timeRaw.trim()).toLowerCase();

    var year = fallback.year;
    var month = fallback.month;
    var day = fallback.day;

    final isoParsed = DateTime.tryParse(asciiDate);
    if (isoParsed != null) {
      year = isoParsed.year;
      month = isoParsed.month;
      day = isoParsed.day;
    } else {
      final dmy = RegExp(r'^(\d{1,2})[/\-](\d{1,2})[/\-](\d{4})$')
          .firstMatch(asciiDate);
      if (dmy != null) {
        day = int.tryParse(dmy.group(1)!) ?? day;
        month = int.tryParse(dmy.group(2)!) ?? month;
        year = int.tryParse(dmy.group(3)!) ?? year;
      }
    }

    var hour = 10;
    var minute = 30;
    final tm = RegExp(r'(\d{1,2})(?::(\d{2}))?').firstMatch(asciiTime);
    if (tm != null) {
      hour = int.tryParse(tm.group(1)!) ?? 10;
      minute = int.tryParse(tm.group(2) ?? '0') ?? 0;
      final isPm = asciiTime.contains('م') || asciiTime.contains('pm');
      final isAm = asciiTime.contains('ص') || asciiTime.contains('am');
      if (isPm && hour < 12) hour += 12;
      if (isAm && hour == 12) hour = 0;
    }
    return DateTime(
      year,
      month.clamp(1, 12),
      day.clamp(1, 31),
      hour.clamp(0, 23),
      minute.clamp(0, 59),
    );
  }

  void _save() {
    _throttle.run(() {
      final l10n = context.l10n;
      final doctor = _doctorCtrl.text.trim();
      if (doctor.isEmpty) {
        VibrationService.of(context).warning();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.errNameRequired)));
        return;
      }

      final activeElder = context.read<SelectedElderCubit>().state.activeElder;
      final hospitals = context
          .read<HospitalsCubit>()
          .allSavedHospitals
          .where(
            (h) =>
                activeElder.elderId.isEmpty ||
                h.elderId == activeElder.elderId ||
                h.elderId.isEmpty,
          )
          .toList(growable: false);
      final hosp =
          hospitals
              .where((h) => h.providerId == _selectedHospitalId)
              .firstOrNull ??
          hospitals.firstOrNull;
      final hospitalId = hosp?.providerId ?? 'hosp_custom';
      final hospitalName = hosp?.name ??
          (_customHospitalCtrl.text.trim().isNotEmpty
              ? _customHospitalCtrl.text.trim()
              : (l10n.isArabic ? 'عيادة خارجية' : 'Outpatient Clinic'));
      final hospitalAddress = hosp?.address ?? activeElder.homeAddress;

      final contacts = context.read<FamilyContactsCubit>().state;
      final companion =
          contacts
              .where((c) => _selectedCompanionName.contains(c.name))
              .firstOrNull ??
          contacts.firstOrNull;

      final parsedDt = _parseVisitDateTime(_dateCtrl.text, _timeCtrl.text);
      final dateStr = _dateCtrl.text.trim().isEmpty
          ? DateFormatters.formatShortDate(parsedDt, isArabic: true)
          : _dateCtrl.text.trim();
      final timeStr = _timeCtrl.text.trim().isEmpty
          ? DateFormatters.formatTime(parsedDt, isArabic: true)
          : _timeCtrl.text.trim();

      final visitsCubit = context.read<VisitsCubit>();
      VibrationService.of(context).confirm();

      if (widget.existingVisit != null) {
        visitsCubit.updateVisit(
          widget.existingVisit!.copyWith(
            doctorId: hospitalId,
            doctorName: doctor,
            hospitalName: hospitalName,
            specialty: _specialtyCtrl.text.trim().isEmpty
                ? 'عام'
                : _specialtyCtrl.text.trim(),
            dateTime: parsedDt,
            dateLabelAr: dateStr,
            dateLabelEn: dateStr,
            timeLabelAr: timeStr,
            timeLabelEn: DateFormatters.formatTime(parsedDt, isArabic: false),
            address: hospitalAddress,
            companionName: companion?.name ?? _selectedCompanionName,
            companionRelation:
                '${companion?.relation ?? "الابنة"} · المرافق المحدد',
            companionPhone: companion?.phone ?? '+20 10 1234 5678',
            familyNote: _noteCtrl.text.trim(),
          ),
        );
      } else {
        visitsCubit.addVisit(
          VisitPlanEntity(
            appointmentId: 'visit_${DateTime.now().microsecondsSinceEpoch}',
            elderId: activeElder.elderId.isEmpty
                ? 'elder_nadia'
                : activeElder.elderId,
            elderName: activeElder.name,
            doctorId: hospitalId,
            doctorName: doctor,
            doctorType: _specialtyCtrl.text.trim(),
            hospitalName: hospitalName,
            department: 'العيادات الخارجية',
            specialty: _specialtyCtrl.text.trim().isEmpty
                ? 'عام'
                : _specialtyCtrl.text.trim(),
            dateTime: parsedDt,
            dateLabelAr: dateStr,
            dateLabelEn: dateStr,
            timeLabelAr: timeStr,
            timeLabelEn: DateFormatters.formatTime(parsedDt, isArabic: false),
            address: hospitalAddress,
            companionName: companion?.name ?? _selectedCompanionName,
            companionRelation:
                '${companion?.relation ?? "الابنة"} · المرافق المحدد',
            companionPhone: companion?.phone ?? '+20 10 1234 5678',
            familyNote: _noteCtrl.text.trim(),
            status: VisitStatus.upcoming,
          ),
        );
      }
      Navigator.of(context).maybePop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final isEditing = widget.existingVisit != null;
    final activeElder = context.watch<SelectedElderCubit>().state.activeElder;
    context.watch<HospitalsCubit>();
    final hospitals = context
        .read<HospitalsCubit>()
        .allSavedHospitals
        .where(
          (h) =>
              activeElder.elderId.isEmpty ||
              h.elderId == activeElder.elderId ||
              h.elderId.isEmpty,
        )
        .toList(growable: false);
    final contacts = context.watch<FamilyContactsCubit>().state;

    return RafiqMeshScaffold(
      body: Column(
        children: [
          FamilyPortalHeader(
            title: isEditing ? l10n.famEditVisitTitle : l10n.famAddVisitTitle,
            subtitle: l10n.nextVisitSub,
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
                      l10n.hospitalsBtn,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (hospitals.isNotEmpty)
                      DropdownButtonFormField<String>(
                        initialValue:
                            hospitals.any(
                              (h) => h.providerId == _selectedHospitalId,
                            )
                            ? _selectedHospitalId
                            : hospitals.first.providerId,
                        items: hospitals
                            .map(
                              (h) => DropdownMenuItem(
                                value: h.providerId,
                                child: Text(h.name),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            setState(() => _selectedHospitalId = v);
                          }
                        },
                      )
                    else
                      TextField(
                        key: const Key('visit_custom_hospital_field'),
                        controller: _customHospitalCtrl,
                        decoration: InputDecoration(
                          hintText: l10n.isArabic
                              ? 'اسم المستشفى أو العيادة'
                              : 'Hospital or Clinic Name',
                          prefixIcon: const Icon(Icons.local_hospital_outlined),
                        ),
                      ),
                    const SizedBox(height: 14),
                    Text(
                      l10n.famDoctorNameLabel,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _doctorCtrl,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.medical_information_outlined),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      l10n.famSpecialtyLabel,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _specialtyCtrl,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.healing_outlined),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.famVisitDateLabel,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: c.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              TextField(controller: _dateCtrl),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.timeInput,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: c.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              TextField(controller: _timeCtrl),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      l10n.assignedCompanionLabel,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final contact in contacts) ...[
                      SafeTap(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => setState(
                          () => _selectedCompanionName = contact.name,
                        ),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: _selectedCompanionName.contains(contact.name)
                                ? c.primaryContainer
                                : c.surfaceVariant.withValues(alpha: 0.75),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color:
                                  _selectedCompanionName.contains(contact.name)
                                  ? c.primary
                                  : c.cardBorder,
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _selectedCompanionName.contains(contact.name)
                                    ? Icons.radio_button_checked_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                color:
                                    _selectedCompanionName.contains(
                                      contact.name,
                                    )
                                    ? c.primary
                                    : c.textSecondary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  '${contact.name} (${contact.relation})',
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800,
                                    color: c.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      l10n.famVisitNotesLabel,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(controller: _noteCtrl, maxLines: 2),
                    const SizedBox(height: 18),
                    RafiqGradientButton(
                      label: l10n.famSaveVisitBtn,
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
