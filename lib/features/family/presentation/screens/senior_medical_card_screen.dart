import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/external_launcher_service.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../medications/presentation/cubit/medications_cubit.dart';
import '../../domain/entities/family_portal_models.dart';
import '../cubit/family_cubits.dart';
import 'edit_senior_medical_card_screen.dart';
import 'family_portal_header.dart';

/// Senior Medical Card (`1411:12359` `الملف الطبي للوالد`):
/// - Blood type hero badge (`O+`), red Allergy warnings with severity (`خطورة عالية`),
///   Chronic Conditions, Care Profile (`largeTextVoice` / etc.)
/// - Multi-Doctor `1:N` Treating Physicians list with one-tap phone call
/// - Active Medications synced live from `MedicationsCubit`
/// - `تعديل الملف الطبي` button -> `EditSeniorMedicalCardScreen`
class SeniorMedicalCardScreen extends StatelessWidget {
  const SeniorMedicalCardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final elder = context.watch<SelectedElderCubit>().state.activeElder;
    final profile = context.watch<SeniorMedicalCardCubit>().profileFor(
      elder.elderId,
    );
    final meds = context
        .watch<MedicationsCubit>()
        .state
        .where((r) => r.elderId == elder.elderId && r.isMedication)
        .toList(growable: false);

    return RafiqMeshScaffold(
      body: Column(
        children: [
          FamilyPortalHeader(
            title: l10n.famMedicalCardTitle,
            subtitle:
                '${elder.name} · ${l10n.digits(elder.age)} ${l10n.isArabic ? "سنة" : "yrs"}',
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
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: c.emergencySurface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: c.emergencyBorder,
                              width: 1.6,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            profile.bloodType,
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: c.emergency,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.famBloodTypeLabel,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: c.textSecondary,
                                ),
                              ),
                              Text(
                                elder.name,
                                style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  color: c.textPrimary,
                                ),
                              ),
                              Text(
                                profile.updatedLabel(isArabic: l10n.isArabic),
                                style: TextStyle(
                                  fontSize: 12.5,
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
                  const SizedBox(height: 12),
                  RafiqFrostedCard(
                    padding: const EdgeInsets.all(16),
                    borderColor: c.emergencyBorder,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              color: c.emergency,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              l10n.famAllergiesLabel,
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                                color: c.emergency,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final allergy in profile.effectiveAllergies)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: c.emergencySurface,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: c.emergencyBorder),
                                ),
                                child: Text(
                                  '${allergy.name} (${allergy.severity.label(isArabic: l10n.isArabic)})',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: c.emergency,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  RafiqFrostedCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.famChronicLabel,
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final cond in profile.chronicConditions)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: c.primaryContainer,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  cond,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: c.primary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: c.surfaceVariant,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.accessibility_new_rounded,
                                color: c.primary,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  profile.careProfile.title(
                                    isArabic: l10n.isArabic,
                                  ),
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: c.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (profile.emergencyNotes.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(
                            profile.emergencyNotes,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final doc in profile.effectiveDoctors)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: RafiqFrostedCard(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: c.primaryContainer,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(
                                Icons.medical_services_rounded,
                                color: c.primary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    doc.isPrimary
                                        ? l10n.famTreatingDoctorLabel
                                        : (l10n.isArabic
                                              ? 'طبيب متابع'
                                              : 'Specialist Doctor'),
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: c.textSecondary,
                                    ),
                                  ),
                                  Text(
                                    doc.name,
                                    style: TextStyle(
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w800,
                                      color: c.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    doc.specialty,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: c.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: l10n.callBtn,
                              onPressed: () {
                                VibrationService.of(context).tap();
                                ExternalLauncherService.of(
                                  context,
                                ).dialPhone(doc.phone);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      l10n.callingMsg(doc.name, doc.phone),
                                    ),
                                  ),
                                );
                              },
                              icon: Icon(
                                Icons.phone_in_talk_rounded,
                                color: c.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  RafiqFrostedCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.isArabic
                              ? 'الأدوية المنتظمة حالياً'
                              : 'Current Regular Medications',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        for (final m in meds)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.medication_outlined,
                                  size: 18,
                                  color: c.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${m.title} · ${m.dosage ?? ""}',
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                      color: c.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  RafiqGradientButton(
                    label: l10n.famEditMedicalCardTitle,
                    icon: Icons.edit_note_rounded,
                    onPressed: () => SafeNavigator.push(
                      context,
                      EditSeniorMedicalCardScreen(profile: profile),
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
