import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/rafiq_sky_header.dart';
import '../../domain/entities/emergency_contact_entity.dart';
import '../cubit/family_cubits.dart';

/// Revoke Caregiver Link Screen (Figma Final `1411:8576` `إلغاء ربط مقدم رعاية`).
///
/// Gives the elder full control to revoke a linked caregiver while protecting
/// against removing the last remaining emergency contact.
class RevokeCaregiverScreen extends StatelessWidget {
  const RevokeCaregiverScreen({super.key, required this.contact});

  final EmergencyContactEntity contact;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final allContacts = context.watch<FamilyContactsCubit>().state;

    final remainingEmergency = allContacts
        .where((e) => e.isEmergencyContact && e.contactId != contact.contactId)
        .toList(growable: false);
    final isLastEmergencyContact =
        contact.isEmergencyContact && remainingEmergency.isEmpty;

    return RafiqMeshScaffold(
      body: Column(
        children: [
          RafiqSkyHeader(
            title: l10n.isArabic
                ? 'إلغاء ربط مقدم رعاية'
                : 'Revoke Caregiver Access',
            subtitle: '${contact.name} · ${contact.relation}',
            onBack: () => Navigator.of(context).maybePop(),
            backLabel: l10n.back,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RafiqFrostedCard(
                    padding: const EdgeInsets.all(18),
                    borderRadius: 22,
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: c.primaryContainer,
                          child: Icon(
                            Icons.person_off_outlined,
                            color: c.primary,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${contact.name} · ${contact.relation}',
                                style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  color: c.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                l10n.digits(contact.phone),
                                style: TextStyle(
                                  fontSize: 15,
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
                    borderRadius: 20,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.isArabic
                              ? 'ماذا يعني إلغاء الربط؟'
                              : 'What happens when access is revoked?',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          l10n.isArabic
                              ? '• لن يتمكن ${contact.name} من عرض أدويتك أو بطاقتك الطبية.\n• لن تصله تنبيهات الطوارئ بعد الآن.'
                              : '• ${contact.name} will no longer view your medications or medical card.\n• They will stop receiving emergency SOS alerts.',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: c.textSecondary,
                            height: 1.55,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (isLastEmergencyContact)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: c.emergencySurface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: c.emergency, width: 1.8),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            color: c.emergency,
                            size: 28,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              l10n.isArabic
                                  ? 'لا يمكن إلغاء ربط آخر جهة طوارئ — أضف جهة طوارئ أخرى أولاً'
                                  : 'Cannot revoke your last emergency contact — please add another emergency contact first.',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: c.emergency,
                                height: 1.45,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: c.successSurface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: c.successBorder, width: 1.5),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.verified_user_outlined,
                            color: c.success,
                            size: 26,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              l10n.isArabic
                                  ? 'سيظل مرتبطاً بحسابك: ${remainingEmergency.map((e) => e.name).join("، ")}'
                                  : 'Will remain linked to your account: ${remainingEmergency.map((e) => e.name).join(", ")}',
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
                  const SizedBox(height: 22),
                  SizedBox(
                    height: 56,
                    child: ElevatedButton.icon(
                      key: const Key('confirm_revoke_caregiver_btn'),
                      onPressed: () {
                        final cubit = context.read<FamilyContactsCubit>();
                        final ok = cubit.revokeCaregiverAccess(
                          contact.contactId,
                        );
                        if (!ok) {
                          VibrationService.of(context).warning();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                l10n.isArabic
                                    ? 'لا يمكن إلغاء ربط آخر جهة طوارئ — أضف جهة طوارئ أخرى أولاً'
                                    : 'Cannot revoke your last emergency contact',
                              ),
                            ),
                          );
                          return;
                        }
                        VibrationService.of(context).confirm();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              l10n.isArabic
                                  ? 'تم إلغاء ربط ${contact.name} بنجاح'
                                  : 'Revoked access for ${contact.name}',
                            ),
                          ),
                        );
                        Navigator.of(context).maybePop();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: c.emergency,
                        foregroundColor: Colors.white,
                        shape: const StadiumBorder(),
                      ),
                      icon: const Icon(Icons.link_off_rounded),
                      label: Text(
                        l10n.isArabic
                            ? 'تأكيد إلغاء الربط'
                            : 'Confirm Revoke Access',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 52,
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: c.surface,
                        shape: const StadiumBorder(),
                      ),
                      child: Text(l10n.cancel),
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
