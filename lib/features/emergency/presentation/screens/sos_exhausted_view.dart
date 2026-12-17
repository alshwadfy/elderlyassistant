import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/external_launcher_service.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../family/presentation/cubit/family_cubits.dart';
import '../../../settings/presentation/screens/elder_medical_card_screen.dart';
import '../bloc/emergency_bloc.dart';

/// All Emergency Contacts Exhausted View (Figma Final `1411:7763` `لم يُجب أحد من العائلة`).
///
/// Shown inside [EmergencyScreen] when every family priority contact failed to
/// answer within the 12s per-contact escalation window. Displays per-contact 12s
/// badges, live Emergency Medical Card details for paramedics, a 64dp `123` EMS
/// button, and `إعادة محاولة الاتصال بالعائلة`.
class SosExhaustedView extends StatelessWidget {
  const SosExhaustedView({
    super.key,
    required this.emg,
    required this.onRetryFamily,
    required this.onCancel,
  });

  final EmergencyState emg;
  final VoidCallback onRetryFamily;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final profile = context.watch<SeniorMedicalCardCubit>().profileFor(
      emg.elderId,
    );
    final contacts = emg.emergencyContacts;

    final conditionsText = profile.chronicConditions.isEmpty
        ? (l10n.isArabic ? 'غير محددة' : 'None')
        : profile.chronicConditions.join('، ');
    final allergiesText = profile.effectiveAllergies.isEmpty
        ? (l10n.isArabic ? 'لا يوجد' : 'None')
        : profile.effectiveAllergies.map((a) => a.name).join('، ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: c.emergencySurface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: c.emergency, width: 2),
          ),
          child: Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: c.emergency,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.phone_missed_rounded,
                  color: Colors.white,
                  size: 28,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.isArabic
                          ? 'لم يُجب أحد من العائلة'
                          : 'No Family Member Answered',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: c.emergency,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.digits(
                        l10n.isArabic
                            ? 'تمت محاولة الاتصال بكل جهات الطوارئ (12 ثانية لكل جهة)'
                            : 'Attempted every emergency contact (12 seconds each)',
                      ),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: c.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Per-contact 12s badges
        for (var i = 0; i < contacts.length; i++) ...[
          RafiqFrostedCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            borderRadius: 18,
            borderColor: c.emergencyBorder,
            child: Row(
              children: [
                CircleAvatar(
                  radius: 17,
                  backgroundColor: c.emergencySurface,
                  child: Text(
                    l10n.digits(i + 1),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: c.emergency,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${contacts[i].name} (${contacts[i].relation})',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: c.textPrimary,
                        ),
                      ),
                      Text(
                        l10n.digits(contacts[i].phone),
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: c.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: c.emergencySurface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: c.emergencyBorder),
                  ),
                  child: Text(
                    l10n.digits(
                      l10n.isArabic ? 'لم يرد · 12ث' : 'No answer · 12s',
                    ),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: c.emergency,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (i < contacts.length - 1) const SizedBox(height: 8),
        ],
        const SizedBox(height: 14),

        // Inline Live Emergency Medical Card Summary
        RafiqFrostedCard(
          padding: const EdgeInsets.all(16),
          borderRadius: 22,
          borderColor: c.primary.withValues(alpha: 0.4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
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
                          l10n.isArabic
                              ? 'الملف الطبي للطوارئ (${emg.elderName})'
                              : 'Emergency Medical Card (${emg.elderName})',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        Text(
                          l10n.isArabic
                              ? 'فصيلة الدم: ${profile.bloodType}'
                              : 'Blood Type: ${profile.bloodType}',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: c.emergency,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                l10n.isArabic
                    ? 'الأمراض المزمنة: $conditionsText'
                    : 'Chronic conditions: $conditionsText',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: c.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.isArabic
                    ? 'الحساسية الدوائية: $allergiesText'
                    : 'Critical allergies: $allergiesText',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: c.emergency,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.digits(
                  l10n.isArabic
                      ? 'العنوان: ${emg.sharedAddress}'
                      : 'Address: ${emg.sharedAddress}',
                ),
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: c.textSecondary,
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: () => SafeNavigator.push(
                    context,
                    const ElderMedicalCardScreen(),
                  ),
                  style: OutlinedButton.styleFrom(
                    shape: const StadiumBorder(),
                  ),
                  icon: Icon(Icons.badge_outlined, color: c.primary),
                  label: Text(
                    l10n.isArabic
                        ? 'عرض الملف الطبي الكامل'
                        : 'Open Full Medical Card',
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Big 64dp Red Ambulance CTA
        SizedBox(
          height: 64,
          child: ElevatedButton.icon(
            onPressed: () {
              VibrationService.of(context).sosCriticalAlert();
              ExternalLauncherService.of(context).dialPhone('123');
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(l10n.callingMsg('123 EMS', '123'))),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: c.emergency,
              foregroundColor: Colors.white,
              shape: const StadiumBorder(),
            ),
            icon: const Icon(Icons.emergency_rounded, size: 28),
            label: Text(
              l10n.digits(
                l10n.isArabic
                    ? 'اتصل بالإسعاف 123 الآن'
                    : 'Call Ambulance 123 Now',
              ),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),

        SizedBox(
          height: 54,
          child: ElevatedButton.icon(
            onPressed: () {
              VibrationService.of(context).tap();
              onRetryFamily();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: c.primary,
              foregroundColor: Colors.white,
              shape: const StadiumBorder(),
            ),
            icon: const Icon(Icons.refresh_rounded),
            label: Text(
              l10n.isArabic
                  ? 'إعادة محاولة الاتصال بالعائلة'
                  : 'Retry Calling Family',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
          ),
        ),
        const SizedBox(height: 10),

        SizedBox(
          height: 54,
          child: OutlinedButton(
            onPressed: onCancel,
            style: OutlinedButton.styleFrom(
              backgroundColor: c.surface,
              shape: const StadiumBorder(),
            ),
            child: Text(
              l10n.isArabic
                  ? 'أنا بخير الآن · إلغاء'
                  : 'I am okay now · Cancel',
            ),
          ),
        ),
      ],
    );
  }
}
