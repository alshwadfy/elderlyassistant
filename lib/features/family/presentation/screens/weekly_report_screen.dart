import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/error/app_failure.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/network/rafiq_api_client.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../cubit/family_cubits.dart';
import 'family_portal_header.dart';

/// Weekly Reassurance Report (`223:4041` `التقرير الأسبوعي للطمأنينة`):
/// - Live `GET /api/elders/:elderId/weekly-report` with offline fallback
/// - Circular ring weekly adherence summary
/// - 7-day Mood Trend row (`س ح ن ث ر خ ج`)
/// - Hydration & Movement progress bars
/// - `مشاركة التقرير مع الطبيب (PDF)` wired to `GET /api/elders/:elderId/weekly-report/pdf`
class WeeklyReportScreen extends StatefulWidget {
  const WeeklyReportScreen({super.key});

  @override
  State<WeeklyReportScreen> createState() => _WeeklyReportScreenState();
}

class _WeeklyReportScreenState extends State<WeeklyReportScreen> {
  String? _loadedElderId;
  bool _loadingReport = false;
  bool _downloadingPdf = false;
  String? _loadError;

  int _adherencePercent = 88;
  String? _summaryAr;
  String? _summaryEn;
  int _waterCurrent = 6;
  int _waterGoal = 8;
  int _activeDays = 5;
  static const int _totalDays = 7;
  List<(String dayAr, String dayEn, IconData icon, bool good)> _moodDays =
      _defaultMoodDays;

  static const List<(String dayAr, String dayEn, IconData icon, bool good)>
      _defaultMoodDays = [
    ('س', 'S', Icons.sentiment_very_satisfied_rounded, true),
    ('ح', 'S', Icons.sentiment_satisfied_alt_rounded, true),
    ('ن', 'M', Icons.sentiment_very_satisfied_rounded, true),
    ('ث', 'T', Icons.sentiment_neutral_rounded, false),
    ('ر', 'W', Icons.sentiment_very_satisfied_rounded, true),
    ('خ', 'T', Icons.sentiment_satisfied_alt_rounded, true),
    ('ج', 'F', Icons.sentiment_very_satisfied_rounded, true),
  ];

  RafiqApiClient? _tryApiClient() {
    try {
      return context.read<RafiqApiClient>();
    } catch (_) {
      return null;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final elderId = context.read<SelectedElderCubit>().state.activeElder.elderId;
    if (elderId != _loadedElderId) {
      _loadedElderId = elderId;
      _fetchLiveReport(elderId);
    }
  }

  Future<void> _fetchLiveReport(String elderId) async {
    final api = _tryApiClient();
    if (api == null || !api.isLiveConfigured || elderId.isEmpty) return;

    setState(() {
      _loadingReport = true;
      _loadError = null;
    });

    final isArabic = context.l10n.isArabic;
    final res = await api.fetchWeeklyReport(elderId, isArabic: isArabic);
    if (!mounted) return;

    switch (res) {
      case Failure<Map<String, dynamic>>(:final failure):
        setState(() {
          _loadingReport = false;
          _loadError = failure.message;
        });
      case Success<Map<String, dynamic>>(:final data):
        final payload = data['report'] is Map
            ? Map<String, dynamic>.from(data['report'] as Map)
            : data;
        final rawAdh = payload['adherence_percent'] ??
            payload['adherencePercent'] ??
            payload['adherence_rate'] ??
            payload['medication_adherence_pct'];
        final adherence = rawAdh is num
            ? (rawAdh <= 1.0 && rawAdh > 0 ? (rawAdh * 100).round() : rawAdh.round())
            : _adherencePercent;

        final rawWater = payload['avg_water_cups'] ??
            payload['water_cups'] ??
            payload['hydration_cups'];
        final rawWaterGoal = payload['water_goal_cups'] ?? payload['water_goal'];
        final rawWalkDays = payload['active_movement_days'] ??
            payload['active_days'] ??
            payload['walking_days'];

        final rawMoods = payload['mood_trend'] ?? payload['mood_days'];
        final parsedMoods =
            <(String dayAr, String dayEn, IconData icon, bool good)>[];
        if (rawMoods is List && rawMoods.isNotEmpty) {
          for (var i = 0; i < rawMoods.length && i < 7; i++) {
            final item = rawMoods[i];
            final fallback = _defaultMoodDays[i];
            if (item is Map) {
              final moodStr = (item['mood'] ?? item['status'] ?? '')
                  .toString()
                  .toLowerCase();
              final good = moodStr == 'good' ||
                  moodStr == 'great' ||
                  moodStr == 'happy' ||
                  moodStr == 'fine';
              final icon = moodStr == 'great' || moodStr == 'happy'
                  ? Icons.sentiment_very_satisfied_rounded
                  : (good
                        ? Icons.sentiment_satisfied_alt_rounded
                        : Icons.sentiment_neutral_rounded);
              parsedMoods.add((
                (item['day_ar'] ?? fallback.$1).toString(),
                (item['day_en'] ?? fallback.$2).toString(),
                icon,
                good,
              ));
            }
          }
        }

        setState(() {
          _loadingReport = false;
          _adherencePercent = adherence.clamp(0, 100);
          _summaryAr = payload['summary_ar']?.toString();
          _summaryEn = payload['summary_en']?.toString();
          if (rawWater is num) _waterCurrent = rawWater.round().clamp(0, 20);
          if (rawWaterGoal is num && rawWaterGoal > 0) {
            _waterGoal = rawWaterGoal.round().clamp(1, 20);
          }
          if (rawWalkDays is num) _activeDays = rawWalkDays.round().clamp(0, 7);
          if (parsedMoods.length == 7) {
            _moodDays = parsedMoods;
          }
        });
    }
  }

  Future<void> _sharePdf(String elderId) async {
    final l10n = context.l10n;
    VibrationService.of(context).confirm();
    final api = _tryApiClient();
    if (api == null || !AppConfig.isLiveBackendConfigured) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n.isArabic
                ? 'تم تجهيز تقرير PDF الطبي لمشاركته مع الطبيب ✓'
                : 'Weekly PDF medical summary prepared for sharing ✓',
          ),
        ),
      );
      return;
    }

    setState(() => _downloadingPdf = true);
    final res = await api.fetchWeeklyReportPdf(
      elderId,
      isArabic: l10n.isArabic,
    );
    if (!mounted) return;
    setState(() => _downloadingPdf = false);

    switch (res) {
      case Success<List<int>>(:final data):
        final kb = (data.length / 1024).ceil().clamp(1, 99999);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l10n.isArabic
                  ? 'تم تحميل تقرير PDF الطبي (${l10n.digits(kb)} ك.ب) وجاهز للمشاركة ✓'
                  : 'Weekly PDF medical summary downloaded ($kb KB) and ready to share ✓',
            ),
          ),
        );
      case Failure<List<int>>(:final failure):
        VibrationService.of(context).warning();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(failure.message)),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final elder = context.watch<SelectedElderCubit>().state.activeElder;
    final waterRatio = (_waterCurrent / _waterGoal).clamp(0.0, 1.0);
    final walkRatio = (_activeDays / _totalDays).clamp(0.0, 1.0);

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
                  if (_loadingReport)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 10),
                      child: LinearProgressIndicator(minHeight: 3),
                    ),
                  if (_loadError != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: RafiqFrostedCard(
                        padding: const EdgeInsets.all(12),
                        borderColor: c.warning.withValues(alpha: 0.5),
                        child: Text(
                          _loadError!,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: c.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  RafiqFrostedCard(
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      children: [
                        RafiqCircularRing(
                          progress: _adherencePercent / 100.0,
                          size: 86,
                          strokeWidth: 9,
                          color: c.success,
                          center: Text(
                            l10n.digits('$_adherencePercent%'),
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
                                    ? (_summaryAr ??
                                          'التزام ممتاز بأدوية الصباح والمساء (+4% عن الأسبوع الماضي)')
                                    : (_summaryEn ??
                                          'Strong adherence to morning & evening doses (+4% vs last week)'),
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
                            for (final d in _moodDays)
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
                          trailing: l10n.digits('$_waterCurrent / $_waterGoal'),
                          ratio: waterRatio,
                          color: c.primary,
                        ),
                        const SizedBox(height: 14),
                        _MetricBarRow(
                          icon: Icons.directions_walk_rounded,
                          label: l10n.isArabic
                              ? 'أيام النشاط والحركة'
                              : 'Active Movement Days',
                          trailing: l10n.digits('$_activeDays / $_totalDays'),
                          ratio: walkRatio,
                          color: c.success,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  RafiqGradientButton(
                    label: _downloadingPdf
                        ? (l10n.isArabic
                              ? 'جارٍ تجهيز ملف PDF…'
                              : 'Preparing PDF…')
                        : l10n.famSharePdfBtn,
                    icon: Icons.picture_as_pdf_rounded,
                    onPressed: _downloadingPdf
                        ? null
                        : () => _sharePdf(elder.elderId),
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
