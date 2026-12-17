import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/utils/arabic_digits.dart';
import '../../../../core/utils/date_formatters.dart';
import '../../../../core/widgets/rafiq_emergency_bar.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/rafiq_sky_header.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../auth/domain/entities/auth_session.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../emergency/presentation/screens/emergency_screen.dart';
import '../../../healthcare/domain/entities/visit_plan_entity.dart';
import '../../../healthcare/presentation/cubit/healthcare_cubits.dart';
import '../../../healthcare/presentation/screens/next_visit_screen.dart';
import '../../../wellness/domain/entities/daily_habits_entity.dart';
import '../../../wellness/presentation/cubit/wellness_cubit.dart';
import '../../domain/entities/reminder_entity.dart';
import '../../domain/repositories/medication_repository.dart';
import '../cubit/medications_cubit.dart';
import 'incoming_med_alarm_screen.dart';

/// Unified 4-Tab Elder `سجلاتي` (`My Records`) matching Figma Final:
/// - Tab 0: `الأدوية` (`1411:6863` with inner `اليوم | كل الأدوية | السجل` views)
/// - Tab 1: `الماء` (`1411:6948` Hydration cup counter + Undo)
/// - Tab 2: `الحركة` (`1411:6984` Walking minutes counter + Undo)
/// - Tab 3: `المواعيد` (`1411:7148` Next Visit + Appointment History)
class MedicationsScreen extends StatefulWidget {
  const MedicationsScreen({
    super.key,
    this.onBackToHome,
    this.initialTab = 0,
  });

  final VoidCallback? onBackToHome;
  final int initialTab;

  @override
  State<MedicationsScreen> createState() => _MedicationsScreenState();
}

class _MedicationsScreenState extends State<MedicationsScreen> {
  late int _topTab; // 0: الأدوية, 1: الماء, 2: الحركة, 3: المواعيد
  int _selectedSegment = 0; // 0: اليوم, 1: كل الأدوية, 2: السجل
  StreamSubscription<String>? _syncErrSub;

  @override
  void initState() {
    super.initState();
    _topTab = widget.initialTab.clamp(0, 3);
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
      } catch (_) {}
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
    final visits = context.watch<VisitsCubit>().state;
    final wellnessCubit = context.read<WellnessCubit>();
    final allHabits = context.watch<WellnessCubit>().state;

    final elderId = (auth.role == UserRole.elder && auth.userId.isNotEmpty)
        ? auth.userId
        : 'elder_nadia';
    final elderName = (auth.role == UserRole.elder && auth.userName.isNotEmpty)
        ? auth.userName
        : 'الحجة نادية سعيد';
    final firstName = auth.firstName;

    final habits = allHabits[elderId] ?? wellnessCubit.habitsFor(elderId);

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
    final completedMedCount = elderReminders
        .where((r) => r.isMedication && r.isCompleted)
        .length;
    final totalMedCount = elderReminders.where((r) => r.isMedication).length;

    final firstPendingMedId = elderReminders
        .where(
          (r) =>
              r.isPending &&
              (r.type == ReminderType.medication ||
                  r.type == ReminderType.otherMedication),
        )
        .firstOrNull
        ?.reminderId;

    final elderVisits = visits
        .where((v) => v.elderId == elderId)
        .toList(growable: false);

    final dateLabel = DateFormatters.formatFullDate(
      DateTime.now(),
      isArabic: l10n.isArabic,
    );

    return RafiqMeshScaffold(
      body: Column(
        children: [
          RafiqSkyHeader(
            title: l10n.myRecordsTitle,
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
                  // 4-Tab Unified Switcher (`الأدوية | الماء | الحركة | المواعيد`)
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
                          key: const Key('records_tab_meds'),
                          label: l10n.tabMeds,
                          isSelected: _topTab == 0,
                          onTap: () => setState(() => _topTab = 0),
                        ),
                        _SegmentPill(
                          key: const Key('records_tab_water'),
                          label: l10n.tabWater,
                          isSelected: _topTab == 1,
                          onTap: () => setState(() => _topTab = 1),
                        ),
                        _SegmentPill(
                          key: const Key('records_tab_movement'),
                          label: l10n.tabMovement,
                          isSelected: _topTab == 2,
                          onTap: () => setState(() => _topTab = 2),
                        ),
                        _SegmentPill(
                          key: const Key('records_tab_appointments'),
                          label: l10n.tabAppointments,
                          isSelected: _topTab == 3,
                          onTap: () => setState(() => _topTab = 3),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (_topTab == 0) ...[
                    // Inner Medication Filter (`اليوم | كل الأدوية | السجل`)
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: c.surfaceVariant,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: c.cardBorder),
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
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: c.successSurface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: c.successBorder),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.verified_rounded,
                            color: c.success,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              l10n.isArabic
                                  ? 'تم أخذ ${l10n.digits(completedMedCount)} من ${l10n.digits(totalMedCount)} جرعات اليوم — ممتاز يا $firstName'
                                  : 'Taken $completedMedCount of $totalMedCount doses today — great job, $firstName',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: c.success,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: l10n.incomingMedAlarmTitle,
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                            onPressed: () => SafeNavigator.push(
                              context,
                              const IncomingMedAlarmScreen(),
                            ),
                            icon: Icon(
                              Icons.alarm_rounded,
                              color: c.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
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
                                padding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                ),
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
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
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
                                  color: item.isCompleted
                                      ? c.success
                                      : c.warning,
                                  size: 26,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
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
                  ] else if (_topTab == 1) ...[
                    _WaterTabView(
                      habits: habits,
                      onAddCup: () {
                        VibrationService.of(context).confirm();
                        wellnessCubit.logWaterCup(elderId);
                      },
                      onUndo: () {
                        VibrationService.of(context).tap();
                        wellnessCubit.undoWaterCup(elderId);
                      },
                    ),
                  ] else if (_topTab == 2) ...[
                    _MovementTabView(
                      habits: habits,
                      onAddWalk: () {
                        VibrationService.of(context).confirm();
                        wellnessCubit.logWalkingMinutes(elderId, delta: 5);
                      },
                      onUndo: () {
                        VibrationService.of(context).tap();
                        wellnessCubit.undoWalkingMinutes(elderId, delta: 5);
                      },
                    ),
                  ] else ...[
                    _AppointmentsTabView(visits: elderVisits),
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

class _WaterTabView extends StatelessWidget {
  const _WaterTabView({
    required this.habits,
    required this.onAddCup,
    required this.onUndo,
  });

  final DailyHabitsEntity habits;
  final VoidCallback onAddCup;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RafiqFrostedCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              RafiqCircularRing(
                progress: habits.waterProgress,
                size: 132,
                strokeWidth: 12,
                color: c.primary,
                center: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l10n.isArabic
                          ? '${l10n.digits(habits.waterCups)} أكواب'
                          : '${habits.waterCups} cups',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    Text(
                      l10n.isArabic
                          ? 'الهدف: ${l10n.digits(habits.waterGoalCups)} أكواب'
                          : 'Goal: ${habits.waterGoalCups} cups',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: habits.waterRemainingCups == 0
                      ? c.successSurface
                      : c.primaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  habits.waterRemainingCups == 0
                      ? (l10n.isArabic
                            ? 'أكملت هدف اليوم! ✓'
                            : 'Daily goal reached! ✓')
                      : l10n.waterRemainingLabel(habits.waterRemainingCups),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: habits.waterRemainingCups == 0
                        ? c.success
                        : c.primary,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: RafiqGradientButton(
                      key: const Key('elder_add_water_cup_btn'),
                      label: l10n.addWaterCupBtn,
                      onPressed: onAddCup,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 54,
                      child: OutlinedButton(
                        key: const Key('elder_undo_water_btn'),
                        onPressed: habits.waterCups > 0 ? onUndo : null,
                        style: OutlinedButton.styleFrom(
                          shape: const StadiumBorder(),
                        ),
                        child: Text(
                          l10n.undoBtn,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        RafiqFrostedCard(
          padding: const EdgeInsets.all(16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.isArabic ? 'متابعة اليوم' : "Today's Tracking",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: c.textPrimary,
                    ),
                  ),
                  Text(
                    l10n.isArabic
                        ? 'وقت التسجيل يُحفظ تلقائياً'
                        : 'Log time is saved automatically',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: c.textSecondary,
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    l10n.digits(habits.lastWaterLabel(isArabic: l10n.isArabic)),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: c.primary,
                    ),
                  ),
                  Text(
                    l10n.isArabic ? 'آخر تسجيل' : 'Last logged',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: c.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MovementTabView extends StatelessWidget {
  const _MovementTabView({
    required this.habits,
    required this.onAddWalk,
    required this.onUndo,
  });

  final DailyHabitsEntity habits;
  final VoidCallback onAddWalk;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RafiqFrostedCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              RafiqCircularRing(
                progress: habits.walkingProgress,
                size: 132,
                strokeWidth: 12,
                color: c.success,
                center: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l10n.isArabic
                          ? '${l10n.digits(habits.walkingMinutes)} دقيقة'
                          : '${habits.walkingMinutes} min',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    Text(
                      l10n.isArabic
                          ? 'الهدف اليومي: ${l10n.digits(habits.walkingGoalMinutes)} دقيقة'
                          : 'Daily goal: ${habits.walkingGoalMinutes} min',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: habits.walkingRemainingMinutes == 0
                      ? c.successSurface
                      : c.primaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  habits.walkingRemainingMinutes == 0
                      ? (l10n.isArabic
                            ? 'أكملت هدف المشي اليوم! ✓'
                            : 'Daily walk goal reached! ✓')
                      : l10n.walkRemainingLabel(habits.walkingRemainingMinutes),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: habits.walkingRemainingMinutes == 0
                        ? c.success
                        : c.primary,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: RafiqGradientButton(
                      key: const Key('elder_add_walk_btn'),
                      label: l10n.addWalk5MinBtn,
                      onPressed: onAddWalk,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 54,
                      child: OutlinedButton(
                        key: const Key('elder_undo_walk_btn'),
                        onPressed: habits.walkingMinutes > 0 ? onUndo : null,
                        style: OutlinedButton.styleFrom(
                          shape: const StadiumBorder(),
                        ),
                        child: Text(
                          l10n.undoBtn,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        RafiqFrostedCard(
          padding: const EdgeInsets.all(16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.isArabic ? 'متابعة اليوم' : "Today's Activity",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: c.textPrimary,
                    ),
                  ),
                  Text(
                    l10n.isArabic
                        ? 'تحرّك حسب قدرتك وخطة رعايتك'
                        : 'Move comfortably within your care plan',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: c.textSecondary,
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    l10n.digits(
                      habits.lastWalkingLabel(isArabic: l10n.isArabic),
                    ),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: c.success,
                    ),
                  ),
                  Text(
                    l10n.isArabic ? 'آخر مشي' : 'Last walk',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: c.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AppointmentsTabView extends StatelessWidget {
  const _AppointmentsTabView({required this.visits});

  final List<VisitPlanEntity> visits;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final nextVisit =
        visits.where((v) => v.status == VisitStatus.upcoming).firstOrNull;
    final history = visits;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (nextVisit != null) ...[
          RafiqFrostedCard(
            padding: const EdgeInsets.all(18),
            borderColor: c.primary.withValues(alpha: 0.45),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: c.primaryContainer,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        l10n.isArabic
                            ? 'الموعد القادم · ${nextVisit.specialty}'
                            : 'Next Visit · ${nextVisit.specialty}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: c.primary,
                        ),
                      ),
                    ),
                    Text(
                      l10n.isArabic ? 'بعد 6 أيام' : 'In 6 days',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: c.success,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  nextVisit.hospitalName,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${l10n.digits(nextVisit.dateLabel(isArabic: l10n.isArabic))} · ${l10n.digits(nextVisit.timeLabel(isArabic: l10n.isArabic))}',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: c.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${nextVisit.address} · ${l10n.isArabic ? "المرافق" : "Companion"}: ${nextVisit.companionName}',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: c.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                RafiqGradientButton(
                  key: const Key('records_open_next_visit_btn'),
                  label: l10n.isArabic
                      ? 'عرض تفاصيل زيارتي القادمة'
                      : 'View Next Visit Details',
                  icon: Icons.calendar_month_rounded,
                  onPressed: () =>
                      SafeNavigator.push(context, const NextVisitScreen()),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        Text(
          l10n.isArabic ? 'سجل المواعيد' : 'Appointments History',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: c.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        if (history.isEmpty)
          RafiqFrostedCard(
            padding: const EdgeInsets.all(20),
            child: Text(
              l10n.isArabic
                  ? 'لا توجد مواعيد طبية مسجّلة حالياً.'
                  : 'No medical appointments recorded yet.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: c.textSecondary,
              ),
            ),
          )
        else
          for (final v in history)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: RafiqFrostedCard(
                padding: const EdgeInsets.all(14),
                borderColor: v.status == VisitStatus.cancelled
                    ? c.emergencyBorder
                    : (v.status == VisitStatus.past ? c.successBorder : null),
                onTap: () => SafeNavigator.push(
                  context,
                  NextVisitScreen(visit: v),
                ),
                child: Row(
                  children: [
                    Icon(
                      v.status == VisitStatus.cancelled
                          ? Icons.cancel_outlined
                          : (v.status == VisitStatus.past
                                ? Icons.check_circle_rounded
                                : Icons.event_available_rounded),
                      color: v.status == VisitStatus.cancelled
                          ? c.emergency
                          : (v.status == VisitStatus.past
                                ? c.success
                                : c.primary),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${v.doctorName} · ${v.hospitalName}',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: c.textPrimary,
                            ),
                          ),
                          Text(
                            '${l10n.digits(v.dateLabel(isArabic: l10n.isArabic))} · ${l10n.digits(v.timeLabel(isArabic: l10n.isArabic))}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: v.status == VisitStatus.cancelled
                            ? c.emergencySurface
                            : (v.status == VisitStatus.past
                                  ? c.successSurface
                                  : c.primaryContainer),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        v.status == VisitStatus.cancelled
                            ? (l10n.isArabic ? 'ملغي' : 'Cancelled')
                            : (v.status == VisitStatus.past
                                  ? (l10n.isArabic ? 'مكتمل' : 'Done')
                                  : (l10n.isArabic ? 'قادم' : 'Upcoming')),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: v.status == VisitStatus.cancelled
                              ? c.emergency
                              : (v.status == VisitStatus.past
                                    ? c.success
                                    : c.primary),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

class _SegmentPill extends StatelessWidget {
  const _SegmentPill({
    super.key,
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
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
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

  DateTime _parseTimeInput(String raw) {
    final now = DateTime.now();
    final ascii = ArabicDigits.toWesternDigits(raw.trim()).toLowerCase();
    final match = RegExp(r'(\d{1,2})(?::(\d{2}))?').firstMatch(ascii);
    if (match == null) return now;
    var hour = int.tryParse(match.group(1)!) ?? now.hour;
    final minute = int.tryParse(match.group(2) ?? '0') ?? 0;
    final isPm = ascii.contains('م') || ascii.contains('pm');
    final isAm = ascii.contains('ص') || ascii.contains('am');
    if (isPm && hour < 12) hour += 12;
    if (isAm && hour == 12) hour = 0;
    return DateTime(
      now.year,
      now.month,
      now.day,
      hour.clamp(0, 23),
      minute.clamp(0, 59),
    );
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
                final parsedTime = _parseTimeInput(_timeCtrl.text);
                context.read<MedicationsCubit>().addReminder(
                  ReminderEntity(
                    reminderId: 'rem_${DateTime.now().microsecondsSinceEpoch}',
                    elderId: widget.elderId,
                    elderName: widget.elderName,
                    type: ReminderType.medication,
                    title: title,
                    scheduledTime: parsedTime,
                    timeLabelAr: DateFormatters.formatTime(
                      parsedTime,
                      isArabic: true,
                    ),
                    timeLabelEn: DateFormatters.formatTime(
                      parsedTime,
                      isArabic: false,
                    ),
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
