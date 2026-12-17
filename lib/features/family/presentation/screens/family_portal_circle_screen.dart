import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../auth/domain/entities/auth_session.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../auth/presentation/screens/landing_screen.dart';
import '../../../home/presentation/screens/elder_shell_screen.dart';
import '../cubit/family_cubits.dart';
import 'add_edit_contact_screen.dart';
import 'family_account_settings_screen.dart';
import 'family_linking_screen.dart';
import 'family_portal_header.dart';
import 'senior_medical_card_screen.dart';

/// Family Priority & Circle (`223:3924` `تنظيم العائلة والأولويات`):
/// - Interactive SOS Priority Chain (`1 فاطمة -> 2 طارق -> 3 منى`) with up/down reordering
/// - Shared Privacy & Alert Permissions switches (`FamilyPermissionsCubit`)
/// - Entry cards to `FamilyLinkingScreen`, `SeniorMedicalCardScreen`, and `FamilyAccountSettingsScreen`
class FamilyPortalCircleScreen extends StatelessWidget {
  const FamilyPortalCircleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final contacts = context.watch<FamilyContactsCubit>().state;
    final contactsCubit = context.read<FamilyContactsCubit>();
    final perms = context.watch<FamilyPermissionsCubit>().state;
    final permsCubit = context.read<FamilyPermissionsCubit>();
    final auth = context.watch<AuthCubit>().state;

    return RafiqMeshScaffold(
      body: Column(
        children: [
          FamilyPortalHeader(
            title: l10n.famPriorityTitle,
            subtitle: auth.userName,
            userInitials: auth.initials,
            onAvatarTap: () => SafeNavigator.push(
              context,
              const FamilyAccountSettingsScreen(),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          l10n.famPriorityChainSub,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: c.textSecondary,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => SafeNavigator.push(
                          context,
                          const AddEditContactScreen(),
                        ),
                        icon: const Icon(
                          Icons.person_add_alt_1_rounded,
                          size: 18,
                        ),
                        label: Text(l10n.isArabic ? 'إضافة' : 'Add'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  for (var i = 0; i < contacts.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: RafiqFrostedCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        borderRadius: 20,
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: i == 0 ? c.primary : c.primaryContainer,
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                l10n.digits(contacts[i].priorityOrder),
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  color: i == 0 ? Colors.white : c.primary,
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
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: c.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              key: Key('edit_contact_${contacts[i].contactId}'),
                              tooltip: l10n.editBtn,
                              onPressed: () => SafeNavigator.push(
                                context,
                                AddEditContactScreen(
                                  existingContact: contacts[i],
                                ),
                              ),
                              icon: Icon(
                                Icons.edit_outlined,
                                size: 20,
                                color: c.primary,
                              ),
                            ),
                            IconButton(
                              key: Key(
                                'delete_contact_${contacts[i].contactId}',
                              ),
                              tooltip: l10n.deleteBtn,
                              onPressed: () async {
                                final confirmed = await showDialog<bool>(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    title: Text(
                                      l10n.isArabic
                                          ? 'حذف جهة الاتصال؟'
                                          : 'Delete contact?',
                                    ),
                                    content: Text(
                                      l10n.isArabic
                                          ? 'هل تريد حذف "${contacts[i].name}" من سلسلة الطوارئ؟'
                                          : 'Remove "${contacts[i].name}" from the SOS escalation chain?',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.of(ctx).pop(false),
                                        child: Text(l10n.cancel),
                                      ),
                                      ElevatedButton(
                                        onPressed: () =>
                                            Navigator.of(ctx).pop(true),
                                        child: Text(l10n.deleteBtn),
                                      ),
                                    ],
                                  ),
                                );
                                if (confirmed == true && context.mounted) {
                                  VibrationService.of(context).confirm();
                                  contactsCubit.deleteContact(
                                    contacts[i].contactId,
                                  );
                                }
                              },
                              icon: Icon(
                                Icons.delete_outline_rounded,
                                size: 20,
                                color: c.emergency,
                              ),
                            ),
                            if (i > 0)
                              IconButton(
                                tooltip: l10n.isArabic
                                    ? 'رفع الأولوية'
                                    : 'Move priority up',
                                onPressed: () {
                                  VibrationService.of(context).tap();
                                  contactsCubit.reorderContacts(i, i - 1);
                                },
                                icon: Icon(
                                  Icons.arrow_upward_rounded,
                                  color: c.primary,
                                ),
                              ),
                            if (i < contacts.length - 1)
                              IconButton(
                                tooltip: l10n.isArabic
                                    ? 'خفض الأولوية'
                                    : 'Move priority down',
                                onPressed: () {
                                  VibrationService.of(context).tap();
                                  contactsCubit.reorderContacts(i, i + 2);
                                },
                                icon: Icon(
                                  Icons.arrow_downward_rounded,
                                  color: c.textSecondary,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 10),
                  RafiqFrostedCard(
                    padding: const EdgeInsets.all(16),
                    child: Material(
                      type: MaterialType.transparency,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.isArabic
                                ? 'صلاحيات المشاركة العائلية'
                                : 'Family Sharing Permissions',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: c.textPrimary,
                            ),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            value: perms.shareSosAlerts,
                            activeThumbColor: Colors.white,
                            activeTrackColor: c.primary,
                            onChanged: (v) {
                              VibrationService.of(context).tap();
                              permsCubit.update(
                                perms.copyWith(shareSosAlerts: v),
                              );
                            },
                            title: Text(
                              l10n.isArabic
                                  ? 'استقبال نداءات الطوارئ الفورية'
                                  : 'Receive immediate SOS alerts',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: c.textPrimary,
                              ),
                            ),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            value: perms.shareLocation,
                            activeThumbColor: Colors.white,
                            activeTrackColor: c.primary,
                            onChanged: (v) {
                              VibrationService.of(context).tap();
                              permsCubit.update(
                                perms.copyWith(shareLocation: v),
                              );
                            },
                            title: Text(
                              l10n.isArabic
                                  ? 'مشاركة موقع المنزل والطوارئ وقت الحاجة'
                                  : 'Share home & emergency location when needed',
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
                  ),
                  const SizedBox(height: 12),
                  _NavTile(
                    icon: Icons.link_rounded,
                    title: l10n.famLinkTitle,
                    subtitle: l10n.famLinkSub,
                    onTap: () => SafeNavigator.push(
                      context,
                      const FamilyLinkingScreen(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _NavTile(
                    icon: Icons.medical_information_rounded,
                    title: l10n.famMedicalCardTitle,
                    subtitle: l10n.isArabic
                        ? 'فصيلة الدم والحساسية والطبيب المعالج'
                        : 'Blood type, allergies & doctor',
                    onTap: () => SafeNavigator.push(
                      context,
                      const SeniorMedicalCardScreen(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _NavTile(
                    icon: Icons.manage_accounts_rounded,
                    title: l10n.famAccountSettingsTitle,
                    subtitle: l10n.isArabic
                        ? 'الإشعارات، اللغة، المظهر والحساب'
                        : 'Notifications, language & appearance',
                    onTap: () => SafeNavigator.push(
                      context,
                      const FamilyAccountSettingsScreen(),
                    ),
                  ),
                  if (!AppConfig.isLiveBackendConfigured) ...[
                    const SizedBox(height: 14),
                    RafiqGradientButton(
                      label: l10n.switchToElderMode,
                      icon: Icons.switch_account_rounded,
                      onPressed: () {
                        VibrationService.of(context).confirm();
                        context.read<AuthCubit>().switchActiveRole(
                          UserRole.elder,
                        );
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute(
                            builder: (_) => const ElderShellScreen(),
                          ),
                          (route) => false,
                        );
                      },
                    ),
                  ],
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await context.read<AuthCubit>().logout();
                      if (!context.mounted) return;
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(
                          builder: (_) => const LandingScreen(),
                        ),
                        (route) => false,
                      );
                    },
                    style: OutlinedButton.styleFrom(
                      backgroundColor: c.surface,
                      minimumSize: const Size.fromHeight(52),
                      shape: const StadiumBorder(),
                    ),
                    icon: const Icon(Icons.logout_rounded),
                    label: Text(l10n.signOutBtn),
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

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    return SafeTap(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: RafiqFrostedCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        borderRadius: 20,
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: c.primaryContainer,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: c.primary, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: c.textPrimary,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: c.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: c.textSecondary),
          ],
        ),
      ),
    );
  }
}
