import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/medicine_scanner_service.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/utils/arabic_digits.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../medications/domain/entities/reminder_entity.dart';
import '../../../medications/presentation/cubit/medications_cubit.dart';
import '../cubit/family_cubits.dart';
import 'family_portal_header.dart';
import 'medicine_box_scanner_screen.dart';

/// Add / Edit Medication & Routine (`1411:12025` `إضافة / تعديل دواء`) for Caregivers:
/// - `مسح علبة الدواء بالكاميرا` -> `MedicineBoxScannerScreen` (4-field OCR + human review banner)
/// - Section 1: Medicine name, strength/dosage, dosage form (`حبوب | شراب | حقنة | قطرة`),
///   dose per intake (`نصف حبة | حبة واحدة | حبتان`)
/// - Section 2: Frequency (`يومياً | يوم بعد يوم | أيام محددة | أسبوعياً`), weekdays,
///   reminder times, and food timing (`بعد الأكل مباشرة | بدون طعام | قبل الأكل بـ 30 دقيقة | أثناء الأكل`)
/// - Section 3: Bottle pill stock + low-stock alert threshold (`5` default)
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
  late final TextEditingController _lowThresholdCtrl;

  late String _selectedElderId;
  late ReminderType _selectedType;
  late String _repeat;
  late String _dosageForm;
  late String _dosePerIntake;
  late String _mealTiming;
  late List<String> _selectedWeekdays;
  int? _durationDays;
  bool _showOcrReviewBanner = false;

  static const List<(String key, String ar, String en)> _forms = [
    ('tablet', 'حبوب', 'Tablets'),
    ('capsule', 'كبسولة', 'Capsules'),
    ('syrup', 'شراب', 'Syrup'),
    ('injection', 'حقنة', 'Injection'),
    ('drops', 'قطرة', 'Drops'),
  ];

  static const List<(String ar, String en)> _doseCounts = [
    ('نصف حبة', 'Half pill'),
    ('حبة واحدة', '1 pill'),
    ('حبتان', '2 pills'),
  ];

  static const List<String> _frequencies = [
    'يومياً',
    'يوم بعد يوم',
    'أيام محددة',
    'أسبوعياً',
  ];

  static const List<String> _weekdays = [
    'السبت',
    'الأحد',
    'الإثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
  ];

  static const List<String> _mealOptions = [
    'بعد الأكل مباشرة',
    'بدون طعام (معدة فارغة)',
    'قبل الأكل بـ 30 دقيقة',
    'أثناء الأكل (وسط الوجبة)',
  ];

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
    _lowThresholdCtrl = TextEditingController(
      text: (existing?.lowStockThreshold ?? 5).toString(),
    );

    String fallbackElder = 'elder_nadia';
    try {
      fallbackElder = context.read<SelectedElderCubit>().state.selectedElderId;
    } catch (_) {}

    _selectedElderId = existing?.elderId ?? fallbackElder;
    _selectedType = existing?.type == ReminderType.otherMedication
        ? ReminderType.medication
        : (existing?.type ?? ReminderType.medication);
    _repeat = _frequencies.contains(existing?.repeatPattern)
        ? existing!.repeatPattern
        : 'يومياً';
    _dosageForm = existing?.dosageForm ?? 'tablet';
    _dosePerIntake = existing?.dosePerIntake ?? 'حبة واحدة';
    _mealTiming = existing?.mealTiming ?? 'بعد الأكل مباشرة';
    _selectedWeekdays = List<String>.from(existing?.selectedWeekdays ?? const []);
    _durationDays = existing?.durationDays;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _timeCtrl.dispose();
    _dosageCtrl.dispose();
    _stockCtrl.dispose();
    _lowThresholdCtrl.dispose();
    super.dispose();
  }

  Future<void> _openScanner() async {
    final result = await Navigator.of(context).push<MedicineBoxScanResult>(
      MaterialPageRoute(builder: (_) => const MedicineBoxScannerScreen()),
    );
    if (!mounted || result == null || !result.detected) return;
    setState(() {
      if (result.displayName.isNotEmpty) {
        _titleCtrl.text = result.displayName;
      }
      if ((result.strength ?? '').isNotEmpty) {
        _dosageCtrl.text = result.strength!;
      }
      if (_forms.any((f) => f.$1 == result.form)) {
        _dosageForm = result.form;
      }
      if (result.pillsPerBox != null) {
        _stockCtrl.text = result.pillsPerBox.toString();
      }
      _selectedType = ReminderType.medication;
      _showOcrReviewBanner = true;
    });
  }

  DateTime _parseScheduledTime(String raw, DateTime? fallbackDate) {
    final now = DateTime.now();
    final base = fallbackDate ?? now;
    final normalized = ArabicDigits.toWesternDigits(raw).trim().toLowerCase();
    final match = RegExp(r'(\d{1,2})\s*:\s*(\d{2})').firstMatch(normalized);
    if (match == null) {
      return DateTime(base.year, base.month, base.day, 8, 0);
    }
    var hour = int.tryParse(match.group(1) ?? '') ?? 8;
    final minute = (int.tryParse(match.group(2) ?? '') ?? 0).clamp(0, 59);
    final isPm = normalized.contains('pm') || normalized.contains('م');
    final isAm = normalized.contains('am') || normalized.contains('ص');
    if (isPm && hour < 12) hour += 12;
    if (isAm && hour == 12) hour = 0;
    hour = hour.clamp(0, 23);
    return DateTime(base.year, base.month, base.day, hour, minute);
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
      final selectedElder = context.read<SelectedElderCubit>().state.activeElder;
      final elder = elders.isEmpty
          ? selectedElder
          : elders.firstWhere(
              (e) => e.elderId == _selectedElderId,
              orElse: () => elders.first,
            );

      final timeRaw = _timeCtrl.text.trim().isEmpty
          ? '08:00 ص'
          : _timeCtrl.text.trim();
      final scheduledTime = _parseScheduledTime(
        timeRaw,
        widget.existingReminder?.scheduledTime,
      );
      final parsedStock = int.tryParse(
        ArabicDigits.toWesternDigits(_stockCtrl.text.trim()),
      );
      final parsedThreshold =
          int.tryParse(
            ArabicDigits.toWesternDigits(_lowThresholdCtrl.text.trim()),
          ) ??
          5;
      final composedInstructions = _selectedType == ReminderType.medication
          ? '$_dosePerIntake · $_mealTiming'
          : null;

      final cubit = context.read<MedicationsCubit>();
      if (widget.existingReminder != null) {
        cubit.updateReminder(
          widget.existingReminder!.copyWith(
            elderId: elder.elderId,
            elderName: elder.name,
            type: _selectedType,
            title: title,
            scheduledTime: scheduledTime,
            timeLabelAr: timeRaw,
            timeLabelEn: timeRaw,
            repeatPattern: _repeat,
            durationDays: _durationDays,
            dosage: _dosageCtrl.text.trim().isEmpty
                ? null
                : _dosageCtrl.text.trim(),
            instructions: composedInstructions,
            remainingPills: _selectedType == ReminderType.medication
                ? (parsedStock ?? widget.existingReminder!.remainingPills)
                : null,
            dosageForm: _dosageForm,
            dosePerIntake: _dosePerIntake,
            mealTiming: _mealTiming,
            lowStockThreshold: parsedThreshold.clamp(1, 50),
            selectedWeekdays: _selectedWeekdays,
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
            scheduledTime: scheduledTime,
            timeLabelAr: timeRaw,
            timeLabelEn: timeRaw,
            repeatPattern: _repeat,
            status: ReminderStatus.pending,
            durationDays: _durationDays,
            dosage: _dosageCtrl.text.trim().isEmpty
                ? null
                : _dosageCtrl.text.trim(),
            instructions: composedInstructions,
            startDate: DateTime(
              scheduledTime.year,
              scheduledTime.month,
              scheduledTime.day,
            ),
            remainingPills: _selectedType == ReminderType.medication
                ? parsedStock
                : null,
            dosageForm: _dosageForm,
            dosePerIntake: _dosePerIntake,
            mealTiming: _mealTiming,
            lowStockThreshold: parsedThreshold.clamp(1, 50),
            selectedWeekdays: _selectedWeekdays,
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
            subtitle: l10n.isArabic
                ? 'يُزامن تلقائياً للوالد'
                : 'Syncs automatically to parent',
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedButton.icon(
                    key: const Key('open_medicine_scanner_btn'),
                    onPressed: _openScanner,
                    style: OutlinedButton.styleFrom(
                      backgroundColor: c.surface,
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                      side: BorderSide(color: c.primary, width: 1.5),
                    ),
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: Text(
                      l10n.scanMedBoxBtn,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  if (_showOcrReviewBanner) ...[
                    const SizedBox(height: 10),
                    Container(
                      key: const Key('ocr_review_banner'),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: c.warningSurface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: c.warning.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Text(
                        l10n.isArabic
                            ? 'تم استخراج البيانات — يرجى المراجعة وتحديد مواعيد الجرعات قبل الحفظ'
                            : 'Box fields extracted — please review and set schedule before saving',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  RafiqFrostedCard(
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
                        if (elders.isNotEmpty)
                          DropdownButtonFormField<String>(
                            initialValue:
                                elders.any((e) => e.elderId == _selectedElderId)
                                ? _selectedElderId
                                : elders.first.elderId,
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
                          )
                        else
                          Text(
                            l10n.isArabic
                                ? 'لا يوجد والد مرتبط حالياً'
                                : 'No linked senior yet',
                            style: TextStyle(color: c.textSecondary),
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
                            (
                              value: ReminderType.activity,
                              label: l10n.catActivity,
                            ),
                            (
                              value: ReminderType.routine,
                              label: l10n.catRoutine,
                            ),
                          ],
                          onChanged: (t) => setState(() => _selectedType = t),
                        ),
                        const SizedBox(height: 14),
                        _SectionHeader(
                          number: '1',
                          title: l10n.isArabic
                              ? 'الدواء والنوع والجرعة'
                              : 'Medicine, Form & Dose',
                        ),
                        const SizedBox(height: 8),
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
                                ? 'على سبيل المثال: ميتفورمين · 500 ملغ'
                                : 'e.g. Glucophage · 500 mg',
                          ),
                        ),
                        const SizedBox(height: 12),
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
                                ? 'التركيز (مثال: 500 ملغ)'
                                : 'Strength (e.g. 500 mg)',
                          ),
                        ),
                        if (_selectedType == ReminderType.medication) ...[
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final f in _forms)
                                ChoiceChip(
                                  label: Text(l10n.isArabic ? f.$2 : f.$3),
                                  selected: _dosageForm == f.$1,
                                  onSelected: (_) =>
                                      setState(() => _dosageForm = f.$1),
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final d in _doseCounts)
                                ChoiceChip(
                                  label: Text(l10n.isArabic ? d.$1 : d.$2),
                                  selected: _dosePerIntake == d.$1,
                                  onSelected: (_) =>
                                      setState(() => _dosePerIntake = d.$1),
                                ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 16),
                        _SectionHeader(
                          number: '2',
                          title: l10n.isArabic
                              ? 'التكرار ومواعيد التذكير'
                              : 'Frequency & Reminder Times',
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final freq in _frequencies)
                              ChoiceChip(
                                label: Text(freq),
                                selected: _repeat == freq,
                                onSelected: (_) => setState(() => _repeat = freq),
                              ),
                          ],
                        ),
                        if (_repeat == 'أيام محددة' || _repeat == 'أسبوعياً') ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final day in _weekdays)
                                FilterChip(
                                  label: Text(day),
                                  selected: _selectedWeekdays.contains(day),
                                  onSelected: (sel) {
                                    setState(() {
                                      if (sel) {
                                        _selectedWeekdays.add(day);
                                      } else {
                                        _selectedWeekdays.remove(day);
                                      }
                                    });
                                  },
                                ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 12),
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
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final preset in ['8:00 ص', '1:30 م', '8:00 م'])
                              ActionChip(
                                label: Text(l10n.digits(preset)),
                                onPressed: () =>
                                    setState(() => _timeCtrl.text = preset),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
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
                        if (_selectedType == ReminderType.medication) ...[
                          const SizedBox(height: 14),
                          Text(
                            l10n.isArabic
                                ? 'توقيت الدواء مع الطعام'
                                : 'Meal Timing',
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
                              for (final meal in _mealOptions)
                                ChoiceChip(
                                  label: Text(meal),
                                  selected: _mealTiming == meal,
                                  onSelected: (_) =>
                                      setState(() => _mealTiming = meal),
                                ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          _SectionHeader(
                            number: '3',
                            title: l10n.isArabic
                                ? 'مخزون الحبوب وتنبيه النفاذ'
                                : 'Bottle Stock & Low-Stock Alert',
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _stockCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(
                                    labelText: l10n.isArabic
                                        ? 'الكمية بالعبوة'
                                        : 'Pills in Box',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  controller: _lowThresholdCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(
                                    labelText: l10n.isArabic
                                        ? 'تنبيه عند تبقّي'
                                        : 'Alert at',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 18),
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
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.number, required this.title});

  final String number;
  final String title;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    return Row(
      children: [
        CircleAvatar(
          radius: 13,
          backgroundColor: c.primary,
          child: Text(
            number,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: c.primary,
          ),
        ),
      ],
    );
  }
}
