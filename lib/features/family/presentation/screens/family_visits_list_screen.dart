import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/external_launcher_service.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../healthcare/domain/entities/visit_plan_entity.dart';
import '../../../healthcare/presentation/cubit/healthcare_cubits.dart';
import '../cubit/family_cubits.dart';
import 'family_add_edit_visit_screen.dart';
import 'family_portal_header.dart';

/// Family Medical Visits List (`223:4373` `الزيارات الطبية للوالد`):
/// - `القادمة | السابقة` segmented switcher
/// - Blue gradient hero Upcoming Visit card with `ذكرني قبل الموعد` toggle + Edit
/// - Past visits with clinical notes + `+ تسجيل زيارة جديدة` CTA
class FamilyVisitsListScreen extends StatefulWidget {
  const FamilyVisitsListScreen({super.key});

  @override
  State<FamilyVisitsListScreen> createState() => _FamilyVisitsListScreenState();
}

class _FamilyVisitsListScreenState extends State<FamilyVisitsListScreen> {
  int _tabIndex = 0; // 0: القادمة, 1: السابقة

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final selectedElder = context.watch<SelectedElderCubit>().state.activeElder;
    final allVisits = context.watch<VisitsCubit>().state;
    final visitsCubit = context.read<VisitsCubit>();
    final initials = context.select<AuthCubit, String>((b) => b.state.initials);

    final elderVisits = allVisits
        .where((v) => v.elderId == selectedElder.elderId)
        .toList(growable: false);
    final upcoming = elderVisits
        .where((v) => v.status == VisitStatus.upcoming)
        .toList(growable: false);
    final past = elderVisits
        .where((v) => v.status == VisitStatus.past)
        .toList(growable: false);

    return RafiqMeshScaffold(
      body: Column(
        children: [
          FamilyPortalHeader(
            title: l10n.famVisitsTitle,
            subtitle:
                '${selectedElder.name} · ${l10n.isArabic ? "سجل زيارات العائلة" : "Family visit log"}',
            userInitials: initials,
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RafiqSegmentedControl<int>(
                    selected: _tabIndex,
                    items: [
                      (
                        value: 0,
                        label:
                            '${l10n.famVisitsUpcomingTab} (${l10n.digits(upcoming.length)})',
                      ),
                      (
                        value: 1,
                        label:
                            '${l10n.famVisitsPastTab} (${l10n.digits(past.length)})',
                      ),
                    ],
                    onChanged: (idx) => setState(() => _tabIndex = idx),
                  ),
                  const SizedBox(height: 14),
                  if (_tabIndex == 0) ...[
                    if (upcoming.isEmpty)
                      RafiqFrostedCard(
                        padding: const EdgeInsets.all(22),
                        child: Text(
                          l10n.noUpcomingVisitTitle,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: c.textSecondary,
                          ),
                        ),
                      )
                    else
                      for (var i = 0; i < upcoming.length; i++) ...[
                        _UpcomingVisitHeroCard(
                          visit: upcoming[i],
                          isPrimaryHero: i == 0,
                          onToggleReminder: (enabled) {
                            VibrationService.of(context).tap();
                            visitsCubit.updateVisit(
                              upcoming[i].copyWith(reminderEnabled: enabled),
                            );
                          },
                          onEdit: () => SafeNavigator.push(
                            context,
                            FamilyAddEditVisitScreen(
                              existingVisit: upcoming[i],
                            ),
                          ),
                          onCancel: () {
                            VibrationService.of(context).warning();
                            visitsCubit.cancelVisit(upcoming[i].appointmentId);
                          },
                        ),
                        const SizedBox(height: 12),
                      ],
                  ] else ...[
                    if (past.isEmpty)
                      RafiqFrostedCard(
                        padding: const EdgeInsets.all(22),
                        child: Text(
                          l10n.isArabic
                              ? 'لا توجد زيارات سابقة مسجّلة بعد.'
                              : 'No past visits recorded yet.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: c.textSecondary,
                          ),
                        ),
                      )
                    else
                      for (final v in past) ...[
                        _PastVisitCard(
                          visit: v,
                          onEdit: () => SafeNavigator.push(
                            context,
                            FamilyAddEditVisitScreen(existingVisit: v),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                  ],
                  const SizedBox(height: 6),
                  RafiqGradientButton(
                    label: l10n.famAddVisitBtn,
                    icon: Icons.add_rounded,
                    onPressed: () => SafeNavigator.push(
                      context,
                      const FamilyAddEditVisitScreen(),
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

class _UpcomingVisitHeroCard extends StatelessWidget {
  const _UpcomingVisitHeroCard({
    required this.visit,
    required this.isPrimaryHero,
    required this.onToggleReminder,
    required this.onEdit,
    required this.onCancel,
  });

  final VisitPlanEntity visit;
  final bool isPrimaryHero;
  final ValueChanged<bool> onToggleReminder;
  final VoidCallback onEdit;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;

    if (isPrimaryHero) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1F5BD8), Color(0xFF2E6FEA)],
          ),
          borderRadius: BorderRadius.circular(26),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF1F5BD8).withValues(alpha: 0.28),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    l10n.upcomingVisitBadge,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: onEdit,
                  tooltip: l10n.editBtn,
                  icon: const Icon(Icons.edit_outlined, color: Colors.white),
                ),
              ],
            ),
            Text(
              visit.hospitalName,
              style: const TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            Text(
              '${visit.doctorName} · ${visit.specialty}',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: Colors.white.withValues(alpha: 0.92),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_today_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${l10n.digits(visit.dateLabel(isArabic: l10n.isArabic))} · ${l10n.digits(visit.timeLabel(isArabic: l10n.isArabic))}',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(
                  Icons.person_pin_circle_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${l10n.assignedCompanionLabel}: ${visit.companionName}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () {
                    ExternalLauncherService.of(
                      context,
                    ).dialPhone(visit.companionPhone);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          l10n.callingMsg(
                            visit.companionName,
                            visit.companionPhone,
                          ),
                        ),
                      ),
                    );
                  },
                  icon: const Icon(
                    Icons.phone_in_talk_rounded,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
            Material(
              type: MaterialType.transparency,
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: visit.reminderEnabled,
                activeThumbColor: const Color(0xFF1F5BD8),
                activeTrackColor: Colors.white,
                onChanged: onToggleReminder,
                title: Text(
                  l10n.famRemindBeforeVisit,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onEdit,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.6),
                      ),
                      shape: const StadiumBorder(),
                      minimumSize: const Size(0, 44),
                    ),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: Text(l10n.editBtn),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    key: Key('cancel_hero_visit_${visit.appointmentId}'),
                    onPressed: onCancel,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.6),
                      ),
                      shape: const StadiumBorder(),
                      minimumSize: const Size(0, 44),
                    ),
                    icon: const Icon(Icons.cancel_outlined, size: 18),
                    label: Text(l10n.cancel),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return RafiqFrostedCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  visit.hospitalName,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: c.textPrimary,
                  ),
                ),
              ),
              TextButton(onPressed: onEdit, child: Text(l10n.editBtn)),
              TextButton(
                onPressed: onCancel,
                child: Text(l10n.cancel, style: TextStyle(color: c.emergency)),
              ),
            ],
          ),
          Text(
            '${visit.doctorName} · ${l10n.digits(visit.dateLabel(isArabic: l10n.isArabic))} (${l10n.digits(visit.timeLabel(isArabic: l10n.isArabic))})',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: c.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _PastVisitCard extends StatelessWidget {
  const _PastVisitCard({required this.visit, required this.onEdit});

  final VisitPlanEntity visit;
  final VoidCallback onEdit;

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
              Expanded(
                child: Text(
                  visit.hospitalName,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: c.textPrimary,
                  ),
                ),
              ),
              IconButton(
                onPressed: onEdit,
                icon: Icon(Icons.edit_outlined, color: c.primary),
              ),
            ],
          ),
          Text(
            '${visit.doctorName} · ${l10n.digits(visit.dateLabel(isArabic: l10n.isArabic))}',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: c.primary,
            ),
          ),
          if (visit.familyNote.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: c.surfaceVariant.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                visit.familyNote,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: c.textSecondary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
