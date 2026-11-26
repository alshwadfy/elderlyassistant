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
import '../cubit/family_cubits.dart';
import 'family_add_reminder_screen.dart';
import 'family_portal_header.dart';

/// Family Medications Manager (`223:3687` `إدارة أدوية الوالد`):
/// - `88%` Weekly Adherence Card with 7 day bars (`ج خ ر ث ن ح س`)
/// - Low-Stock Amber Alert Banner (`ميتفورمين أوشك على النفاد · متبقي 4 حبات` + `تجديد العبوة`)
/// - Today's Doses with Edit button, remaining pill counts, and `familyAssisted` audit log
class FamilyRemindersScreen extends StatelessWidget {
  const FamilyRemindersScreen({super.key});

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
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final activeElder = context.watch<SelectedElderCubit>().state.activeElder;
    final allReminders = context.watch<MedicationsCubit>().state;
    final medsCubit = context.read<MedicationsCubit>();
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
            title: l10n.famMedsTitle,
            subtitle: '${activeElder.name} · ${l10n.addReminderScreenSub}',
            userInitials: initials,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. 88% Weekly Adherence Bar Chart Card
                  RafiqFrostedCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              l10n.famWeeklyAdherence,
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
                                l10n.digits('88%'),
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
                              for (final bar in _weekBars)
                                Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Container(
                                      width: 18,
                                      height: 50 * bar.$3,
                                      decoration: BoxDecoration(
                                        color: bar.$3 >= 0.85
                                            ? c.primary
                                            : c.warning,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      l10n.isArabic ? bar.$1 : bar.$2,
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
                  ),
                  const SizedBox(height: 12),

                  // 2. Low-Stock Amber Banner (`ميتفورمين أوشك على النفاد`)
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
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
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
                              ],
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
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                            if (rem.dosage != null || rem.instructions != null)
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
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
