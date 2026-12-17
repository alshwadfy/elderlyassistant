import 'package:flutter/material.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/medicine_scanner_service.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../screens/family_portal_header.dart';

/// Printed Medicine Box OCR Screen (`1411:12102` `مسح علبة الدواء`).
///
/// Follows `MEDICINE_BOX_SCANNER_GUIDE.md` & `OS-1`:
/// - Scans printed Egyptian medicine packaging ONLY (never handwritten prescriptions).
/// - Extracts strictly 4 printed fields: Name, Strength, Form, Pills-in-box.
/// - Returns `MedicineBoxScanResult` to `FamilyAddReminderScreen` for caregiver
///   verification before saving.
class MedicineBoxScannerScreen extends StatefulWidget {
  const MedicineBoxScannerScreen({super.key});

  @override
  State<MedicineBoxScannerScreen> createState() =>
      _MedicineBoxScannerScreenState();
}

class _MedicineBoxScannerScreenState extends State<MedicineBoxScannerScreen> {
  bool _isScanning = false;
  MedicineBoxScanResult? _result;
  String? _errorMsg;

  Future<void> _scanFromSource({required bool fromCamera}) async {
    final l10n = context.l10n;
    final svc = MedicineScannerService.of(context);
    setState(() {
      _isScanning = true;
      _errorMsg = null;
    });

    try {
      final picked = await svc.pickBoxImage(fromCamera: fromCamera);
      if (!mounted) return;
      if (picked == null) {
        setState(() {
          _isScanning = false;
          _errorMsg = l10n.isArabic
              ? 'لم يتم التقاط صورة. يمكنك تجربة المسح التجريبي أو الإدخال يدوياً.'
              : 'No image selected. Try demo scan or enter details manually.';
        });
        return;
      }

      final res = await svc.scanImage(picked);
      if (!mounted) return;
      res.fold(
        onSuccess: (scan) {
          if (scan.detected) {
            VibrationService.of(context).confirm();
            setState(() {
              _isScanning = false;
              _result = scan;
            });
          } else {
            VibrationService.of(context).warning();
            setState(() {
              _isScanning = false;
              _result = null;
              _errorMsg = l10n.isArabic
                  ? 'لم نتمكن من قراءة العلبة بوضوح — أعد التصوير أو أدخل البيانات يدوياً.'
                  : 'Could not read the box clearly — retry or enter manually.';
            });
          }
        },
        onFailure: (_) {
          VibrationService.of(context).warning();
          setState(() {
            _isScanning = false;
            _errorMsg = l10n.isArabic
                ? 'تعذر الاتصال بخدمة المسح — يمكنك الإدخال يدوياً.'
                : 'Scanner service unavailable — please enter details manually.';
          });
        },
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isScanning = false;
        _errorMsg = l10n.isArabic
            ? 'تعذر الاتصال بخدمة المسح — يمكنك الإدخال يدوياً.'
            : 'Scanner service unavailable — please enter details manually.';
      });
    }
  }

  void _runDemoScan() {
    VibrationService.of(context).confirm();
    final demo = MedicineScannerService.of(context).simulateDemoScan();
    setState(() {
      _errorMsg = null;
      _result = demo;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final result = _result;

    return RafiqMeshScaffold(
      body: Column(
        children: [
          FamilyPortalHeader(
            title: l10n.scanMedBoxTitle,
            subtitle: l10n.isArabic ? 'OCR · 4 حقول فقط' : 'OCR · 4 Fields Only',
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
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 18,
                          ),
                          decoration: BoxDecoration(
                            color: c.surfaceVariant,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: c.primary, width: 1.5),
                          ),
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: result != null
                                      ? c.successSurface
                                      : c.primaryContainer,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  result != null
                                      ? (l10n.isArabic
                                            ? 'تم التقاط العلبة المطبوعة'
                                            : 'Printed Box Captured')
                                      : (l10n.isArabic
                                            ? 'جاهز لمسح العلبة المطبوعة'
                                            : 'Ready to Scan Printed Box'),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: result != null
                                        ? c.success
                                        : c.primary,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Icon(
                                Icons.document_scanner_rounded,
                                size: 42,
                                color: c.primary,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                result != null
                                    ? '${result.nameEn ?? result.nameAr ?? ""} ${result.strength ?? ""} · ${result.pillsPerBox ?? ""}'
                                    : (l10n.isArabic
                                          ? 'وجّه الكاميرا للعلبة المطبوعة فقط (بدون روشتات)'
                                          : 'Point camera at printed medicine box only (no prescriptions)'),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: c.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (_isScanning)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        else ...[
                          Row(
                            children: [
                              Expanded(
                                child: SizedBox(
                                  height: 48,
                                  child: ElevatedButton.icon(
                                    key: const Key('scan_camera_btn'),
                                    onPressed: () =>
                                        _scanFromSource(fromCamera: true),
                                    style: ElevatedButton.styleFrom(
                                      shape: const StadiumBorder(),
                                    ),
                                    icon: const Icon(Icons.camera_alt_rounded),
                                    label: Text(
                                      l10n.isArabic ? 'الكاميرا' : 'Camera',
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: SizedBox(
                                  height: 48,
                                  child: OutlinedButton.icon(
                                    key: const Key('scan_gallery_btn'),
                                    onPressed: () =>
                                        _scanFromSource(fromCamera: false),
                                    style: OutlinedButton.styleFrom(
                                      shape: const StadiumBorder(),
                                    ),
                                    icon: const Icon(
                                      Icons.photo_library_outlined,
                                    ),
                                    label: Text(
                                      l10n.isArabic ? 'المعرض' : 'Gallery',
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          TextButton.icon(
                            key: const Key('scan_demo_btn'),
                            onPressed: _runDemoScan,
                            icon: const Icon(Icons.auto_awesome_rounded),
                            label: Text(
                              l10n.isArabic
                                  ? 'مسح تجريبي (Glucophage 500 mg)'
                                  : 'Demo Scan (Glucophage 500 mg)',
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (_errorMsg != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: c.warningSurface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: c.warning.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Text(
                        _errorMsg!,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                  ],
                  if (result != null) ...[
                    const SizedBox(height: 14),
                    RafiqFrostedCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l10n.isArabic
                                ? 'الحقول المستخرجة تلقائياً (4 حقول):'
                                : 'Automatically Extracted (4 Fields):',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: c.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          _OcrFieldRow(
                            label: l10n.isArabic
                                ? 'الاسم التجاري:'
                                : 'Brand Name:',
                            value: result.displayName,
                          ),
                          _OcrFieldRow(
                            label: l10n.isArabic ? 'التركيز:' : 'Strength:',
                            value: result.strength ?? '-',
                          ),
                          _OcrFieldRow(
                            label: l10n.isArabic ? 'الشكل الدوائي:' : 'Form:',
                            value: result.formLabel(isArabic: l10n.isArabic),
                          ),
                          _OcrFieldRow(
                            label: l10n.isArabic
                                ? 'عدد الحبات بالعلبة:'
                                : 'Box Count:',
                            value: result.pillsPerBox != null
                                ? (l10n.isArabic
                                      ? '${l10n.digits(result.pillsPerBox!)} حبة'
                                      : '${result.pillsPerBox} pills')
                                : '-',
                          ),
                          const SizedBox(height: 8),
                          Text(
                            l10n.isArabic
                                ? 'ملاحظة: مواعيد الجرعات يُدخلها مقدم الرعاية يدوياً في الخطوة التالية.'
                                : 'Note: Caregiver enters dose frequency & times manually in the next step.',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    RafiqGradientButton(
                      key: const Key('ocr_confirm_fill_btn'),
                      label: l10n.isArabic
                          ? 'تأكيد وتعبئة الحقول الأربعة'
                          : 'Confirm & Fill 4 Fields',
                      icon: Icons.check_circle_outline_rounded,
                      onPressed: () {
                        VibrationService.of(context).confirm();
                        Navigator.of(context).pop(result);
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

class _OcrFieldRow extends StatelessWidget {
  const _OcrFieldRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: c.surfaceVariant,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.cardBorder),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: c.textSecondary,
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: c.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
