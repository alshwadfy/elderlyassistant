import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/utils/arabic_digits.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../medications/domain/entities/reminder_entity.dart';
import '../../../medications/presentation/cubit/medications_cubit.dart';
import '../cubit/family_cubits.dart';
import 'family_portal_header.dart';

/// Add / Edit Reminder (`223:4313` `إضافة / تعديل دواء`) for Caregivers:
/// Supports both creating new reminders and editing existing reminders + pill stock count!
class FamilyAddReminderScreen extends StatefulWidget {
  const FamilyAddReminderScreen({super.key, this.existingReminder});

  final ReminderEntity? existingReminder;

  @override
  State<FamilyAddReminderScreen> createState() =>
      _FamilyAddReminderScreenState();
}

class _FamilyAddReminderScreenState extends State<FamilyAddReminderScreen> {
  final TapThrottle _throttle = TapThrottle();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _timeCtrl;
  late final TextEditingController _dosageCtrl;
  late final TextEditingController _stockCtrl;

  late String _selectedElderId;
  late ReminderType _selectedType;
  late String _repeat;
  int? _durationDays;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingReminder;
    _titleCtrl = TextEditingController(text: existing?.title ?? '');
    _timeCtrl = TextEditingController(text: existing?.timeLabelAr ?? '08:00 ص');
    _dosageCtrl = TextEditingController(text: existing?.dosage ?? '');
    _stockCtrl = TextEditingController(
      text: (existing?.remainingPills ?? 30).toString(),
    );
    _selectedElderId = existing?.elderId ?? 'elder_hassan';
    _selectedType = existing?.type == ReminderType.otherMedication
        ? ReminderType.medication
        : (existing?.type ?? ReminderType.medication);
    _repeat = (existing?.repeatPattern == 'عند اللزوم')
        ? 'عند اللزوم'
        : 'يومياً';
    _durationDays = existing?.durationDays;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _timeCtrl.dispose();
    _dosageCtrl.dispose();
    _stockCtrl.dispose();
    super.dispose();
  }

  void _save() {
    _throttle.run(() {
      final title = _titleCtrl.text.trim();
      if (title.isEmpty) {
        VibrationService.of(context).warning();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.errNameRequired)));
        return;
      }

      VibrationService.of(context).confirm();
      final elders = context.read<LinkedEldersCubit>().state;
      final elder = elders.firstWhere(
        (e) => e.elderId == _selectedElderId,
        orElse: () => elders.first,
      );

      final timeRaw = _timeCtrl.text.trim().isEmpty
          ? '08:00 ص'
          : _timeCtrl.text.trim();
      final parsedStock = int.tryParse(
        ArabicDigits.toWesternDigits(_stockCtrl.text.trim()),
      );

      final cubit = context.read<MedicationsCubit>();
      if (widget.existingReminder != null) {
        cubit.updateReminder(
          widget.existingReminder!.copyWith(
            elderId: elder.elderId,
            elderName: elder.name,
            type: _selectedType,
            title: title,
            timeLabelAr: timeRaw,
            timeLabelEn: timeRaw,
            repeatPattern: _repeat,
            durationDays: _durationDays,
            dosage: _dosageCtrl.text.trim().isEmpty
                ? null
                : _dosageCtrl.text.trim(),
            remainingPills: _selectedType == ReminderType.medication
                ? (parsedStock ?? widget.existingReminder!.remainingPills)
                : null,
          ),
        );
      } else {
        cubit.addReminder(
          ReminderEntity(
            reminderId: 'rem_fam_${DateTime.now().microsecondsSinceEpoch}',
            elderId: elder.elderId,
            elderName: elder.name,
            type: _selectedType,
            title: title,
            scheduledTime: DateTime.now(),
            timeLabelAr: timeRaw,
            timeLabelEn: timeRaw,
            repeatPattern: _repeat,
            status: ReminderStatus.pending,
            durationDays: _durationDays,
            dosage: _dosageCtrl.text.trim().isEmpty
                ? null
                : _dosageCtrl.text.trim(),
            startDate: DateTime.now(),
            remainingPills: _selectedType == ReminderType.medication
                ? parsedStock
                : null,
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
    final elders = context.watch<LinkedEldersCubit>().state;
    final isEditing = widget.existingReminder != null;

    return RafiqMeshScaffold(
      body: Column(
        children: [
          FamilyPortalHeader(
            title: isEditing ? l10n.editBtn : l10n.addReminderScreenTitle,
            subtitle: l10n.addReminderScreenSub,
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
              child: RafiqFrostedCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.selectElderLabel,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedElderId,
                      items: elders
                          .map(
                            (e) => DropdownMenuItem(
                              value: e.elderId,
                              child: Text(
                                '${e.name} · ${l10n.digits(e.age)} ${l10n.isArabic ? "عاماً" : "yrs"}',
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedElderId = val);
                        }
                      },
                    ),
                    const SizedBox(height: 14),
                    Text(
                      l10n.categoryLabel,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    RafiqSegmentedControl<ReminderType>(
                      selected: _selectedType,
                      items: [
                        (value: ReminderType.medication, label: l10n.catMed),
                        (value: ReminderType.activity, label: l10n.catActivity),
                        (value: ReminderType.routine, label: l10n.catRoutine),
                      ],
                      onChanged: (t) => setState(() => _selectedType = t),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      l10n.reminderTitleInput,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _titleCtrl,
                      decoration: InputDecoration(
                        hintText: l10n.isArabic
                            ? 'على سبيل المثال: أسبرين 81 ملغ'
                            : 'e.g. Aspirin 81 mg',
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
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.repeatInput,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: c.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              DropdownButtonFormField<String>(
                                initialValue: _repeat,
                                items: const [
                                  DropdownMenuItem(
                                    value: 'يومياً',
                                    child: Text('يومياً'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'عند اللزوم',
                                    child: Text('عند اللزوم'),
                                  ),
                                ],
                                onChanged: (v) {
                                  if (v != null) setState(() => _repeat = v);
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      l10n.durationLabel,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    RafiqSegmentedControl<int?>(
                      selected: _durationDays == 7 ? 7 : null,
                      items: [
                        (value: null, label: l10n.durationOngoing),
                        (value: 7, label: l10n.durationSevenDays),
                      ],
                      onChanged: (d) => setState(() => _durationDays = d),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      l10n.dosageInstructionsInput,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _dosageCtrl,
                      decoration: InputDecoration(
                        hintText: l10n.isArabic
                            ? 'على سبيل المثال: خذ حبة واحدة مع الماء بعد الإفطار'
                            : 'e.g. Take one tablet with water after breakfast',
                      ),
                    ),
                    if (_selectedType == ReminderType.medication) ...[
                      const SizedBox(height: 14),
                      Text(
                        l10n.isArabic
                            ? 'عدد الحبات المتوفرة في العبوة'
                            : 'Pills Available in Bottle',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: c.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _stockCtrl,
                        keyboardType: TextInputType.number,
                      ),
                    ],
                    const SizedBox(height: 16),
                    RafiqGradientButton(
                      label: isEditing
                          ? l10n.saveChangesBtn
                          : l10n.saveReminderCta,
                      icon: Icons.check_rounded,
                      onPressed: _save,
                    ),
                    const SizedBox(height: 6),
                    Center(
                      child: TextButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        child: Text(l10n.cancel),
                      ),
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
