import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/utils/date_formatters.dart';
import '../../../../core/widgets/rafiq_emergency_bar.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/rafiq_sky_header.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../emergency/presentation/screens/emergency_screen.dart';
import '../../domain/entities/reminder_entity.dart';
import '../../domain/repositories/medication_repository.dart';
import '../cubit/medications_cubit.dart';

/// My Medicines (`أدويتي`) matching Figma `08_meds.png`.
///
/// Performance & clean-code improvements:
/// - Zero `IntrinsicHeight` in scroll loops.
/// - Confirmation dialog before deleting any reminder.
/// - `_AddReminderModal` as a `StatefulWidget` properly disposing controllers.
class MedicationsScreen extends StatefulWidget {
  const MedicationsScreen({super.key, this.onBackToHome});

  final VoidCallback? onBackToHome;

  @override
  State<MedicationsScreen> createState() => _MedicationsScreenState();
}

class _MedicationsScreenState extends State<MedicationsScreen> {
  int _selectedSegment = 0; // 0: اليوم, 1: كل الأدوية, 2: السجل
  StreamSubscription<String>? _syncErrSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        final repo = context.read<MedicationRepository>();
        _syncErrSub = repo.watchSyncErrors().listen((errMsg) {
          if (!mounted) return;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(errMsg)));
        });
      } catch (_) {
        // Standalone test without MedicationRepository provider.
      }
    });
  }

  @override
  void dispose() {
    _syncErrSub?.cancel();
    super.dispose();
  }

  Future<void> _confirmDelete(BuildContext context, ReminderEntity med) async {
    final l10n = context.l10n;
    final cubit = context.read<MedicationsCubit>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.deleteConfirmTitle),
        content: Text(l10n.deleteConfirmBody(med.title)),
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
      cubit.deleteReminder(med.reminderId);
    }
  }

  void _openAddReminderModal(
    BuildContext context, {
    required String elderId,
    required String elderName,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.rafiqColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _AddReminderSheet(elderId: elderId, elderName: elderName),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final auth = context.watch<AuthCubit>().state;
    final allReminders = context.watch<MedicationsCubit>().state;
    final cubit = context.read<MedicationsCubit>();

    final elderId = auth.userId.startsWith('elder_')
        ? auth.userId
        : 'elder_hassan';
    final elderName = auth.userId.startsWith('elder_')
        ? auth.userName
        : 'حسن إبراهيم';

    final elderReminders = allReminders
        .where((r) => r.elderId == elderId)
        .toList(growable: false);

    final todayItems = elderReminders
        .where((r) => r.type != ReminderType.otherMedication)
        .toList(growable: false);
    final otherMeds = elderReminders
        .where((r) => r.type == ReminderType.otherMedication)
        .toList(growable: false);
    final logItems = elderReminders
        .where((r) => r.isCompleted || r.isSkipped)
        .toList(growable: false);

    // Highlight first pending medication dynamically (never hardcoded IDs!)
    final firstPendingMedId = elderReminders
        .where(
          (r) =>
              r.isPending &&
              (r.type == ReminderType.medication ||
                  r.type == ReminderType.otherMedication),
        )
        .firstOrNull
        ?.reminderId;

    final dateLabel = DateFormatters.formatFullDate(
      DateTime(2026, 10, 23),
      isArabic: l10n.isArabic,
    );

    return RafiqMeshScaffold(
      body: Column(
        children: [
          RafiqSkyHeader(
            title: l10n.medsTitle,
            onBack:
                widget.onBackToHome ?? () => Navigator.of(context).maybePop(),
            backLabel: l10n.homeTab,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Segmented Switcher (`اليوم | كل الأدوية | السجل`)
                  Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: c.cardBorder, width: 1.4),
                    ),
                    child: Row(
                      children: [
                        _SegmentPill(
                          label: l10n.segToday,
                          isSelected: _selectedSegment == 0,
                          onTap: () => setState(() => _selectedSegment = 0),
                        ),
                        _SegmentPill(
                          label: l10n.segAllMeds,
                          isSelected: _selectedSegment == 1,
                          onTap: () => setState(() => _selectedSegment = 1),
                        ),
                        _SegmentPill(
                          label: l10n.segLog,
                          isSelected: _selectedSegment == 2,
                          onTap: () => setState(() => _selectedSegment = 2),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    dateLabel,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: c.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),

                  if (_selectedSegment == 0) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: c.cardBorder,
                          width: c.borderWidth,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l10n.scheduleHeader(elderName),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: c.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          if (todayItems.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              child: Text(
                                l10n.noScheduledMedsTitle,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: c.textSecondary,
                                ),
                              ),
                            )
                          else
                            for (var i = 0; i < todayItems.length; i++) ...[
                              _TimelineMedCard(
                                reminder: todayItems[i],
                                isHighlightedDue:
                                    todayItems[i].reminderId ==
                                    firstPendingMedId,
                                onMarkTaken: () {
                                  VibrationService.of(context).confirm();
                                  cubit.setStatus(
                                    todayItems[i].reminderId,
                                    ReminderStatus.completed,
                                    actor: DoseLoggedBy.elder,
                                    actorName: elderName,
                                  );
                                },
                                onSkip: () {
                                  VibrationService.of(context).warning();
                                  cubit.setStatus(
                                    todayItems[i].reminderId,
                                    ReminderStatus.skipped,
                                    actor: DoseLoggedBy.elder,
                                    actorName: elderName,
                                  );
                                },
                                onToggle: () {
                                  VibrationService.of(context).confirm();
                                  cubit.toggleStatus(
                                    todayItems[i].reminderId,
                                    actor: DoseLoggedBy.elder,
                                    actorName: elderName,
                                  );
                                },
                              ),
                              if (i < todayItems.length - 1)
                                const SizedBox(height: 10),
                            ],
                        ],
                      ),
                    ),
                    if (otherMeds.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Text(
                        l10n.otherMedsSection,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: c.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final med in otherMeds) ...[
                        _OtherMedicineCard(
                          med: med,
                          onToggle: () => cubit.toggleStatus(
                            med.reminderId,
                            actor: DoseLoggedBy.elder,
                            actorName: elderName,
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ],
                  ] else if (_selectedSegment == 1) ...[
                    if (elderReminders.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: c.cardBorder),
                        ),
                        child: Text(
                          l10n.noScheduledMedsSub,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: c.textSecondary,
                          ),
                        ),
                      )
                    else
                      for (final med in elderReminders)
                        Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: c.cardBorder,
                              width: c.borderWidth,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 46,
                                height: 46,
                                decoration: BoxDecoration(
                                  color: c.primaryContainer,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Icon(
                                  Icons.medication_rounded,
                                  color: c.primary,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      med.title,
                                      style: TextStyle(
                                        fontSize: 17.5,
                                        fontWeight: FontWeight.w800,
                                        color: c.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      '${l10n.digits(med.formattedTime(isArabic: l10n.isArabic))} · ${med.dosage ?? med.repeatPattern}',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: c.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: l10n.deleteBtn,
                                onPressed: () => _confirmDelete(context, med),
                                icon: Icon(
                                  Icons.delete_outline_rounded,
                                  color: c.emergency,
                                ),
                              ),
                            ],
                          ),
                        ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 54,
                      child: OutlinedButton.icon(
                        onPressed: () => _openAddReminderModal(
                          context,
                          elderId: elderId,
                          elderName: elderName,
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: c.primary,
                          side: BorderSide(color: c.primary, width: 1.5),
                          shape: const StadiumBorder(),
                        ),
                        icon: const Icon(Icons.add_rounded),
                        label: Text(l10n.addMedOrReminder),
                      ),
                    ),
                  ] else ...[
                    if (logItems.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: c.cardBorder),
                        ),
                        child: Text(
                          l10n.noLoggedDosesYet,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: c.textSecondary,
                          ),
                        ),
                      )
                    else
                      for (final item in logItems)
                        Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: item.isCompleted
                                ? c.successSurface
                                : c.surface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: item.isCompleted
                                  ? c.successBorder
                                  : c.cardBorder,
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                item.isCompleted
                                    ? Icons.check_circle_rounded
                                    : Icons.schedule_rounded,
                                color: item.isCompleted ? c.success : c.warning,
                                size: 26,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.title,
                                      style: TextStyle(
                                        fontSize: 17.5,
                                        fontWeight: FontWeight.w800,
                                        color: c.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      '${item.isCompleted ? l10n.statusCompleted : l10n.statusSkipped} · ${l10n.digits(item.formattedTime(isArabic: l10n.isArabic))}',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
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

class _SegmentPill extends StatelessWidget {
  const _SegmentPill({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isSelected ? c.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: isSelected ? Colors.white : c.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TimelineMedCard extends StatelessWidget {
  const _TimelineMedCard({
    required this.reminder,
    required this.isHighlightedDue,
    required this.onMarkTaken,
    required this.onSkip,
    required this.onToggle,
  });

  final ReminderEntity reminder;
  final bool isHighlightedDue;
  final VoidCallback onMarkTaken;
  final VoidCallback onSkip;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final timeStr = l10n.digits(
      reminder.formattedTime(isArabic: l10n.isArabic),
    );

    final (
      Color badgeBg,
      Color badgeFg,
      String badgeText,
    ) = switch (reminder.status) {
      ReminderStatus.completed => (
        c.successSurface,
        c.success,
        l10n.statusCompleted,
      ),
      ReminderStatus.skipped => (
        c.warningSurface,
        c.warning,
        l10n.statusSkipped,
      ),
      ReminderStatus.missed => (
        c.emergencySurface,
        c.emergency,
        l10n.statusMissed,
      ),
      ReminderStatus.pending => (
        c.primaryContainer,
        c.primary,
        isHighlightedDue ? l10n.statusDueNow : l10n.statusPending,
      ),
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isHighlightedDue ? c.surfaceVariant : c.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isHighlightedDue ? c.primary : c.cardBorder,
          width: isHighlightedDue ? 1.8 : 1.3,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                timeStr,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: c.textSecondary,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: badgeFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reminder.title,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    if (reminder.dosage != null ||
                        reminder.instructions != null)
                      Text(
                        [
                          if (reminder.dosage != null) reminder.dosage!,
                          if (reminder.instructions != null)
                            reminder.instructions!,
                        ].join(' · '),
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: c.textSecondary,
                        ),
                      ),
                    if (reminder.loggedBy == DoseLoggedBy.familyAssisted)
                      Text(
                        '· ${l10n.loggedByFamilyTag} (${reminder.loggedByName ?? 'فاطمة'})',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: c.primary,
                        ),
                      ),
                  ],
                ),
              ),
              if (!isHighlightedDue)
                IconButton(
                  onPressed: onToggle,
                  icon: Icon(
                    reminder.isCompleted
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: reminder.isCompleted ? c.success : c.textSecondary,
                    size: 28,
                  ),
                ),
            ],
          ),
          if (isHighlightedDue) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      onPressed: onMarkTaken,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: c.primary,
                        foregroundColor: Colors.white,
                        shape: const StadiumBorder(),
                      ),
                      child: Text(l10n.doseTakenPrimaryBtn),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: OutlinedButton(
                      onPressed: onSkip,
                      style: OutlinedButton.styleFrom(
                        shape: const StadiumBorder(),
                      ),
                      child: Text(l10n.skipDoseBtn),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _OtherMedicineCard extends StatelessWidget {
  const _OtherMedicineCard({required this.med, required this.onToggle});

  final ReminderEntity med;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onToggle,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: med.isCompleted ? c.successBorder : c.cardBorder,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: c.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  med.isCompleted
                      ? Icons.check_circle_rounded
                      : Icons.medication_outlined,
                  color: med.isCompleted ? c.success : c.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      med.title,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    Text(
                      '${l10n.digits(med.formattedTime(isArabic: l10n.isArabic))} · ${med.dosage ?? ''} ${med.instructions ?? ''}',
                      style: TextStyle(
                        fontSize: 13,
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
      ),
    );
  }
}

class _AddReminderSheet extends StatefulWidget {
  const _AddReminderSheet({required this.elderId, required this.elderName});

  final String elderId;
  final String elderName;

  @override
  State<_AddReminderSheet> createState() => _AddReminderSheetState();
}

class _AddReminderSheetState extends State<_AddReminderSheet> {
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _timeCtrl = TextEditingController(text: '8:00 م');
  final TextEditingController _dosageCtrl = TextEditingController(
    text: '1 قرص',
  );

  @override
  void dispose() {
    _titleCtrl.dispose();
    _timeCtrl.dispose();
    _dosageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.addMedOrReminder,
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _titleCtrl,
            decoration: InputDecoration(labelText: l10n.reminderTitleInput),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _timeCtrl,
            decoration: InputDecoration(labelText: l10n.timeInput),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _dosageCtrl,
            decoration: InputDecoration(
              labelText: l10n.dosageInstructionsInput,
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 54,
            child: ElevatedButton(
              onPressed: () {
                final title = _titleCtrl.text.trim();
                if (title.isEmpty) return;
                context.read<MedicationsCubit>().addReminder(
                  ReminderEntity(
                    reminderId: 'rem_${DateTime.now().microsecondsSinceEpoch}',
                    elderId: widget.elderId,
                    elderName: widget.elderName,
                    type: ReminderType.medication,
                    title: title,
                    scheduledTime: DateTime.now(),
                    timeLabelAr: _timeCtrl.text.trim(),
                    timeLabelEn: _timeCtrl.text.trim(),
                    repeatPattern: 'يومياً',
                    status: ReminderStatus.pending,
                    dosage: _dosageCtrl.text.trim(),
                  ),
                );
                Navigator.of(context).pop();
              },
              style: ElevatedButton.styleFrom(shape: const StadiumBorder()),
              child: Text(l10n.saveReminderBtn),
            ),
          ),
        ],
      ),
    );
  }
}
