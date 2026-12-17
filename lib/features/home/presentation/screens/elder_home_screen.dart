import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/utils/date_formatters.dart';
import '../../../../core/widgets/platform_broadcast_banner.dart';
import '../../../../core/widgets/rafiq_emergency_bar.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/rafiq_sky_header.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../auth/domain/entities/auth_session.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../check_in/presentation/screens/daily_check_in_screen.dart';
import '../../../emergency/presentation/screens/emergency_screen.dart';
import '../../../family/presentation/screens/elder_family_screen.dart';
import '../../../healthcare/presentation/screens/hospitals_screen.dart';
import '../../../healthcare/presentation/screens/next_visit_screen.dart';
import '../../../medications/domain/entities/reminder_entity.dart';
import '../../../medications/presentation/cubit/medications_cubit.dart';
import '../../../medications/presentation/screens/medications_screen.dart';
import '../../../settings/presentation/cubit/app_settings_cubit.dart';
import '../../../settings/presentation/screens/elder_medical_card_screen.dart';
import '../../../way_home/presentation/cubit/way_home_cubit.dart';
import '../../../way_home/presentation/screens/way_home_screen.dart';

/// Elder Home (`الرئيسية`) matching Figma v4 `223:343` (Frosted Glass):
/// - Sky header with Weather pill + Red SOS pill (`أحتاج مساعدة (!)`)
/// - Frosted Hero Medicine Card (`RafiqGradientButton` + `confirm()` vibration)
/// - 2×2 Frosted Quick Action Grid + `عائلتي | زيارتي القادمة` row (`SafeNavigator` tremor guard)
/// - Frosted `جدول اليوم` card with `عرض الكل` link
class ElderHomeScreen extends StatelessWidget {
  const ElderHomeScreen({super.key, this.onSwitchToAssistant});

  final VoidCallback? onSwitchToAssistant;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final auth = context.watch<AuthCubit>().state;
    final checkInEnabled = context.select<AppSettingsCubit, bool>(
      (cubit) => cubit.state.dailyCheckInEnabled,
    );
    final allReminders = context.watch<MedicationsCubit>().state;
    final medsCubit = context.read<MedicationsCubit>();

    final elderId = (auth.role == UserRole.elder && auth.userId.isNotEmpty)
        ? auth.userId
        : 'elder_nadia';
    final elderName = (auth.role == UserRole.elder && auth.userName.isNotEmpty)
        ? auth.userName
        : 'الحجة نادية سعيد';
    final firstName = auth.firstName;

    final elderReminders = allReminders
        .where((r) => r.elderId == elderId)
        .toList(growable: false);

    final ReminderEntity? heroMed =
        elderReminders
            .where((r) => r.isPending && r.isMedication)
            .firstOrNull ??
        elderReminders.where((r) => r.isMedication).firstOrNull ??
        elderReminders.firstOrNull;

    final dateSubtitle = DateFormatters.formatFullDate(
      DateTime.now(),
      isArabic: l10n.isArabic,
    );

    final highContrast = context.select<AppSettingsCubit, bool>(
      (cubit) => cubit.state.highContrast,
    );

    return RafiqMeshScaffold(
      body: Column(
        children: [
          RafiqSkyHeader(
            title: l10n.elderGreeting(firstName),
            subtitle: dateSubtitle,
            onBack: null,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const PlatformBroadcastBanner(isFamilyRole: false),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: SafeTap(
                        key: const Key('elder_high_contrast_toggle'),
                        minHeight: 48,
                        borderRadius: BorderRadius.circular(999),
                        onTap: () {
                          VibrationService.of(context).tap();
                          context.read<AppSettingsCubit>().setHighContrast(
                            !highContrast,
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: highContrast ? c.primary : c.surface,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: highContrast ? c.primary : c.cardBorder,
                              width: c.borderWidth,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.contrast_rounded,
                                size: 18,
                                color: highContrast ? Colors.white : c.primary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                l10n.highContrastTogglePill,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: highContrast
                                      ? Colors.white
                                      : c.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  _HeroMedicineCard(
                    reminder: heroMed,
                    onToggle: heroMed == null
                        ? null
                        : () {
                            VibrationService.of(context).confirm();
                            medsCubit.toggleStatus(
                              heroMed.reminderId,
                              actor: DoseLoggedBy.elder,
                              actorName: elderName,
                            );
                          },
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _GridActionCard(
                          icon: Icons.medication_outlined,
                          iconBg: const Color(0xFFE0ECFF),
                          iconFg: c.primary,
                          label: l10n.myRecordsTitle,
                          onTap: () => SafeNavigator.push(
                            context,
                            const MedicationsScreen(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _GridActionCard(
                          icon: Icons.local_hospital_outlined,
                          iconBg: const Color(0xFFE6F4EA),
                          iconFg: c.success,
                          label: l10n.hospitalsBtn,
                          onTap: () => SafeNavigator.push(
                            context,
                            const HospitalsScreen(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _GridActionCard(
                          icon: Icons.home_outlined,
                          iconBg: const Color(0xFFFEF3C7),
                          iconFg: const Color(0xFFB45309),
                          label: l10n.wayHomeBtn,
                          onTap: () {
                            context.read<WayHomeCubit>().resetToHome(
                              homeAddress: auth.homeAddress,
                            );
                            SafeNavigator.push(context, const WayHomeScreen());
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: checkInEnabled
                            ? _GridActionCard(
                                icon: Icons.wb_sunny_outlined,
                                iconBg: const Color(0xFFEDE9FE),
                                iconFg: const Color(0xFF6D28D9),
                                label: l10n.dailyCheckInBtn,
                                onTap: () => SafeNavigator.push(
                                  context,
                                  const DailyCheckInScreen(),
                                ),
                              )
                            : _GridActionCard(
                                icon: Icons.medical_information_outlined,
                                iconBg: const Color(0xFFE0ECFF),
                                iconFg: c.primary,
                                label: l10n.elderMedicalCardTitle,
                                onTap: () => SafeNavigator.push(
                                  context,
                                  const ElderMedicalCardScreen(),
                                ),
                              ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _CompactShortcutTile(
                          icon: Icons.groups_outlined,
                          label: l10n.myFamilyBtn,
                          onTap: () => SafeNavigator.push(
                            context,
                            const ElderFamilyScreen(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _CompactShortcutTile(
                          icon: Icons.calendar_month_outlined,
                          label: l10n.nextVisitBtn,
                          onTap: () => SafeNavigator.push(
                            context,
                            const NextVisitScreen(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  RafiqFrostedCard(
                    padding: const EdgeInsets.all(15),
                    borderRadius: 24,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text(
                                l10n.scheduleHeader(elderName),
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  color: c.textSecondary,
                                ),
                              ),
                            ),
                            SafeTap(
                              minHeight: 48,
                              minWidth: 68,
                              onTap: () => SafeNavigator.push(
                                context,
                                const MedicationsScreen(),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 4,
                                ),
                                child: Text(
                                  l10n.viewAllLink,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: c.primary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (elderReminders.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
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
                          for (var i = 0; i < elderReminders.length; i++) ...[
                            _ScheduleRowCard(
                              reminder: elderReminders[i],
                              isDueNow:
                                  heroMed != null &&
                                  elderReminders[i].reminderId ==
                                      heroMed.reminderId &&
                                  elderReminders[i].isPending,
                              onTap: () {
                                VibrationService.of(context).confirm();
                                medsCubit.toggleStatus(
                                  elderReminders[i].reminderId,
                                  actor: DoseLoggedBy.elder,
                                  actorName: elderName,
                                );
                              },
                            ),
                            if (i < elderReminders.length - 1)
                              const SizedBox(height: 8),
                          ],
                      ],
                    ),
                  ),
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

class _HeroMedicineCard extends StatefulWidget {
  const _HeroMedicineCard({required this.reminder, required this.onToggle});

  final ReminderEntity? reminder;
  final VoidCallback? onToggle;

  @override
  State<_HeroMedicineCard> createState() => _HeroMedicineCardState();
}

class _HeroMedicineCardState extends State<_HeroMedicineCard> {
  final TapThrottle _throttle = TapThrottle();

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final reminder = widget.reminder;

    if (reminder == null) {
      return RafiqFrostedCard(
        borderColor: c.successBorder,
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: c.successSurface,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.check_circle_rounded,
                color: c.success,
                size: 28,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.noScheduledMedsTitle,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: c.textPrimary,
                    ),
                  ),
                  Text(
                    l10n.noScheduledMedsSub,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: c.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final isDone = reminder.isCompleted;
    final timeStr = l10n.digits(
      reminder.formattedTime(isArabic: l10n.isArabic),
    );

    return RafiqFrostedCard(
      borderColor: isDone ? c.successBorder : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: isDone ? c.successSurface : c.primaryContainer,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  isDone
                      ? Icons.check_circle_rounded
                      : Icons.medication_rounded,
                  color: isDone ? c.success : c.primary,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${l10n.medicineNowLabel} · $timeStr',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: isDone ? c.success : c.primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      reminder.title,
                      style: TextStyle(
                        fontSize: 21,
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
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (isDone)
            SizedBox(
              height: 54,
              child: ElevatedButton.icon(
                onPressed: widget.onToggle == null
                    ? null
                    : () => _throttle.run(widget.onToggle!),
                style: ElevatedButton.styleFrom(
                  backgroundColor: c.success,
                  foregroundColor: Colors.white,
                  shape: const StadiumBorder(),
                ),
                icon: const Icon(Icons.check_circle_rounded),
                label: Text(
                  l10n.takenUndoBtn,
                  style: const TextStyle(
                    fontSize: 17.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            )
          else
            RafiqGradientButton(
              label: l10n.markTakenBtn,
              icon: Icons.check_rounded,
              height: 56,
              onPressed: widget.onToggle == null
                  ? null
                  : () => _throttle.run(widget.onToggle!),
            ),
        ],
      ),
    );
  }
}

class _GridActionCard extends StatelessWidget {
  const _GridActionCard({
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconFg;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    return SafeTap(
      minHeight: 92,
      borderRadius: BorderRadius.circular(22),
      semanticLabel: label,
      onTap: onTap,
      child: RafiqFrostedCard(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
        borderRadius: 22,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: c.isDark ? c.primaryContainer : iconBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: c.isDark ? c.primary : iconFg, size: 24),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: c.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactShortcutTile extends StatelessWidget {
  const _CompactShortcutTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    return SafeTap(
      minHeight: 50,
      borderRadius: BorderRadius.circular(18),
      semanticLabel: label,
      onTap: onTap,
      child: RafiqFrostedCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        borderRadius: 18,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20, color: c.primary),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: c.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScheduleRowCard extends StatelessWidget {
  const _ScheduleRowCard({
    required this.reminder,
    required this.onTap,
    this.isDueNow = false,
  });

  final ReminderEntity reminder;
  final VoidCallback onTap;
  final bool isDueNow;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final timeStr = l10n.digits(
      reminder.formattedTime(isArabic: l10n.isArabic),
    );

    final (
      Color chipBg,
      Color chipFg,
      String chipLabel,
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
        isDueNow ? l10n.statusDueNow : l10n.statusPending,
      ),
    };

    return SafeTap(
      minHeight: 56,
      borderRadius: BorderRadius.circular(16),
      haptic: HapticPattern.confirm,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: c.surfaceVariant.withValues(alpha: 0.82),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: c.cardBorder),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    timeStr,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: c.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    reminder.title,
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: c.textPrimary,
                    ),
                  ),
                  if (reminder.loggedBy == DoseLoggedBy.familyAssisted)
                    Text(
                      '· ${l10n.loggedByFamilyTag} (${reminder.loggedByName ?? 'فاطمة'})',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: c.primary,
                      ),
                    ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: chipBg,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                chipLabel,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: chipFg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
