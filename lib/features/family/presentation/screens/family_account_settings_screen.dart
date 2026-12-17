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
import '../../../settings/presentation/cubit/app_settings_cubit.dart';
import '../cubit/family_cubits.dart';
import 'family_portal_header.dart';
import 'family_support_report_screen.dart';

/// Family Account Settings (`223:4636` `إعدادات حساب فرد العائلة`)
class FamilyAccountSettingsScreen extends StatelessWidget {
  const FamilyAccountSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final auth = context.watch<AuthCubit>().state;
    final perms = context.watch<FamilyPermissionsCubit>().state;
    final permsCubit = context.read<FamilyPermissionsCubit>();
    final settingsCubit = context.read<AppSettingsCubit>();

    return RafiqMeshScaffold(
      body: Column(
        children: [
          FamilyPortalHeader(
            title: l10n.famAccountSettingsTitle,
            subtitle: auth.userName,
            userInitials: auth.initials,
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
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 26,
                          backgroundColor: c.primary,
                          child: Text(
                            auth.initials,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                auth.userName,
                                style: TextStyle(
                                  fontSize: 18.5,
                                  fontWeight: FontWeight.w800,
                                  color: c.textPrimary,
                                ),
                              ),
                              Text(
                                l10n.digits(auth.userPhone),
                                style: TextStyle(
                                  fontSize: 14,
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
                    child: Material(
                      type: MaterialType.transparency,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.isArabic
                                ? 'تفضيلات الإشعارات العائلية'
                                : 'Caregiver Notification Preferences',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: c.textPrimary,
                            ),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            value: perms.caregiverMedNotifs,
                            activeThumbColor: Colors.white,
                            activeTrackColor: c.primary,
                            onChanged: (v) {
                              VibrationService.of(context).tap();
                              permsCubit.update(
                                perms.copyWith(caregiverMedNotifs: v),
                              );
                            },
                            title: Text(
                              l10n.isArabic
                                  ? 'إشعار عند تأخر جرعة الدواء'
                                  : 'Missed medication alerts',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: c.textPrimary,
                              ),
                            ),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            value: perms.caregiverDailySummary,
                            activeThumbColor: Colors.white,
                            activeTrackColor: c.primary,
                            onChanged: (v) {
                              VibrationService.of(context).tap();
                              permsCubit.update(
                                perms.copyWith(caregiverDailySummary: v),
                              );
                            },
                            title: Text(
                              l10n.isArabic
                                  ? 'ملخص الطمأنينة اليومي مساءً'
                                  : 'Evening daily reassurance summary',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: c.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: () {
                      VibrationService.of(context).tap();
                      settingsCubit.toggleTheme();
                    },
                    style: OutlinedButton.styleFrom(
                      backgroundColor: c.surface,
                      minimumSize: const Size.fromHeight(52),
                      shape: const StadiumBorder(),
                    ),
                    icon: Icon(
                      c.isDark
                          ? Icons.wb_sunny_rounded
                          : Icons.nightlight_round,
                    ),
                    label: Text(
                      c.isDark
                          ? (l10n.isArabic ? 'التبديل للنهار' : 'Switch to Day')
                          : (l10n.isArabic
                                ? 'التبديل لليل'
                                : 'Switch to Night'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () {
                      VibrationService.of(context).tap();
                      settingsCubit.toggleLocale();
                    },
                    style: OutlinedButton.styleFrom(
                      backgroundColor: c.surface,
                      minimumSize: const Size.fromHeight(52),
                      shape: const StadiumBorder(),
                    ),
                    icon: const Icon(Icons.language_rounded),
                    label: Text('${l10n.languageTitle}: ${l10n.languageValue}'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () => SafeNavigator.push(
                      context,
                      const FamilySupportReportScreen(),
                    ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: c.surface,
                      minimumSize: const Size.fromHeight(52),
                      shape: const StadiumBorder(),
                    ),
                    icon: const Icon(Icons.support_agent_rounded),
                    label: Text(l10n.supportReportTitle),
                  ),
                  if (!AppConfig.isLiveBackendConfigured) ...[
                    const SizedBox(height: 10),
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
