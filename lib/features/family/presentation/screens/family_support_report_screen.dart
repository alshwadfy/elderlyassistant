import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../domain/entities/family_portal_models.dart';
import '../cubit/family_cubits.dart';
import 'family_portal_header.dart';

/// Caregiver Technical Support Report (`1411:12668` `الإبلاغ عن مشكلة للإدارة`).
///
/// Backed by Table #20 `SupportReport`:
/// - Categories: `alerts | voice | linking | technical`
/// - Strictly for technical support — zero Elder medical PII.
class FamilySupportReportScreen extends StatefulWidget {
  const FamilySupportReportScreen({super.key});

  @override
  State<FamilySupportReportScreen> createState() =>
      _FamilySupportReportScreenState();
}

class _FamilySupportReportScreenState extends State<FamilySupportReportScreen> {
  final TapThrottle _throttle = TapThrottle();
  final TextEditingController _descCtrl = TextEditingController();
  SupportReportCategory _category = SupportReportCategory.alerts;
  bool _submitting = false;

  @override
  void dispose() {
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = context.l10n;
    final desc = _descCtrl.text.trim();
    if (desc.isEmpty) {
      VibrationService.of(context).warning();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n.isArabic
                ? 'يرجى كتابة تفاصيل المشكلة قبل الإرسال'
                : 'Please enter problem details before submitting',
          ),
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final created = await context.read<SupportReportsCubit>().submitReport(
        category: _category,
        description: desc,
      );
      if (!mounted) return;
      setState(() => _submitting = false);
      _descCtrl.clear();
      VibrationService.of(context).confirm();

      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
            l10n.isArabic ? 'تم إرسال البلاغ للإدارة' : 'Support Report Sent',
          ),
          content: Text(
            l10n.isArabic
                ? 'تم استلام البلاغ رقم #${created.reportId} وسيراجعه فريق الدعم التقني.'
                : 'Report #${created.reportId} received for technical review.',
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(l10n.isArabic ? 'حسناً' : 'OK'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      VibrationService.of(context).warning();
      final errText = e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            errText.isNotEmpty
                ? errText
                : (l10n.isArabic
                      ? 'تعذر إرسال البلاغ حالياً. يرجى المحاولة لاحقاً.'
                      : 'Could not send support report right now. Please try again.'),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final reports = context.watch<SupportReportsCubit>().state;

    return RafiqMeshScaffold(
      body: Column(
        children: [
          FamilyPortalHeader(
            title: l10n.supportReportTitle,
            subtitle: l10n.isArabic
                ? 'للدعم التقني فقط · بدون بيانات طبية'
                : 'Technical Support Only · Zero Medical PII',
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RafiqFrostedCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l10n.isArabic
                              ? 'اختر نوع المشكلة'
                              : 'Select Issue Category',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final cat in SupportReportCategory.values)
                              ChoiceChip(
                                label: Text(cat.label(isArabic: l10n.isArabic)),
                                selected: _category == cat,
                                onSelected: (_) =>
                                    setState(() => _category = cat),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          l10n.isArabic ? 'تفاصيل المشكلة' : 'Issue Details',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          key: const Key('support_report_desc_field'),
                          controller: _descCtrl,
                          maxLines: 3,
                          decoration: InputDecoration(
                            hintText: l10n.isArabic
                                ? 'مثال: تذكير الساعة 8 صباحاً لم يصدر صوتاً بعد تحديث الهاتف.'
                                : 'e.g. 8 AM reminder notification had no sound after update.',
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: c.warningSurface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: c.warning.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Text(
                            l10n.isArabic
                                ? 'تنبيه: للدعم التقني فقط — يرجى عدم كتابة أي بيانات طبية.'
                                : 'Notice: Technical support only — do not include any personal medical data.',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        RafiqGradientButton(
                          key: const Key('support_report_submit_btn'),
                          label: _submitting
                              ? (l10n.isArabic ? 'جارٍ الإرسال…' : 'Sending…')
                              : l10n.supportReportSubmitBtn,
                          icon: Icons.send_rounded,
                          onPressed: _submitting
                              ? null
                              : () => _throttle.run(_submit),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.isArabic ? 'بلاغاتي السابقة' : 'Previous Reports',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final r in reports)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: RafiqFrostedCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '#${r.reportId} · ${r.category.label(isArabic: l10n.isArabic)}',
                                  style: TextStyle(
                                    fontSize: 14,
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
                                    color: r.isResolved
                                        ? c.successSurface
                                        : c.warningSurface,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    r.isResolved
                                        ? (l10n.isArabic
                                              ? 'تم الحل'
                                              : 'Resolved')
                                        : (l10n.isArabic
                                              ? 'قيد المراجعة'
                                              : 'Pending'),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: r.isResolved
                                          ? c.success
                                          : c.warning,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              r.description,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: c.textSecondary,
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
}
