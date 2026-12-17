import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/external_launcher_service.dart';
import '../../../../core/services/tts_service.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/rafiq_sky_header.dart';
import '../../../auth/domain/entities/auth_session.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../family/domain/entities/family_portal_models.dart';
import '../../../family/presentation/cubit/family_cubits.dart';
import '../../../medications/presentation/cubit/medications_cubit.dart';
import '../cubit/app_settings_cubit.dart';

/// Elder Read-Only Offline Emergency Medical Card (`1411:8539` `ملفي الطبي`).
///
/// Matches `DEMO-7`:
/// - Cached 100% locally via `FamilyRepositoryImpl` (`SharedPreferences`) for Airplane Mode.
/// - Strictly Read-Only on Elder Mobile (zero edit buttons).
/// - `اقرأ بياناتي الطبية بصوت واضح` uses offline Native OS TTS (`TtsService`),
///   with an interactive audio overlay sheet (`1411:23807`).
class ElderMedicalCardScreen extends StatelessWidget {
  const ElderMedicalCardScreen({super.key});

  String _buildSpeechScript({
    required String elderName,
    required SeniorMedicalProfile profile,
    required List<String> medTitles,
    required bool isArabic,
  }) {
    final allergies = profile.effectiveAllergies.map((a) => a.name).join('، ');
    final conditions = profile.chronicConditions.join('، ');
    final doc = profile.resolvedDoctorName;
    final medsText = medTitles.isEmpty
        ? (isArabic ? 'لا توجد أدوية مسجلة' : 'no active medications')
        : medTitles.join('، ');

    if (isArabic) {
      return 'البيانات الطبية لـ $elderName. '
          'فصيلة الدم ${profile.bloodType}. '
          'الحساسية الدوائية الشديدة: ${allergies.isEmpty ? "لا يوجد" : allergies}. '
          'الأمراض المزمنة: ${conditions.isEmpty ? "لا يوجد" : conditions}. '
          'الأدوية اليومية: $medsText. '
          'الطبيب المعالج: $doc، هاتف ${profile.resolvedDoctorPhone}.';
    }
    return 'Medical summary for $elderName. '
        'Blood type ${profile.bloodType}. '
        'Allergies: ${allergies.isEmpty ? "None" : allergies}. '
        'Chronic conditions: ${conditions.isEmpty ? "None" : conditions}. '
        'Daily medications: $medsText. '
        'Treating physician: $doc, phone ${profile.resolvedDoctorPhone}.';
  }

  Future<void> _openReadAloudSheet(
    BuildContext context, {
    required String script,
  }) async {
    final l10n = context.l10n;
    final tts = TtsService.of(context);
    final speechRate = context.read<AppSettingsCubit>().state.numericSpeechRate;
    VibrationService.of(context).confirm();
    await tts.speak(script, isArabic: l10n.isArabic, speechRate: speechRate);
    if (!context.mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.rafiqColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetCtx) {
        final c = sheetCtx.rafiqColors;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: c.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.volume_up_rounded, color: c.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.isArabic
                              ? 'قراءة بياناتي الطبية بصوت'
                              : 'Reading Medical Card Aloud',
                          style: TextStyle(
                            fontSize: 17.5,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        Text(
                          l10n.isArabic
                              ? 'يعمل بدون إنترنت عبر صوت الجهاز'
                              : 'Offline Native OS Voice Engine',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: c.success,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: c.surfaceVariant,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.cardBorder),
                ),
                child: Text(
                  script,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: c.textPrimary,
                    height: 1.45,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 50,
                      child: OutlinedButton.icon(
                        key: const Key('tts_replay_btn'),
                        onPressed: () => tts.speak(
                          script,
                          isArabic: l10n.isArabic,
                          speechRate: speechRate,
                        ),
                        style: OutlinedButton.styleFrom(
                          shape: const StadiumBorder(),
                        ),
                        icon: const Icon(Icons.replay_rounded),
                        label: Text(l10n.replayReadingBtn),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 50,
                      child: ElevatedButton.icon(
                        key: const Key('tts_stop_btn'),
                        onPressed: () async {
                          await tts.stop();
                          if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: c.emergency,
                          foregroundColor: Colors.white,
                          shape: const StadiumBorder(),
                        ),
                        icon: const Icon(Icons.stop_rounded),
                        label: Text(l10n.stopReadingBtn),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            ),
          ),
        );
      },
    );
    await tts.stop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final auth = context.watch<AuthCubit>().state;
    final elderId = (auth.role == UserRole.elder && auth.userId.isNotEmpty)
        ? auth.userId
        : 'elder_nadia';
    final elderName = (auth.role == UserRole.elder && auth.userName.isNotEmpty)
        ? auth.userName
        : 'الحجة نادية سعيد';

    final elders = context.watch<LinkedEldersCubit>().state;
    final linked = elders.where((e) => e.elderId == elderId).firstOrNull;
    final elderAge = linked?.age ?? 69;

    final profile = context.watch<SeniorMedicalCardCubit>().profileFor(elderId);
    final meds = context
        .watch<MedicationsCubit>()
        .state
        .where((r) => r.elderId == elderId && r.isMedication)
        .toList(growable: false);

    final script = _buildSpeechScript(
      elderName: elderName,
      profile: profile,
      medTitles: meds.map((m) => m.title).toList(growable: false),
      isArabic: l10n.isArabic,
    );

    return RafiqMeshScaffold(
      body: Column(
        children: [
          RafiqSkyHeader(
            title: l10n.elderMedicalCardTitle,
            subtitle: l10n.isArabic
                ? 'للقراءة والطوارئ · يعمل بدون إنترنت'
                : 'Read-Only Emergency Card · Works Offline',
            onBack: () => Navigator.of(context).maybePop(),
            backLabel: l10n.back,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Blood Type & 123 Ready Hero Card
                  RafiqFrostedCard(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          constraints: const BoxConstraints(
                            minWidth: 72,
                            minHeight: 74,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: c.emergencySurface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: c.emergencyBorder,
                              width: 1.6,
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                profile.bloodType,
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: c.emergency,
                                ),
                              ),
                              Text(
                                l10n.famBloodTypeLabel,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: c.emergency,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: c.successSurface,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  l10n.isArabic
                                      ? 'بطاقة إسعاف 123 جاهزة'
                                      : 'EMS 123 Card Ready',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: c.success,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                elderName,
                                style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  color: c.textPrimary,
                                ),
                              ),
                              Text(
                                '${l10n.digits(elderAge)} ${l10n.isArabic ? "سنة" : "yrs"}${profile.birthDate(isArabic: l10n.isArabic).isNotEmpty ? " · ${profile.birthDate(isArabic: l10n.isArabic)}" : ""}',
                                style: TextStyle(
                                  fontSize: 13,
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

                  // Read Aloud Offline CTA (`اقرأ بياناتي الطبية بصوت واضح`)
                  RafiqGradientButton(
                    key: const Key('elder_read_medical_card_btn'),
                    label: l10n.readMedicalCardAloudBtn,
                    icon: Icons.record_voice_over_rounded,
                    height: 58,
                    onPressed: () =>
                        _openReadAloudSheet(context, script: script),
                  ),
                  const SizedBox(height: 14),

                  // Severe Allergies (`خطورة عالية`)
                  RafiqFrostedCard(
                    padding: const EdgeInsets.all(16),
                    borderColor: c.emergencyBorder,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: c.emergency,
                                  ),
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: c.emergencySurface,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                (profile.effectiveAllergies.firstOrNull?.severity ??
                                        AllergySeverity.high)
                                    .label(isArabic: l10n.isArabic),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: c.emergency,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        for (final allergy in profile.effectiveAllergies)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.isArabic
                                      ? 'حساسية شديدة: ${allergy.name}'
                                      : 'Severe Allergy: ${allergy.name}',
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800,
                                    color: c.textPrimary,
                                  ),
                                ),
                                if (allergy.note(isArabic: l10n.isArabic).isNotEmpty)
                                  Text(
                                    allergy.note(isArabic: l10n.isArabic),
                                    style: TextStyle(
                                      fontSize: 13,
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

                  // Accessibility Care Profile (`وضع مريح`)
                  RafiqFrostedCard(
                    padding: const EdgeInsets.all(16),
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
                            Icons.accessibility_new_rounded,
                            color: c.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                profile.careProfile.title(
                                  isArabic: l10n.isArabic,
                                ),
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  color: c.textPrimary,
                                ),
                              ),
                              Text(
                                profile.careProfile.subtitle(
                                  isArabic: l10n.isArabic,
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
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Chronic Conditions & Daily Medications
                  RafiqFrostedCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.famChronicLabel,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final cond in profile.chronicConditions)
                              Chip(label: Text(cond)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          l10n.isArabic
                              ? 'الأدوية اليومية المطابقة للحالة'
                              : 'Daily Medications',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final m in meds)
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
                                  m.title,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: c.primary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Treating Doctors (1:N, 1-tap Call)
                  for (final doc in profile.effectiveDoctors)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: RafiqFrostedCard(
                        padding: const EdgeInsets.all(14),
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
                                    doc.name,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: c.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    '${doc.specialty} · ${l10n.digits(doc.phone)}',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: c.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            ElevatedButton.icon(
                              onPressed: () {
                                VibrationService.of(context).tap();
                                ExternalLauncherService.of(
                                  context,
                                ).dialPhone(doc.phone);
                              },
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(84, 48),
                                shape: const StadiumBorder(),
                              ),
                              icon: const Icon(Icons.call_rounded, size: 18),
                              label: Text(l10n.callBtn),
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
