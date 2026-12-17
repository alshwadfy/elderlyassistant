import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/external_launcher_service.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_emergency_bar.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/rafiq_sky_header.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../emergency/presentation/screens/emergency_screen.dart';
import '../../domain/entities/caregiver_request_entity.dart';
import '../../domain/entities/emergency_contact_entity.dart';
import '../cubit/family_cubits.dart';
import 'add_edit_contact_screen.dart';
import 'revoke_caregiver_screen.dart';

/// Elder's My Family (`عائلتي`) matching Figma `10_elder_family.png`:
/// Caregiver Link Consent Card (`طارق حسن`) + Priority Family Contacts (`1 فاطمة · 2 طارق · 3 منى`) + Add Contact CTA.
class ElderFamilyScreen extends StatelessWidget {
  const ElderFamilyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final contacts = context.watch<FamilyContactsCubit>().state;
    final requests = context.watch<CaregiverRequestsCubit>().state;
    final requestsCubit = context.read<CaregiverRequestsCubit>();
    final pairingCode = context.select<AuthCubit, String>(
      (b) => b.state.pairingCode,
    );

    return RafiqMeshScaffold(
      body: Column(
        children: [
          RafiqSkyHeader(
            title: l10n.elderFamilyTitle,
            subtitle: l10n.elderFamilySub,
            onBack: () => Navigator.of(context).maybePop(),
            backLabel: l10n.homeTab,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (pairingCode.isNotEmpty) ...[
                    RafiqFrostedCard(
                      padding: const EdgeInsets.all(14),
                      borderColor: c.primary.withValues(alpha: 0.4),
                      child: Row(
                        children: [
                          Icon(Icons.qr_code_2_rounded, color: c.primary, size: 28),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.isArabic
                                      ? 'كود ربط العائلة (أعطه لأسرتك)'
                                      : 'Family Pairing Code (Share with family)',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: c.textSecondary,
                                  ),
                                ),
                                Text(
                                  pairingCode,
                                  style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    color: c.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: () {
                              Clipboard.setData(
                                ClipboardData(text: pairingCode),
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    l10n.isArabic
                                        ? 'تم نسخ كود الربط ($pairingCode)'
                                        : 'Pairing code copied ($pairingCode)',
                                  ),
                                ),
                              );
                            },
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(84, 48),
                              shape: const StadiumBorder(),
                            ),
                            icon: const Icon(Icons.copy_rounded, size: 18),
                            label: Text(l10n.isArabic ? 'نسخ' : 'Copy'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  Text(
                    '${l10n.digits(contacts.length)} ${l10n.elderFamilySub}',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: c.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Caregiver Consent Cards (`طلب ربط عائلي · طارق حسن`)
                  for (final req in requests)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: c.cardBorder,
                          width: c.borderWidth,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.caregiverRequestLine(
                              req.caregiverName,
                              req.role,
                            ),
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: c.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l10n.consentPrivacyNote,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: c.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (req.isPending)
                            Row(
                              children: [
                                Expanded(
                                  child: SizedBox(
                                    height: 48,
                                    child: ElevatedButton(
                                      onPressed: () => requestsCubit
                                          .approveRequest(req.requestId),
                                      style: ElevatedButton.styleFrom(
                                        shape: const StadiumBorder(),
                                      ),
                                      child: Text(l10n.approveBtn),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: SizedBox(
                                    height: 48,
                                    child: OutlinedButton(
                                      onPressed: () => requestsCubit
                                          .declineRequest(req.requestId),
                                      style: OutlinedButton.styleFrom(
                                        shape: const StadiumBorder(),
                                      ),
                                      child: Text(l10n.declineBtn),
                                    ),
                                  ),
                                ),
                              ],
                            )
                          else
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    req.status ==
                                        CaregiverRequestStatus.approved
                                    ? c.successSurface
                                    : c.emergencySurface,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                req.status == CaregiverRequestStatus.approved
                                    ? l10n.approvedTag
                                    : l10n.declinedTag,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color:
                                      req.status ==
                                          CaregiverRequestStatus.approved
                                      ? c.success
                                      : c.emergency,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),

                  // Priority Family Contacts
                  for (final contact in contacts)
                    _FamilyPriorityCard(
                      contact: contact,
                      priorityLabel: l10n.priorityLabel(contact.priorityOrder),
                      onCall: () {
                        VibrationService.of(context).tap();
                        ExternalLauncherService.of(
                          context,
                        ).dialPhone(contact.phone);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              l10n.callingMsg(contact.name, contact.phone),
                            ),
                          ),
                        );
                      },
                      onEdit: () => SafeNavigator.push(
                        context,
                        AddEditContactScreen(existingContact: contact),
                      ),
                      onRevoke: () => SafeNavigator.push(
                        context,
                        RevokeCaregiverScreen(contact: contact),
                      ),
                    ),

                  const SizedBox(height: 6),
                  RafiqGradientButton(
                    label: l10n.addContactBtn,
                    icon: Icons.add_rounded,
                    onPressed: () => SafeNavigator.push(
                      context,
                      const AddEditContactScreen(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  RafiqEmergencyButton(
                    onPressed: () =>
                        SafeNavigator.push(context, const EmergencyScreen()),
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

class _FamilyPriorityCard extends StatelessWidget {
  const _FamilyPriorityCard({
    required this.contact,
    required this.priorityLabel,
    required this.onCall,
    required this.onEdit,
    required this.onRevoke,
  });

  final EmergencyContactEntity contact;
  final String priorityLabel;
  final VoidCallback onCall;
  final VoidCallback onEdit;
  final VoidCallback onRevoke;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: c.cardBorder, width: c.borderWidth),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${contact.name} (${contact.relation})',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: c.textPrimary,
                ),
              ),
              Text(
                priorityLabel,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: c.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: onCall,
                    style: OutlinedButton.styleFrom(
                      shape: const StadiumBorder(),
                    ),
                    icon: Icon(
                      Icons.phone_outlined,
                      size: 18,
                      color: c.primary,
                    ),
                    label: Text(l10n.callBtn),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: onEdit,
                    style: OutlinedButton.styleFrom(
                      shape: const StadiumBorder(),
                    ),
                    icon: Icon(Icons.edit_outlined, size: 18, color: c.primary),
                    label: Text(l10n.editBtn),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 48,
                width: 48,
                child: IconButton.outlined(
                  key: Key('revoke_caregiver_${contact.contactId}'),
                  tooltip: l10n.isArabic ? 'إلغاء الربط' : 'Revoke',
                  onPressed: onRevoke,
                  style: IconButton.styleFrom(
                    side: BorderSide(color: c.emergencyBorder),
                    foregroundColor: c.emergency,
                  ),
                  icon: const Icon(Icons.link_off_rounded, size: 20),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
