import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../emergency/domain/entities/emergency_alert_record.dart';
import '../../../emergency/presentation/bloc/emergency_bloc.dart';
import '../../domain/entities/family_portal_models.dart';
import '../cubit/family_cubits.dart';
import 'family_active_sos_screen.dart';
import 'family_incoming_sos_screen.dart';
import 'family_portal_header.dart';
import 'family_reminders_screen.dart';
import 'weekly_report_screen.dart';

/// Family Notifications Center (`223:4237` `مركز تنبيهات العائلة`):
/// - 4-way segmented filter (`الكل | الأدوية | الطوارئ | اليومي`)
/// - Live Emergency SOS cards synced with `FamilyAlertsCubit`
/// - Categorized Today / Yesterday feed from `FamilyNotificationsCubit`
class FamilyAlertsScreen extends StatefulWidget {
  const FamilyAlertsScreen({super.key});

  @override
  State<FamilyAlertsScreen> createState() => _FamilyAlertsScreenState();
}

class _FamilyAlertsScreenState extends State<FamilyAlertsScreen> {
  FamilyNotificationCategory _category = FamilyNotificationCategory.all;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final selectedElderId = context.select<SelectedElderCubit, String>(
      (b) => b.state.selectedElderId,
    );
    final alerts = context
        .watch<FamilyAlertsCubit>()
        .state
        .where((a) => selectedElderId.isEmpty || a.elderId == selectedElderId)
        .toList(growable: false);
    final alertsCubit = context.read<FamilyAlertsCubit>();
    final feed = context.watch<FamilyNotificationsCubit>().state;
    final notifsCubit = context.read<FamilyNotificationsCubit>();
    final caregiverName = context.select<AuthCubit, String>(
      (b) => b.state.firstName,
    );
    final initials = context.select<AuthCubit, String>((b) => b.state.initials);

    final showSosSection =
        _category == FamilyNotificationCategory.all ||
        _category == FamilyNotificationCategory.sos;

    final elderFeed = feed
        .where(
          (item) =>
              selectedElderId.isEmpty ||
              item.elderId.isEmpty ||
              item.elderId == selectedElderId,
        )
        .toList(growable: false);
    final unreadCount = elderFeed.where((n) => !n.isRead).length;

    final filteredFeed = elderFeed
        .where((item) {
          if (_category == FamilyNotificationCategory.all) return true;
          return item.category == _category;
        })
        .toList(growable: false);

    return RafiqMeshScaffold(
      body: Column(
        children: [
          FamilyPortalHeader(
            title: l10n.familyAlertsTab,
            subtitle: l10n.isArabic
                ? 'متابعة فورية لطلبات الاستغاثة والتنبيهات الصحية'
                : 'Real-time SOS & health alerts for your family',
            userInitials: initials,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RafiqSegmentedControl<FamilyNotificationCategory>(
                    selected: _category,
                    items: [
                      (
                        value: FamilyNotificationCategory.all,
                        label: l10n.famFilterAll,
                      ),
                      (
                        value: FamilyNotificationCategory.meds,
                        label: l10n.famFilterMeds,
                      ),
                      (
                        value: FamilyNotificationCategory.sos,
                        label: l10n.famFilterSos,
                      ),
                      (
                        value: FamilyNotificationCategory.daily,
                        label: l10n.famFilterDaily,
                      ),
                    ],
                    onChanged: (cat) {
                      VibrationService.of(context).tap();
                      setState(() => _category = cat);
                    },
                  ),
                  if (unreadCount > 0) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton.icon(
                        key: const Key('family_mark_all_read_btn'),
                        onPressed: () {
                          VibrationService.of(context).tap();
                          notifsCubit.markAllRead();
                        },
                        icon: const Icon(Icons.done_all_rounded, size: 18),
                        label: Text(
                          l10n.isArabic
                              ? 'تحديد الكل كمقروء'
                              : 'Mark all read',
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  if (showSosSection)
                    for (final alert in alerts)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: alert.isActive
                                ? c.emergencySurface
                                : (alert.isAcknowledged
                                      ? c.successSurface
                                      : c.surface),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: alert.isActive
                                  ? c.emergencyBorder
                                  : (alert.isAcknowledged
                                        ? c.successBorder
                                        : c.cardBorder),
                              width: 1.6,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    alert.elderName,
                                    style: TextStyle(
                                      fontSize: 18,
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
                                      color: c.surface,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      _statusText(alert.status, l10n),
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: alert.isActive
                                            ? c.emergency
                                            : (alert.isAcknowledged
                                                  ? c.success
                                                  : c.textSecondary),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                l10n.digits(
                                  alert.sourceLabel(isArabic: l10n.isArabic),
                                ),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: c.textSecondary,
                                ),
                              ),
                              Text(
                                l10n.digits(alert.address),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: c.textPrimary,
                                ),
                              ),
                              if (alert.respondedBy != null) ...[
                                const SizedBox(height: 6),
                                Text(
                                  l10n.helpRespondedBanner(alert.respondedBy!),
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: c.success,
                                  ),
                                ),
                              ],
                              if (alert.isActive) ...[
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: SizedBox(
                                        height: 50,
                                        child: ElevatedButton(
                                          onPressed: () {
                                            VibrationService.of(
                                              context,
                                            ).confirm();
                                            alertsCubit.acknowledgeAlert(
                                              alert.alertId,
                                              caregiverName,
                                            );
                                          },
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: c.success,
                                            foregroundColor: Colors.white,
                                            shape: const StadiumBorder(),
                                          ),
                                          child: Text(l10n.respondNowBtn),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    OutlinedButton(
                                      onPressed: () => SafeNavigator.push(
                                        context,
                                        FamilyIncomingSosScreen(alert: alert),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size(84, 50),
                                        shape: const StadiumBorder(),
                                      ),
                                      child: Text(
                                        l10n.isArabic ? 'الخريطة' : 'Map',
                                      ),
                                    ),
                                  ],
                                ),
                              ] else if (alert.isAcknowledged) ...[
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: SizedBox(
                                        height: 48,
                                        child: OutlinedButton(
                                          onPressed: () {
                                            VibrationService.of(
                                              context,
                                            ).confirm();
                                            alertsCubit.resolveAlert(
                                              alert.alertId,
                                            );
                                          },
                                          style: OutlinedButton.styleFrom(
                                            shape: const StadiumBorder(),
                                          ),
                                          child: Text(l10n.markResolvedBtn),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    TextButton(
                                      onPressed: () => SafeNavigator.push(
                                        context,
                                        FamilyActiveSosScreen(
                                          alertId: alert.alertId,
                                        ),
                                      ),
                                      child: Text(l10n.famActiveSosTitle),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                  for (final notif in filteredFeed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: RafiqFrostedCard(
                        padding: const EdgeInsets.all(14),
                        borderRadius: 18,
                        borderColor: !notif.isRead
                            ? c.primary.withValues(alpha: 0.45)
                            : null,
                        onTap: () {
                          VibrationService.of(context).tap();
                          final target = notif.targetScreen;
                          if (target == 'sos' ||
                              notif.category ==
                                  FamilyNotificationCategory.sos) {
                            final matchedAlert =
                                alerts
                                    .where((a) => a.alertId == notif.referenceId)
                                    .firstOrNull ??
                                alerts.firstOrNull;
                            if (matchedAlert != null) {
                              SafeNavigator.push(
                                context,
                                matchedAlert.isAcknowledged
                                    ? FamilyActiveSosScreen(
                                        alertId: matchedAlert.alertId,
                                      )
                                    : FamilyIncomingSosScreen(
                                        alert: matchedAlert,
                                      ),
                              );
                            }
                          } else if (target == 'reminders' ||
                              notif.category ==
                                  FamilyNotificationCategory.meds) {
                            SafeNavigator.push(
                              context,
                              const FamilyRemindersScreen(),
                            );
                          } else if (target == 'weekly_report' ||
                              notif.category ==
                                  FamilyNotificationCategory.daily) {
                            SafeNavigator.push(
                              context,
                              const WeeklyReportScreen(),
                            );
                          }
                        },
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: notif.isCritical
                                    ? c.emergencySurface
                                    : c.primaryContainer,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                _iconFor(notif.category),
                                size: 20,
                                color: notif.isCritical
                                    ? c.emergency
                                    : c.primary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          notif.title(isArabic: l10n.isArabic),
                                          style: TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w800,
                                            color: c.textPrimary,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        l10n.digits(
                                          notif.timeLabel(
                                            isArabic: l10n.isArabic,
                                          ),
                                        ),
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: c.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    l10n.digits(
                                      notif.subtitle(isArabic: l10n.isArabic),
                                    ),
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

  IconData _iconFor(FamilyNotificationCategory cat) {
    return switch (cat) {
      FamilyNotificationCategory.meds => Icons.medication_rounded,
      FamilyNotificationCategory.sos => Icons.emergency_rounded,
      FamilyNotificationCategory.daily => Icons.wb_sunny_rounded,
      FamilyNotificationCategory.all => Icons.notifications_rounded,
    };
  }

  String _statusText(AlertEscalationStatus status, AppLocalizations l10n) {
    return switch (status) {
      AlertEscalationStatus.active => l10n.needsResponseBadge,
      AlertEscalationStatus.acknowledged => l10n.contactStatusResponded,
      AlertEscalationStatus.resolved =>
        l10n.isArabic ? 'تم الاطمئنان' : 'Resolved',
      AlertEscalationStatus.cancelled => l10n.isArabic ? 'ملغى' : 'Cancelled',
    };
  }
}
