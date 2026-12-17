import 'package:flutter/material.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/external_launcher_service.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/rafiq_sky_header.dart';

/// Emergency Cancelled Safely Screen (Figma Final `1411:7726` `تم إلغاء الطوارئ بأمان`).
///
/// Shown after the elder cancels the 12s SOS countdown or dismisses an active alert,
/// reassuring them that no alert was sent and keeping one-tap family call accessible.
class SosCancelledScreen extends StatelessWidget {
  const SosCancelledScreen({
    super.key,
    this.primaryFamilyName,
    this.primaryFamilyPhone,
    this.wasAlreadyDispatched = false,
  });

  final String? primaryFamilyName;
  final String? primaryFamilyPhone;
  final bool wasAlreadyDispatched;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final familyName = (primaryFamilyName?.trim().isNotEmpty ?? false)
        ? primaryFamilyName!.trim()
        : (l10n.isArabic ? 'فاطمة' : 'Fatima');
    final familyPhone = (primaryFamilyPhone?.trim().isNotEmpty ?? false)
        ? primaryFamilyPhone!.trim()
        : '+20 10 1234 5678';
    final subtitleText = wasAlreadyDispatched
        ? (l10n.isArabic
              ? 'تم إيقاف التنبيه وإبلاغ عائلتك بأنك بخير'
              : 'Alert stopped and your family was notified you are safe')
        : (l10n.isArabic
              ? 'لم يُرسل أي تنبيه لعائلتك'
              : 'No alert was sent to your family');
    final cardBodyText = wasAlreadyDispatched
        ? (l10n.isArabic
              ? 'أُرسل إشعار إلغاء فوري لعائلتك بأنك بخير · يمكنك المتابعة باطمئنان'
              : 'Your family has been notified that the alert was cancelled and you are safe.')
        : (l10n.isArabic
              ? 'لم يُرسل أي تنبيه لعائلتك · يمكنك المتابعة باطمئنان'
              : 'No alert was sent to your family · You can continue with peace of mind.');

    return RafiqMeshScaffold(
      body: Column(
        children: [
          RafiqSkyHeader(
            title: l10n.isArabic
                ? 'تم إلغاء الطوارئ بأمان'
                : 'Emergency Cancelled Safely',
            subtitle: subtitleText,
            showSosPill: false,
            onBack: () => Navigator.of(context).maybePop(),
            backLabel: l10n.back,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 104,
                      height: 104,
                      decoration: BoxDecoration(
                        color: c.successSurface,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.success, width: 2.5),
                      ),
                      child: Icon(
                        Icons.verified_user_rounded,
                        size: 52,
                        color: c.success,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  RafiqFrostedCard(
                    padding: const EdgeInsets.all(20),
                    borderRadius: 24,
                    borderColor: c.successBorder,
                    backgroundColor: c.successSurface,
                    child: Column(
                      children: [
                        Text(
                          l10n.isArabic
                              ? 'تم إلغاء الطوارئ بأمان'
                              : 'Emergency Cancelled Safely',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          cardBodyText,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: c.textSecondary,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  RafiqGradientButton(
                    label: l10n.isArabic
                        ? 'العودة إلى الرئيسية'
                        : 'Back to Home',
                    icon: Icons.home_rounded,
                    height: 58,
                    onPressed: () {
                      VibrationService.of(context).tap();
                      Navigator.of(context).maybePop();
                    },
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 54,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        VibrationService.of(context).tap();
                        ExternalLauncherService.of(
                          context,
                        ).dialPhone(familyPhone);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              l10n.callingMsg(familyName, familyPhone),
                            ),
                          ),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        backgroundColor: c.surface,
                        shape: const StadiumBorder(),
                      ),
                      icon: Icon(
                        Icons.phone_in_talk_rounded,
                        color: c.primary,
                      ),
                      label: Text(
                        l10n.isArabic
                            ? 'اتصل بـ $familyName'
                            : 'Call $familyName',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: c.primary,
                        ),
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
