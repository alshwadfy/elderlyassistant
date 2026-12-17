import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/external_launcher_service.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/utils/date_formatters.dart';
import '../../../../core/widgets/platform_broadcast_banner.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../auth/domain/entities/auth_session.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../emergency/domain/entities/emergency_alert_record.dart';
import '../../../emergency/presentation/bloc/emergency_bloc.dart';
import '../../../healthcare/domain/entities/visit_plan_entity.dart';
import '../../../healthcare/presentation/cubit/healthcare_cubits.dart';
import '../../../medications/presentation/cubit/medications_cubit.dart';
import '../../domain/entities/linked_elder_entity.dart';
import '../cubit/family_cubits.dart';
import 'family_account_settings_screen.dart';
import 'family_active_sos_screen.dart';
import 'family_incoming_sos_screen.dart';
import 'family_linking_screen.dart';
import 'family_portal_header.dart';
import 'family_saved_hospitals_screen.dart';
import 'family_support_report_screen.dart';
import 'family_visits_list_screen.dart';
import 'safe_location_screen.dart';
import 'senior_medical_card_screen.dart';
import 'weekly_report_screen.dart';

/// Family Reassurance Dashboard (`223:3584` `لوحة الطمأنينة`):
/// - Senior selector pills (`الحجة نادية سعيد | كمال فاروق`)
/// - Live Emergency SOS Banner -> opens `FamilyIncomingSosScreen` or `FamilyActiveSosScreen`
/// - `طمأنينة اليوم` Frosted Card with `RafiqCircularRing` (`completed/total جرعات`)
/// - **2×2 Bento Grid**: `إدارة الأدوية`, `الزيارات الطبية`, `الموقع الآمن`, `تقرير الأسبوع`
/// - Quick Medical Card & Skipped-Dose check-in call
class FamilyOverviewScreen extends StatelessWidget {
  const FamilyOverviewScreen({super.key, required this.onSwitchTab});

  final ValueChanged<int> onSwitchTab;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final auth = context.watch<AuthCubit>().state;
    final alerts = context.watch<FamilyAlertsCubit>().state;
    final allReminders = context.watch<MedicationsCubit>().state;
    final allVisits = context.watch<VisitsCubit>().state;
    final selectedState = context.watch<SelectedElderCubit>().state;
    final activeElder = selectedState.activeElder;

    final elderReminders = allReminders
        .where((r) => r.elderId == activeElder.elderId)
        .toList(growable: false);
    final completedCount = elderReminders.where((r) => r.isCompleted).length;
    final skippedRem = elderReminders.where((r) => r.isSkipped).firstOrNull;
    final ratio = elderReminders.isEmpty
        ? 1.0
        : completedCount / elderReminders.length;

    final openAlert = alerts.where((a) => a.isActive).firstOrNull;
    final ackAlert = alerts.where((a) => a.isAcknowledged).firstOrNull;

    final nextVisit = allVisits
        .where(
          (v) =>
              v.elderId == activeElder.elderId &&
              v.status == VisitStatus.upcoming,
        )
        .firstOrNull;

    final caregiverName = auth.role == UserRole.family
        ? auth.userName
        : 'فاطمة حسن';
    final caregiverInitials = auth.role == UserRole.family
        ? auth.initials
        : 'ف.ح';

    final headerDate = DateFormatters.formatShortDate(
      DateTime.now(),
      isArabic: l10n.isArabic,
    );

    if (!selectedState.hasElders) {
      return RafiqMeshScaffold(
        body: Column(
          children: [
            FamilyPortalHeader(
              title: l10n.familyGreeting(caregiverName),
              subtitle:
                  '${l10n.famReassuranceTitle} · ${l10n.familyDateHeader(l10n.digits(headerDate))}',
              userInitials: caregiverInitials,
              onAvatarTap: () => SafeNavigator.push(
                context,
                const FamilyAccountSettingsScreen(),
              ),
            ),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: RafiqFrostedCard(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.link_rounded,
                          size: 48,
                          color: c.primary,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          l10n.isArabic
                              ? 'لا يوجد حساب كبير سن مرتبط بعد'
                              : 'No Linked Elder Account Yet',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          l10n.isArabic
                              ? 'أدخل كود الربط (٦ أرقام) أو رقم هاتف الوالد لبدء المتابعة.'
                              : 'Enter the 6-digit pairing code or elder phone number to link.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: c.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        RafiqGradientButton(
                          label: l10n.isArabic
                              ? 'ربط حساب الوالد الآن'
                              : 'Link Elder Account Now',
                          icon: Icons.person_add_alt_1_rounded,
                          onPressed: () => SafeNavigator.push(
                            context,
                            const FamilyLinkingScreen(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return RafiqMeshScaffold(
      body: Column(
        children: [
          FamilyPortalHeader(
            title: l10n.familyGreeting(caregiverName),
            subtitle:
                '${l10n.famReassuranceTitle} · ${l10n.familyDateHeader(l10n.digits(headerDate))}',
            userInitials: caregiverInitials,
            onAvatarTap: () => SafeNavigator.push(
              context,
              const FamilyAccountSettingsScreen(),
            ),
            bottomChild: _ElderSwitcherBar(
              elders: selectedState.elders,
              selectedElderId: selectedState.selectedElderId,
              onSelect: (id) {
                VibrationService.of(context).tap();
                context.read<SelectedElderCubit>().selectElder(id);
              },
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const PlatformBroadcastBanner(isFamilyRole: true),
                  if (openAlert != null)
                    _OpenAlertCard(
                      alert: openAlert,
                      onRespondTap: () => SafeNavigator.push(
                        context,
                        FamilyIncomingSosScreen(alert: openAlert),
                      ),
                    )
                  else if (ackAlert != null)
                    _AcknowledgedAlertBanner(
                      alert: ackAlert,
                      onOpenMap: () => SafeNavigator.push(
                        context,
                        FamilyActiveSosScreen(alertId: ackAlert.alertId),
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: c.successSurface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: c.successBorder),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.verified_rounded, color: c.success),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              l10n.isArabic
                                  ? 'جميع أفراد العائلة بخير حالياً ✓'
                                  : 'All linked elders are safe right now ✓',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: c.success,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 14),

                  // Hero Reassurance Ring Card (`طمأنينة اليوم`)
                  RafiqFrostedCard(
                    padding: const EdgeInsets.all(18),
                    borderRadius: 24,
                    child: Row(
                      children: [
                        RafiqCircularRing(
                          progress: ratio,
                          size: 86,
                          strokeWidth: 9,
                          color: c.primary,
                          center: Text(
                            '${l10n.digits(completedCount)}/${l10n.digits(elderReminders.length)}',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.famTodayReassurance,
                                style: TextStyle(
                                  fontSize: 18.5,
                                  fontWeight: FontWeight.w800,
                                  color: c.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${activeElder.name} · ${activeElder.conditions(isArabic: l10n.isArabic)}',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: c.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  _MiniStatusChip(
                                    icon: Icons.sentiment_satisfied_alt_rounded,
                                    label: l10n.isArabic
                                        ? 'المزاج: بخير'
                                        : 'Mood: Good',
                                    bg: c.successSurface,
                                    fg: c.success,
                                  ),
                                  _MiniStatusChip(
                                    icon: Icons.home_rounded,
                                    label: l10n.isArabic
                                        ? 'في المنزل'
                                        : 'At Home',
                                    bg: c.primaryContainer,
                                    fg: c.primary,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  if (skippedRem != null) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: c.warningSurface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: c.warning.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.info_outline_rounded, color: c.warning),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${l10n.statusSkipped}: ${skippedRem.title}',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: c.textPrimary,
                                  ),
                                ),
                                Text(
                                  l10n.digits(
                                    skippedRem.formattedTime(
                                      isArabic: l10n.isArabic,
                                    ),
                                  ),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: c.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () {
                              ExternalLauncherService.of(
                                context,
                              ).dialPhone(activeElder.phone);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    l10n.callingMsg(
                                      activeElder.name,
                                      activeElder.phone,
                                    ),
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(Icons.call_rounded, size: 18),
                            label: Text(l10n.famCheckInCall),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],

                  // 2×2 Bento Grid (`إدارة الأدوية | الزيارات الطبية / الموقع الآمن | تقرير الأسبوع`)
                  Row(
                    children: [
                      Expanded(
                        child: _BentoCard(
                          icon: Icons.medication_rounded,
                          iconColor: c.primary,
                          iconBg: const Color(0xFFE0ECFF),
                          title: l10n.famBentoMeds,
                          subtitle:
                              '${l10n.digits(completedCount)} / ${l10n.digits(elderReminders.length)} ${l10n.doneRemindersKpi}',
                          onTap: () => onSwitchTab(1),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _BentoCard(
                          icon: Icons.calendar_month_rounded,
                          iconColor: c.success,
                          iconBg: const Color(0xFFE6F4EA),
                          title: l10n.famBentoVisits,
                          subtitle: nextVisit != null
                              ? '${nextVisit.hospitalName} · ${l10n.digits(nextVisit.dateLabel(isArabic: l10n.isArabic))}'
                              : l10n.famVisitsUpcomingTab,
                          onTap: () => SafeNavigator.push(
                            context,
                            const FamilyVisitsListScreen(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _BentoCard(
                          icon: Icons.location_on_rounded,
                          iconColor: const Color(0xFFB45309),
                          iconBg: const Color(0xFFFEF3C7),
                          title: l10n.homeAddressLabel,
                          subtitle: l10n.isArabic
                              ? 'عنوان المنزل المحفوظ'
                              : 'Saved Home Address',
                          onTap: () => SafeNavigator.push(
                            context,
                            const SafeLocationScreen(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _BentoCard(
                          icon: Icons.insights_rounded,
                          iconColor: const Color(0xFF6D28D9),
                          iconBg: const Color(0xFFEDE9FE),
                          title: l10n.famBentoWeeklyReport,
                          subtitle: l10n.isArabic
                              ? 'التزام أسبوعي ٨٨٪'
                              : '88% weekly adherence',
                          onTap: () => SafeNavigator.push(
                            context,
                            const WeeklyReportScreen(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Caregiver-Managed Private Saved Hospitals Quick Tile
                  SafeTap(
                    key: const Key('family_saved_hospitals_tile'),
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => SafeNavigator.push(
                      context,
                      const FamilySavedHospitalsScreen(),
                    ),
                    child: RafiqFrostedCard(
                      padding: const EdgeInsets.all(15),
                      borderRadius: 20,
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: c.primaryContainer,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              Icons.local_hospital_rounded,
                              color: c.primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.isArabic
                                      ? 'المستشفيات المسجّلة للعائلة'
                                      : 'Family-Saved Hospitals',
                                  style: TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w800,
                                    color: c.textPrimary,
                                  ),
                                ),
                                Text(
                                  l10n.isArabic
                                      ? 'إضافة وتعديل مستشفيات الوالد الخاصة وأرقامها وإحداثياتها'
                                      : 'Add & edit private hospitals, phones & coordinates',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: c.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: c.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Senior Emergency Medical Card Quick Tile
                  SafeTap(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => SafeNavigator.push(
                      context,
                      const SeniorMedicalCardScreen(),
                    ),
                    child: RafiqFrostedCard(
                      padding: const EdgeInsets.all(15),
                      borderRadius: 20,
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: c.emergencySurface,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              Icons.medical_information_rounded,
                              color: c.emergency,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.famMedicalCardTitle,
                                  style: TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w800,
                                    color: c.textPrimary,
                                  ),
                                ),
                                Text(
                                  l10n.isArabic
                                      ? 'فصيلة الدم والحساسية والطبيب المعالج'
                                      : 'Blood type, allergies & treating physician',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: c.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: c.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Caregiver Technical Support Report (`#20 SupportReport`)
                  SafeTap(
                    key: const Key('family_support_report_tile'),
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => SafeNavigator.push(
                      context,
                      const FamilySupportReportScreen(),
                    ),
                    child: RafiqFrostedCard(
                      padding: const EdgeInsets.all(15),
                      borderRadius: 20,
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: c.warningSurface,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              Icons.support_agent_rounded,
                              color: c.warning,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.supportReportTitle,
                                  style: TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w800,
                                    color: c.textPrimary,
                                  ),
                                ),
                                Text(
                                  l10n.isArabic
                                      ? 'إرسال بلاغ تقني لفريق الإدارة (بدون بيانات طبية)'
                                      : 'Send technical bug or alert report to Admin',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: c.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: c.textSecondary,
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
}

class _ElderSwitcherBar extends StatelessWidget {
  const _ElderSwitcherBar({
    required this.elders,
    required this.selectedElderId,
    required this.onSelect,
  });

  final List<LinkedElderEntity> elders;
  final String selectedElderId;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final elder in elders)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: SafeTap(
                minHeight: 48,
                borderRadius: BorderRadius.circular(999),
                onTap: () => onSelect(elder.elderId),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: elder.elderId == selectedElderId
                        ? c.primary
                        : c.surface.withValues(alpha: 0.90),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: elder.elderId == selectedElderId
                          ? c.primary
                          : c.cardBorder,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${elder.name} (${elder.relation(isArabic: l10n.isArabic)})',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: elder.elderId == selectedElderId
                              ? Colors.white
                              : c.textPrimary,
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

class _MiniStatusChip extends StatelessWidget {
  const _MiniStatusChip({
    required this.icon,
    required this.label,
    required this.bg,
    required this.fg,
  });

  final IconData icon;
  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class _BentoCard extends StatelessWidget {
  const _BentoCard({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    return SafeTap(
      minHeight: 118,
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: RafiqFrostedCard(
        padding: const EdgeInsets.all(14),
        borderRadius: 22,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: c.isDark ? c.primaryContainer : iconBg,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                icon,
                color: c.isDark ? c.primary : iconColor,
                size: 22,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: c.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OpenAlertCard extends StatelessWidget {
  const _OpenAlertCard({required this.alert, required this.onRespondTap});

  final EmergencyAlertRecord alert;
  final VoidCallback onRespondTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.emergencySurface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: c.emergencyBorder, width: 1.6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: c.emergency),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  l10n.needsResponseBadge,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: c.emergency,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${alert.elderName} - ${l10n.isArabic ? "طلب مساعدة" : "Help Requested"}',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: c.textPrimary,
            ),
          ),
          Text(
            l10n.digits(alert.sourceLabel(isArabic: l10n.isArabic)),
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: c.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              onPressed: onRespondTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: c.emergency,
                foregroundColor: Colors.white,
                shape: const StadiumBorder(),
              ),
              icon: const Icon(Icons.arrow_forward_rounded, size: 18),
              label: Text(l10n.viewAlertAndRespond),
            ),
          ),
        ],
      ),
    );
  }
}

class _AcknowledgedAlertBanner extends StatelessWidget {
  const _AcknowledgedAlertBanner({
    required this.alert,
    required this.onOpenMap,
  });

  final EmergencyAlertRecord alert;
  final VoidCallback onOpenMap;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    return SafeTap(
      borderRadius: BorderRadius.circular(20),
      onTap: onOpenMap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: c.successSurface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: c.successBorder, width: 1.5),
        ),
        child: Row(
          children: [
            Icon(Icons.directions_car_rounded, color: c.success),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '${l10n.famActiveSosTitle} · ${alert.elderName}',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: c.success,
                ),
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: c.success),
          ],
        ),
      ),
    );
  }
}
