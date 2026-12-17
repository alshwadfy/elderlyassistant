import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/rafiq_sky_header.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../family/presentation/screens/family_shell_screen.dart';
import '../../../settings/presentation/cubit/app_settings_cubit.dart';
import '../../domain/entities/auth_session.dart';
import '../cubit/auth_cubit.dart';
import 'onboarding_screen.dart';

/// Permissions & Privacy (`223:281` `الأذونات والخصوصية`) with Frosted Glass cards.
class PermissionsPrivacyScreen extends StatefulWidget {
  const PermissionsPrivacyScreen({super.key});

  @override
  State<PermissionsPrivacyScreen> createState() =>
      _PermissionsPrivacyScreenState();
}

class _PermissionsPrivacyScreenState extends State<PermissionsPrivacyScreen> {
  final TapThrottle _throttle = TapThrottle();

  void _proceedNext(BuildContext context) {
    _throttle.run(() async {
      VibrationService.of(context).confirm();
      final authCubit = context.read<AuthCubit>();
      final role = authCubit.state.role;
      if (role == UserRole.family) {
        await authCubit.completeOnboardingAuthentication(role: UserRole.family);
        if (!context.mounted) return;
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const FamilyShellScreen()),
          (route) => false,
        );
        return;
      }
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const OnboardingScreen()),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final settings = context.watch<AppSettingsCubit>().state;
    final cubit = context.read<AppSettingsCubit>();

    return RafiqMeshScaffold(
      body: Column(
        children: [
          RafiqSkyHeader(
            title: l10n.permissionsTitle,
            subtitle: l10n.permissionsSub,
            showSosPill: false,
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RafiqFrostedCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.optionalSettingsHeader,
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        _PermissionCardItem(
                          icon: Icons.notifications_active_outlined,
                          title: l10n.notifPermTitle,
                          badgeText: l10n.optionalBadge,
                          description: l10n.notifPermDesc,
                          value: settings.notificationsEnabled,
                          onChanged: (val) {
                            VibrationService.of(context).tap();
                            cubit.setNotificationsEnabled(val);
                          },
                        ),
                        const SizedBox(height: 12),
                        _PermissionCardItem(
                          icon: Icons.location_on_outlined,
                          title: l10n.locationPermTitle,
                          badgeText: l10n.optionalBadge,
                          description: l10n.locationPermDesc,
                          value: settings.locationWhileUsingEnabled,
                          onChanged: (val) {
                            VibrationService.of(context).tap();
                            cubit.setLocationWhileUsingEnabled(val);
                          },
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: c.surfaceVariant.withValues(alpha: 0.78),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: c.cardBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.trustedSharingTitle,
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: c.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                l10n.trustedSharingDesc,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: c.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Material(
                                type: MaterialType.transparency,
                                child: CheckboxListTile(
                                  contentPadding: EdgeInsets.zero,
                                  value: settings.trustedPersonSharingConsent,
                                  activeColor: c.primary,
                                  onChanged: (val) {
                                    VibrationService.of(context).tap();
                                    cubit.setTrustedPersonSharingConsent(
                                      val ?? false,
                                    );
                                  },
                                  title: Text(
                                    l10n.trustedSharingCheckbox,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: c.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        RafiqGradientButton(
                          label: l10n.continueBtn,
                          icon: Icons.arrow_forward_rounded,
                          onPressed: () => _proceedNext(context),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: OutlinedButton(
                            onPressed: () => _proceedNext(context),
                            style: OutlinedButton.styleFrom(
                              shape: const StadiumBorder(),
                            ),
                            child: Text(l10n.skipForNow),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  RafiqFrostedCard(
                    padding: const EdgeInsets.all(16),
                    borderRadius: 20,
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: c.primaryContainer,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.record_voice_over_rounded,
                            color: c.primary,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.nextStepMeetAssistant,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: c.textPrimary,
                                ),
                              ),
                              Text(
                                l10n.nextStepMeetAssistantSub,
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
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PermissionCardItem extends StatelessWidget {
  const _PermissionCardItem({
    required this.icon,
    required this.title,
    required this.badgeText,
    required this.description,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String badgeText;
  final String description;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.surfaceVariant.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.cardBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: c.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: c.primary, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: c.primary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        badgeText,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: c.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: c.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch(
            value: value,
            activeThumbColor: Colors.white,
            activeTrackColor: c.primary,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
