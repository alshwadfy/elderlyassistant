import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/rafiq_sky_header.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../auth/domain/entities/auth_session.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../domain/entities/reminder_entity.dart';
import '../cubit/medications_cubit.dart';

/// Incoming Medication Alarm (`1411:8611` `منبه الدواء الوارد`).
///
/// Triggered from local scheduled notifications or previewed from
/// `MedicationsScreen` / `MedicineAlertsScreen`:
/// - Shows due medication, dosage, meal instructions, and low-stock alert (`<= 5`).
/// - Actions: `أخذت الدواء الآن`, `ذكّرني بعد 10 دقائق (غفوة)`, `تخطي هذه الجرعة`.
class IncomingMedAlarmScreen extends StatelessWidget {
  const IncomingMedAlarmScreen({super.key, this.reminder});

  final ReminderEntity? reminder;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final allReminders = context.watch<MedicationsCubit>().state;
    final medsCubit = context.read<MedicationsCubit>();
    final auth = context.watch<AuthCubit>().state;
    final elderId = (auth.role == UserRole.elder && auth.userId.isNotEmpty)
        ? auth.userId
        : 'elder_nadia';
    final elderName = (auth.role == UserRole.elder && auth.userName.isNotEmpty)
        ? auth.userName
        : 'الحجة نادية سعيد';

    final due =
        reminder ??
        allReminders
            .where((r) => r.elderId == elderId && r.isPending && r.isMedication)
            .firstOrNull ??
        allReminders.where((r) => r.elderId == elderId).firstOrNull;

    final title = due?.title ?? 'ميتفورمين (حبة السكر)';
    final dosage = due?.dosage ?? '500 ملغ';
    final instructions =
        due?.instructions ??
        (l10n.isArabic
            ? 'حبة واحدة بعد الغداء مباشرة مع كوب ماء'
            : '1 tablet right after lunch with water');
    final timeStr = l10n.digits(
      due?.formattedTime(isArabic: l10n.isArabic) ?? '1:30 م',
    );
    final isLowStock = due?.isLowStock ?? false;
    final remainingPills = due?.remainingPills ?? 4;

    return RafiqMeshScaffold(
      body: Column(
        children: [
          RafiqSkyHeader(
            title: l10n.incomingMedAlarmTitle,
            subtitle: l10n.isArabic
                ? 'تنبيه مجدول محلياً على جهازك · $timeStr'
                : 'Local scheduled reminder · $timeStr',
            onBack: () => Navigator.of(context).maybePop(),
            backLabel: l10n.back,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RafiqFrostedCard(
                    padding: const EdgeInsets.all(20),
                    borderColor: c.primary.withValues(alpha: 0.45),
                    child: Column(
                      children: [
                        Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            color: c.primaryContainer,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.medication_rounded,
                            size: 34,
                            color: c.primary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: c.primaryContainer,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            l10n.isArabic
                                ? 'الجرعة المستحقة الآن · $timeStr'
                                : 'Due Now · $timeStr',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: c.primary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '$title — $dosage',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          instructions,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: c.textSecondary,
                          ),
                        ),
                        if (isLowStock) ...[
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: c.warningSurface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: c.warning.withValues(alpha: 0.45),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.warning_amber_rounded,
                                  color: c.warning,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    l10n.isArabic
                                        ? 'المتبقي في العبوة: ${l10n.digits(remainingPills)} حبات · تم تنبيه فاطمة'
                                        : 'Remaining in box: $remainingPills pills · Fatima notified',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: c.warning,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  RafiqGradientButton(
                    key: const Key('alarm_take_now_btn'),
                    label: l10n.isArabic
                        ? 'أخذت الدواء الآن'
                        : 'I Took the Medicine Now',
                    icon: Icons.check_circle_rounded,
                    height: 58,
                    onPressed: () {
                      VibrationService.of(context).confirm();
                      if (due != null) {
                        medsCubit.setStatus(
                          due.reminderId,
                          ReminderStatus.completed,
                          actor: DoseLoggedBy.elder,
                          actorName: elderName,
                        );
                      }
                      Navigator.of(context).maybePop();
                    },
                  ),
                  const SizedBox(height: 12),
                  SafeTap(
                    key: const Key('alarm_snooze_btn'),
                    minHeight: 54,
                    borderRadius: BorderRadius.circular(18),
                    onTap: () {
                      VibrationService.of(context).tap();
                      if (due != null) {
                        medsCubit.snoozeReminder(due.reminderId, minutes: 10);
                      }
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            l10n.isArabic
                                ? 'تم تأجيل التذكير 10 دقائق'
                                : 'Reminder snoozed for 10 minutes',
                          ),
                        ),
                      );
                      Navigator.of(context).maybePop();
                    },
                    child: Container(
                      height: 54,
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: c.primary, width: 1.5),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.notifications_active_outlined, color: c.primary),
                          const SizedBox(width: 8),
                          Text(
                            l10n.snooze10MinBtn,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: c.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 50,
                    child: OutlinedButton(
                      key: const Key('alarm_skip_btn'),
                      onPressed: () {
                        VibrationService.of(context).warning();
                        if (due != null) {
                          medsCubit.setStatus(
                            due.reminderId,
                            ReminderStatus.skipped,
                            actor: DoseLoggedBy.elder,
                            actorName: elderName,
                          );
                        }
                        Navigator.of(context).maybePop();
                      },
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      child: Text(
                        l10n.isArabic ? 'تخطي هذه الجرعة' : 'Skip This Dose',
                        style: const TextStyle(fontWeight: FontWeight.w700),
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
