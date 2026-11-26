import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../cubit/family_cubits.dart';
import 'family_portal_header.dart';

/// Weekly Reassurance Report (`223:4041` `التقرير الأسبوعي للطمأنينة`):
/// - `88%` circular ring weekly adherence summary
/// - 7-day Mood Trend row (`س ح ن ث ر خ ج`)
/// - Hydration (`6/8`) & Movement (`5/7`) progress bars
/// - `مشاركة التقرير مع الطبيب (PDF)` CTA
class WeeklyReportScreen extends StatelessWidget {
  const WeeklyReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final elder = context.watch<SelectedElderCubit>().state.activeElder;

    const moodDays = <(String dayAr, String dayEn, IconData icon, bool good)>[
      ('س', 'S', Icons.sentiment_very_satisfied_rounded, true),
      ('ح', 'S', Icons.sentiment_satisfied_alt_rounded, true),
      ('ن', 'M', Icons.sentiment_very_satisfied_rounded, true),
      ('ث', 'T', Icons.sentiment_neutral_rounded, false),
      ('ر', 'W', Icons.sentiment_very_satisfied_rounded, true),
      ('خ', 'T', Icons.sentiment_satisfied_alt_rounded, true),
      ('ج', 'F', Icons.sentiment_very_satisfied_rounded, true),
    ];

    return RafiqMeshScaffold(
      body: Column(
        children: [
          FamilyPortalHeader(
            title: l10n.famWeeklyTitle,
            subtitle:
                '${elder.name} · ${l10n.isArabic ? "ملخص آخر 7 أيام" : "Last 7 days summary"}',
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RafiqFrostedCard(
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      children: [
                        RafiqCircularRing(
                          progress: 0.88,
                          size: 86,
                          strokeWidth: 9,
                          color: c.success,
                          center: Text(
                            l10n.digits('88%'),
                            style: TextStyle(
                              fontSize: 20,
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
                                l10n.famWeeklyAdherence,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: c.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                l10n.isArabic
                                    ? 'التزام ممتاز بأدوية الصباح والمساء (+4% عن الأسبوع الماضي)'
                                    : 'Strong adherence to morning & evening doses (+4% vs last week)',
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
                  const SizedBox(height: 14),
                  RafiqFrostedCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.isArabic
                              ? 'المزاج العام خلال الأسبوع'
                              : '7-Day Mood Trend',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            for (final d in moodDays)
                              Column(
                                children: [
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: d.$4
                                          ? c.successSurface
                                          : c.warningSurface,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      d.$3,
                                      size: 22,
                                      color: d.$4 ? c.success : c.warning,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    l10n.isArabic ? d.$1 : d.$2,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: c.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  RafiqFrostedCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _MetricBarRow(
                          icon: Icons.water_drop_rounded,
                          label: l10n.isArabic
                              ? 'شرب الماء اليومي'
                              : 'Daily Hydration',
                          trailing: l10n.digits('6 / 8'),
                          ratio: 6 / 8,
                          color: c.primary,
                        ),
                        const SizedBox(height: 14),
                        _MetricBarRow(
                          icon: Icons.directions_walk_rounded,
                          label: l10n.isArabic
                              ? 'أيام النشاط والحركة'
                              : 'Active Movement Days',
                          trailing: l10n.digits('5 / 7'),
                          ratio: 5 / 7,
                          color: c.success,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  RafiqGradientButton(
                    label: l10n.famSharePdfBtn,
                    icon: Icons.picture_as_pdf_rounded,
                    onPressed: () {
                      VibrationService.of(context).confirm();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            l10n.isArabic
                                ? 'تم تجهيز تقرير PDF الطبي لمشاركته مع الطبيب ✓'
                                : 'Weekly PDF medical summary prepared for sharing ✓',
                          ),
                        ),
                      );
                    },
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

class _MetricBarRow extends StatelessWidget {
  const _MetricBarRow({
    required this.icon,
    required this.label,
    required this.trailing,
    required this.ratio,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String trailing;
  final double ratio;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: c.textPrimary,
                ),
              ),
            ),
            Text(
              trailing,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: ratio,
          minHeight: 9,
          borderRadius: BorderRadius.circular(999),
          backgroundColor: c.primaryContainer,
          color: color,
        ),
      ],
    );
  }
}
