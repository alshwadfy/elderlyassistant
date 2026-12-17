import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../medications/domain/entities/reminder_entity.dart';
import '../../../medications/presentation/cubit/medications_cubit.dart';
import '../../../wellness/domain/entities/daily_habits_entity.dart';
import '../../../wellness/presentation/cubit/wellness_cubit.dart';
import '../cubit/family_cubits.dart';
import 'family_add_reminder_screen.dart';
import 'family_portal_header.dart';

/// Unified 3-Tab Family `سجلات الوالد` (`Parent's Records`) matching Figma Final:
/// - Tab 0: `الأدوية` (`1411:11694` 88% adherence + low-stock + Add/Edit + Assisted Log)
/// - Tab 1: `الماء` (`1411:11847` Water adherence chart + Goal/Reminder Editor)
/// - Tab 2: `الحركة` (`1411:11936` Movement adherence chart + Goal/Reminder Editor)
class FamilyRemindersScreen extends StatefulWidget {
  const FamilyRemindersScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<FamilyRemindersScreen> createState() => _FamilyRemindersScreenState();
}

class _FamilyRemindersScreenState extends State<FamilyRemindersScreen> {
  late int _selectedTab; // 0: الأدوية, 1: الماء, 2: الحركة

  static const List<(String dayAr, String dayEn, double ratio)> _weekBars = [
    ('س', 'S', 0.90),
    ('ح', 'S', 0.85),
    ('ن', 'M', 1.00),
    ('ث', 'T', 0.72),
    ('ر', 'W', 0.92),
    ('خ', 'T', 0.88),
    ('ج', 'F', 0.90),
  ];

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTab.clamp(0, 2);
  }

  Future<void> _confirmDelete(
    BuildContext context, {
    required MedicationsCubit medsCubit,
    required ReminderEntity rem,
  }) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.isArabic ? 'حذف التذكير؟' : 'Delete reminder?'),
        content: Text(
          l10n.isArabic
              ? 'هل تريد حذف "${rem.title}" نهائياً من جدول الوالد؟'
              : 'Remove "${rem.title}" permanently from parent\'s schedule?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.deleteBtn),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      VibrationService.of(context).confirm();
      medsCubit.deleteReminder(rem.reminderId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final activeElder = context.watch<SelectedElderCubit>().state.activeElder;
    final allReminders = context.watch<MedicationsCubit>().state;
    final medsCubit = context.read<MedicationsCubit>();
    final allHabits = context.watch<WellnessCubit>().state;
    final wellnessCubit = context.read<WellnessCubit>();
    final habits =
        allHabits[activeElder.elderId] ??
        wellnessCubit.habitsFor(activeElder.elderId);

    final caregiverName = context.select<AuthCubit, String>(
      (b) => b.state.firstName,
    );
    final initials = context.select<AuthCubit, String>((b) => b.state.initials);

    final elderReminders = allReminders
        .where((r) => r.elderId == activeElder.elderId)
        .toList(growable: false);
    final lowStockItem = elderReminders.where((r) => r.isLowStock).firstOrNull;

    return RafiqMeshScaffold(
      body: Column(
        children: [
          FamilyPortalHeader(
            title: l10n.parentRecordsTitle,
            subtitle:
                '${activeElder.name} · ${l10n.isArabic ? "الأدوية · الماء · الحركة" : "Meds · Water · Movement"}',
            userInitials: initials,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: c.cardBorder, width: 1.4),
                    ),
                    child: Row(
                      children: [
                        _FamTabPill(
                          key: const Key('fam_records_tab_meds'),
                          label: l10n.tabMeds,
                          isSelected: _selectedTab == 0,
                          onTap: () => setState(() => _selectedTab = 0),
                        ),
                        _FamTabPill(
                          key: const Key('fam_records_tab_water'),
                          label: l10n.tabWater,
                          isSelected: _selectedTab == 1,
                          onTap: () => setState(() => _selectedTab = 1),
                        ),
                        _FamTabPill(
                          key: const Key('fam_records_tab_movement'),
                          label: l10n.tabMovement,
                          isSelected: _selectedTab == 2,
                          onTap: () => setState(() => _selectedTab = 2),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (_selectedTab == 0) ...[
                    _WeeklyBarChartCard(
                      title: l10n.famWeeklyAdherence,
                      percentText: l10n.digits('88%'),
                      ratios: [for (final b in _weekBars) b.$3],
                      barColor: c.primary,
                    ),
                    const SizedBox(height: 12),

                    if (lowStockItem != null) ...[
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: c.warningSurface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: c.warning.withValues(alpha: 0.5),
                            width: 1.5,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.inventory_2_outlined,
                              color: c.warning,
                              size: 26,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                l10n.famLowStockWarning(
                                  lowStockItem.title,
                                  lowStockItem.remainingPills ?? 0,
                                ),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: c.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton(
                              onPressed: () {
                                VibrationService.of(context).confirm();
                                medsCubit.refillStock(lowStockItem.reminderId);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: c.warning,
                                foregroundColor: Colors.white,
                                minimumSize: const Size(88, 44),
                                shape: const StadiumBorder(),
                              ),
                              child: Text(l10n.famRefillBtn),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    RafiqGradientButton(
                      label: l10n.addReminderScreenTitle,
                      icon: Icons.add_rounded,
                      onPressed: () => SafeNavigator.push(
                        context,
                        const FamilyAddReminderScreen(),
                      ),
                    ),
                    const SizedBox(height: 14),

                    for (final rem in elderReminders)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: RafiqFrostedCard(
                          padding: const EdgeInsets.all(16),
                          borderRadius: 20,
                          borderColor: rem.isCompleted ? c.successBorder : null,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '${rem.elderName} · ${l10n.digits(rem.formattedTime(isArabic: l10n.isArabic))}',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: c.textSecondary,
                                    ),
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: rem.isCompleted
                                              ? c.successSurface
                                              : c.primaryContainer,
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                        child: Text(
                                          rem.isCompleted
                                              ? l10n.statusCompleted
                                              : (rem.isSkipped
                                                    ? l10n.statusSkipped
                                                    : l10n.statusPending),
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w800,
                                            color: rem.isCompleted
                                                ? c.success
                                                : c.primary,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: l10n.editBtn,
                                        onPressed: () => SafeNavigator.push(
                                          context,
                                          FamilyAddReminderScreen(
                                            existingReminder: rem,
                                          ),
                                        ),
                                        icon: Icon(
                                          Icons.edit_outlined,
                                          size: 20,
                                          color: c.primary,
                                        ),
                                      ),
                                      IconButton(
                                        key: Key('delete_rem_${rem.reminderId}'),
                                        tooltip: l10n.deleteBtn,
                                        onPressed: () => _confirmDelete(
                                          context,
                                          medsCubit: medsCubit,
                                          rem: rem,
                                        ),
                                        icon: Icon(
                                          Icons.delete_outline_rounded,
                                          size: 20,
                                          color: c.emergency,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              Text(
                                rem.title,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: c.textPrimary,
                                ),
                              ),
                              if (rem.dosage != null ||
                                  rem.instructions != null)
                                Text(
                                  [
                                    if (rem.dosage != null) rem.dosage!,
                                    if (rem.instructions != null)
                                      rem.instructions!,
                                  ].join(' · '),
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: c.textSecondary,
                                  ),
                                ),
                              if (rem.remainingPills != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    l10n.isArabic
                                        ? 'المتبقي في العبوة: ${l10n.digits(rem.remainingPills!)} حبة'
                                        : 'Remaining stock: ${rem.remainingPills} pills',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: rem.isLowStock
                                          ? c.warning
                                          : c.textSecondary,
                                    ),
                                  ),
                                ),
                              if (rem.loggedBy == DoseLoggedBy.familyAssisted)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    '· ${l10n.loggedByFamilyTag} (${rem.loggedByName ?? caregiverName})',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: c.primary,
                                    ),
                                  ),
                                ),
                              if (!rem.isCompleted) ...[
                                const SizedBox(height: 10),
                                SizedBox(
                                  height: 48,
                                  child: OutlinedButton(
                                    onPressed: () {
                                      VibrationService.of(context).confirm();
                                      medsCubit.setStatus(
                                        rem.reminderId,
                                        ReminderStatus.completed,
                                        actor: DoseLoggedBy.familyAssisted,
                                        actorName: caregiverName,
                                      );
                                    },
                                    style: OutlinedButton.styleFrom(
                                      shape: const StadiumBorder(),
                                    ),
                                    child: Text(l10n.markAssistedBtn),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                  ] else if (_selectedTab == 1) ...[
                    _WaterPlanEditor(
                      key: ValueKey('water_editor_${activeElder.elderId}'),
                      habits: habits,
                      onSave: (goalCups, enabled, intervalHours) {
                        wellnessCubit.updateWaterPlan(
                          elderId: activeElder.elderId,
                          goalCups: goalCups,
                          reminderEnabled: enabled,
                          intervalHours: intervalHours,
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              l10n.isArabic
                                  ? 'تم تحديث خطة الماء للوالد ✓'
                                  : 'Water plan updated for parent ✓',
                            ),
                          ),
                        );
                      },
                    ),
                  ] else ...[
                    _MovementPlanEditor(
                      key: ValueKey('walk_editor_${activeElder.elderId}'),
                      habits: habits,
                      onSave: (goalMinutes, enabled, intervalHours) {
                        wellnessCubit.updateWalkingPlan(
                          elderId: activeElder.elderId,
                          goalMinutes: goalMinutes,
                          reminderEnabled: enabled,
                          intervalHours: intervalHours,
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              l10n.isArabic
                                  ? 'تم تحديث خطة الحركة للوالد ✓'
                                  : 'Walking plan updated for parent ✓',
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FamTabPill extends StatelessWidget {
  const _FamTabPill({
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
              style: TextStyle(
                fontSize: 14.5,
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

class _WeeklyBarChartCard extends StatelessWidget {
  const _WeeklyBarChartCard({
    required this.title,
    required this.percentText,
    required this.ratios,
    required this.barColor,
  });

  final String title;
  final String percentText;
  final List<double> ratios;
  final Color barColor;

  static const List<(String ar, String en)> _days = [
    ('س', 'S'),
    ('ح', 'S'),
    ('ن', 'M'),
    ('ث', 'T'),
    ('ر', 'W'),
    ('خ', 'T'),
    ('ج', 'F'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    return RafiqFrostedCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: c.textPrimary,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: c.successSurface,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  percentText,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: c.success,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 78,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < _days.length; i++)
                  Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Container(
                        width: 18,
                        height: 50 *
                            (i < ratios.length ? ratios[i] : 0.85)
                                .clamp(0.2, 1.0),
                        decoration: BoxDecoration(
                          color: (i < ratios.length ? ratios[i] : 0.85) >= 0.85
                              ? barColor
                              : c.warning,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        l10n.isArabic ? _days[i].$1 : _days[i].$2,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: c.textSecondary,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WaterPlanEditor extends StatefulWidget {
  const _WaterPlanEditor({
    super.key,
    required this.habits,
    required this.onSave,
  });

  final DailyHabitsEntity habits;
  final void Function(int goalCups, bool enabled, int intervalHours) onSave;

  @override
  State<_WaterPlanEditor> createState() => _WaterPlanEditorState();
}

class _WaterPlanEditorState extends State<_WaterPlanEditor> {
  late int _goalCups;
  late bool _reminderEnabled;
  late int _intervalHours;

  @override
  void initState() {
    super.initState();
    _goalCups = widget.habits.waterGoalCups;
    _reminderEnabled = widget.habits.waterReminderEnabled;
    _intervalHours = widget.habits.waterIntervalHours;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _WeeklyBarChartCard(
          title: l10n.isArabic
              ? 'الالتزام بالماء هذا الأسبوع'
              : 'Weekly Water Adherence',
          percentText: l10n.digits('${widget.habits.weeklyWaterPercent}%'),
          ratios: widget.habits.weeklyWaterRatios,
          barColor: c.primary,
        ),
        const SizedBox(height: 12),
        RafiqFrostedCard(
          padding: const EdgeInsets.all(16),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.isArabic ? 'خطة شرب الماء للوالد' : 'Parent Water Plan',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      l10n.isArabic
                          ? 'الهدف اليومي (${l10n.digits(_goalCups)} أكواب)'
                          : 'Daily Goal ($_goalCups cups)',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: c.textPrimary,
                      ),
                    ),
                    Row(
                      children: [
                        IconButton(
                          key: const Key('water_goal_dec_btn'),
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          onPressed: _goalCups > 2
                              ? () => setState(() => _goalCups--)
                              : null,
                          icon: const Icon(Icons.remove_circle_outline_rounded),
                        ),
                        Text(
                          l10n.digits(_goalCups),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: c.primary,
                          ),
                        ),
                        IconButton(
                          key: const Key('water_goal_inc_btn'),
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          onPressed: _goalCups < 16
                              ? () => setState(() => _goalCups++)
                              : null,
                          icon: const Icon(Icons.add_circle_outline_rounded),
                        ),
                      ],
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _reminderEnabled,
                  onChanged: (v) => setState(() => _reminderEnabled = v),
                  title: Text(
                    l10n.isArabic ? 'التذكير التلقائي' : 'Auto Reminder',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    l10n.isArabic
                        ? 'آخر تسجيل: ${l10n.digits(widget.habits.lastWaterLogAr)}'
                        : 'Last logged: ${widget.habits.lastWaterLogEn}',
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final opt in [
                      (2, l10n.isArabic ? 'كل ساعتين' : 'Every 2h'),
                      (3, l10n.isArabic ? 'كل 3 ساعات' : 'Every 3h'),
                      (24, l10n.isArabic ? 'يومياً' : 'Daily'),
                    ])
                      ChoiceChip(
                        label: Text(opt.$2),
                        selected: _intervalHours == opt.$1,
                        onSelected: (_) =>
                            setState(() => _intervalHours = opt.$1),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                RafiqGradientButton(
                  key: const Key('save_water_plan_btn'),
                  label: l10n.isArabic
                      ? 'حفظ خطة الماء للوالد'
                      : 'Save Water Plan',
                  icon: Icons.check_circle_outline_rounded,
                  onPressed: () {
                    VibrationService.of(context).confirm();
                    widget.onSave(_goalCups, _reminderEnabled, _intervalHours);
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MovementPlanEditor extends StatefulWidget {
  const _MovementPlanEditor({
    super.key,
    required this.habits,
    required this.onSave,
  });

  final DailyHabitsEntity habits;
  final void Function(int goalMinutes, bool enabled, int intervalHours) onSave;

  @override
  State<_MovementPlanEditor> createState() => _MovementPlanEditorState();
}

class _MovementPlanEditorState extends State<_MovementPlanEditor> {
  late int _goalMinutes;
  late bool _reminderEnabled;
  late int _intervalHours;

  @override
  void initState() {
    super.initState();
    _goalMinutes = widget.habits.walkingGoalMinutes;
    _reminderEnabled = widget.habits.walkingReminderEnabled;
    _intervalHours = widget.habits.walkingIntervalHours;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _WeeklyBarChartCard(
          title: l10n.isArabic
              ? 'الالتزام بالحركة هذا الأسبوع'
              : 'Weekly Walking Adherence',
          percentText: l10n.digits('${widget.habits.weeklyWalkingPercent}%'),
          ratios: widget.habits.weeklyWalkingRatios,
          barColor: c.success,
        ),
        const SizedBox(height: 12),
        RafiqFrostedCard(
          padding: const EdgeInsets.all(16),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.isArabic
                      ? 'خطة المشي والحركة للوالد'
                      : 'Parent Walking Plan',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      l10n.isArabic
                          ? 'هدف المشي (${l10n.digits(_goalMinutes)} دقيقة)'
                          : 'Walking Goal ($_goalMinutes min)',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: c.textPrimary,
                      ),
                    ),
                    Row(
                      children: [
                        IconButton(
                          key: const Key('walk_goal_dec_btn'),
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          onPressed: _goalMinutes > 5
                              ? () => setState(() => _goalMinutes -= 5)
                              : null,
                          icon: const Icon(Icons.remove_circle_outline_rounded),
                        ),
                        Text(
                          l10n.digits(_goalMinutes),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: c.success,
                          ),
                        ),
                        IconButton(
                          key: const Key('walk_goal_inc_btn'),
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          onPressed: _goalMinutes < 120
                              ? () => setState(() => _goalMinutes += 5)
                              : null,
                          icon: const Icon(Icons.add_circle_outline_rounded),
                        ),
                      ],
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _reminderEnabled,
                  onChanged: (v) => setState(() => _reminderEnabled = v),
                  title: Text(
                    l10n.isArabic ? 'تذكير الحركة' : 'Movement Reminder',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    l10n.isArabic
                        ? 'آخر جلسة: ${l10n.digits(widget.habits.lastWalkingLogAr)}'
                        : 'Last session: ${widget.habits.lastWalkingLogEn}',
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final opt in [
                      (2, l10n.isArabic ? 'كل ساعتين' : 'Every 2h'),
                      (3, l10n.isArabic ? 'كل 3 ساعات' : 'Every 3h'),
                      (24, l10n.isArabic ? 'يومياً' : 'Daily'),
                    ])
                      ChoiceChip(
                        label: Text(opt.$2),
                        selected: _intervalHours == opt.$1,
                        onSelected: (_) =>
                            setState(() => _intervalHours = opt.$1),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                RafiqGradientButton(
                  key: const Key('save_walk_plan_btn'),
                  label: l10n.isArabic
                      ? 'حفظ خطة المشي للوالد'
                      : 'Save Walking Plan',
                  icon: Icons.check_circle_outline_rounded,
                  onPressed: () {
                    VibrationService.of(context).confirm();
                    widget.onSave(
                      _goalMinutes,
                      _reminderEnabled,
                      _intervalHours,
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
