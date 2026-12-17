import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_emergency_bar.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/rafiq_sky_header.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../auth/domain/entities/auth_session.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../auth/presentation/screens/landing_screen.dart';
import '../../../emergency/presentation/screens/emergency_screen.dart';
import '../../../family/presentation/cubit/family_cubits.dart';
import '../../../family/presentation/screens/elder_family_screen.dart';
import '../../../family/presentation/screens/family_shell_screen.dart';
import '../cubit/app_settings_cubit.dart';
import 'appearance_screen.dart';
import 'edit_profile_screen.dart';
import 'elder_medical_card_screen.dart';
import 'font_contrast_screen.dart';
import 'medicine_alerts_screen.dart';
import 'voice_speech_screen.dart';

/// Elder Profile & Settings (`حسابي والإعدادات`) root tab matching Figma `Refined – elder UI`.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, this.onBack});

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final settings = context.watch<AppSettingsCubit>().state;
    final settingsCubit = context.read<AppSettingsCubit>();
    final auth = context.watch<AuthCubit>().state;
    final contactsCount = context.select<FamilyContactsCubit, int>(
      (b) => b.state.length,
    );

    final avatarChar = auth.userName.isNotEmpty
        ? auth.userName.characters.first
        : 'ح';

    return RafiqMeshScaffold(
      body: Column(
        children: [
          RafiqSkyHeader(
            title: l10n.profileTitle,
            subtitle: l10n.profileSub,
            onBack: onBack,
            backLabel: l10n.homeTab,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. User Card (`الحجة نادية سعيد` · dynamic avatar + Edit button)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: c.cardBorder,
                        width: c.borderWidth,
                      ),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 26,
                          backgroundColor: c.primary,
                          child: Text(
                            avatarChar,
                            style: const TextStyle(
                              fontSize: 22,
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
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  color: c.textPrimary,
                                ),
                              ),
                              Text(
                                l10n.digits(auth.userPhone),
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                  color: c.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        OutlinedButton(
                          onPressed: () => SafeNavigator.push(
                            context,
                            const EditProfileScreen(),
                          ),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(74, 48),
                            foregroundColor: c.primary,
                            shape: const StadiumBorder(),
                          ),
                          child: Text(l10n.editBtn),
                        ),
                      ],
                    ),
                  ),
                  if (auth.pairingCode.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      key: const Key('elder_pairing_code_card'),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: c.primaryContainer,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: c.primary.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.link_rounded, color: c.primary, size: 24),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.isArabic
                                      ? 'كود ربط العائلة الخاص بك'
                                      : 'Your Family Pairing Code',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: c.textSecondary,
                                  ),
                                ),
                                Text(
                                  auth.pairingCode,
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
                                ClipboardData(text: auth.pairingCode),
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    l10n.isArabic
                                        ? 'تم نسخ كود الربط (${auth.pairingCode})'
                                        : 'Pairing code copied (${auth.pairingCode})',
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
                  ],
                  const SizedBox(height: 14),

                  _SettingsRow(
                    title: l10n.elderMedicalCardTitle,
                    subtitle: l10n.isArabic
                        ? 'فصيلة الدم، الحساسية، والطبيب (يعمل بدون إنترنت)'
                        : 'Blood type, allergies & physician (Offline ready)',
                    icon: Icons.medical_information_rounded,
                    onTap: () => SafeNavigator.push(
                      context,
                      const ElderMedicalCardScreen(),
                    ),
                  ),
                  const SizedBox(height: 10),

                  _SettingsRow(
                    title: l10n.appearanceTitle,
                    subtitle: settings.appearanceSubtitle(
                      isArabic: l10n.isArabic,
                    ),
                    icon: c.isDark
                        ? Icons.nightlight_round
                        : Icons.wb_sunny_rounded,
                    onTap: () => SafeNavigator.push(
                      context,
                      const AppearanceScreen(),
                    ),
                  ),
                  const SizedBox(height: 10),

                  _SettingsRow(
                    title: l10n.fontContrastTitle,
                    subtitle: settings.highContrast
                        ? l10n.highContrastMode
                        : '${l10n.fontSize} · ${l10n.digits((settings.fontScale * 100).round())}%',
                    icon: Icons.text_fields_rounded,
                    onTap: () => SafeNavigator.push(
                      context,
                      const FontContrastScreen(),
                    ),
                  ),
                  const SizedBox(height: 10),

                  _SettingsRow(
                    title: l10n.voiceSpeechTitle,
                    subtitle:
                        '${settings.voicePersonaLabel(isArabic: l10n.isArabic)} · ${settings.speechSpeedLabel(isArabic: l10n.isArabic)}',
                    icon: Icons.record_voice_over_rounded,
                    onTap: () => SafeNavigator.push(
                      context,
                      const VoiceSpeechScreen(),
                    ),
                  ),
                  const SizedBox(height: 10),

                  _SettingsRow(
                    title: l10n.myFamilyBtn,
                    subtitle:
                        '${l10n.digits(contactsCount)} ${l10n.elderFamilySub}',
                    icon: Icons.people_alt_rounded,
                    onTap: () => SafeNavigator.push(
                      context,
                      const ElderFamilyScreen(),
                    ),
                  ),
                  const SizedBox(height: 10),

                  _SettingsRow(
                    title: l10n.medAlertsTitle,
                    subtitle: settings.medicineAlertSummary(
                      isArabic: l10n.isArabic,
                    ),
                    icon: Icons.notifications_active_outlined,
                    onTap: () => SafeNavigator.push(
                      context,
                      const MedicineAlertsScreen(),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Daily Check-in Optional Toggle
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: c.cardBorder,
                        width: c.borderWidth,
                      ),
                    ),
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
                            Icons.favorite_border_rounded,
                            color: c.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.dailyCheckInSettingTitle,
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: c.textPrimary,
                                ),
                              ),
                              Text(
                                l10n.dailyCheckInSettingSub,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: c.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: settings.dailyCheckInEnabled,
                          activeThumbColor: Colors.white,
                          activeTrackColor: c.primary,
                          onChanged: settingsCubit.setDailyCheckInEnabled,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Language Switcher (`اللغة`)
                  _SettingsRow(
                    title: l10n.languageTitle,
                    subtitle: l10n.languageValue,
                    icon: Icons.language_rounded,
                    onTap: settingsCubit.toggleLocale,
                  ),
                  const SizedBox(height: 10),

                  if (!AppConfig.isLiveBackendConfigured) ...[
                    // Demo-only Switch to Family Mobile Portal (`فاطمة حسن`)
                    _SettingsRow(
                      title: l10n.switchToFamilyPortal,
                      subtitle: l10n.roleFamily,
                      icon: Icons.family_restroom_rounded,
                      onTap: () {
                        context.read<AuthCubit>().switchActiveRole(
                          UserRole.family,
                        );
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute(
                            builder: (_) => const FamilyShellScreen(),
                          ),
                          (route) => false,
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                  ] else
                    const SizedBox(height: 4),

                  SizedBox(
                    height: 54,
                    child: OutlinedButton.icon(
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
                        shape: const StadiumBorder(),
                      ),
                      icon: const Icon(Icons.logout_rounded, size: 20),
                      label: Text(l10n.signOutBtn),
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

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;

    return Semantics(
      button: true,
      label: '$title - $subtitle',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 70),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: c.cardBorder, width: c.borderWidth),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: c.primaryContainer,
                    borderRadius: BorderRadius.circular(14),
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
                          fontSize: 17.5,
                          fontWeight: FontWeight.w800,
                          color: c.textPrimary,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 13.5,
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
        ),
      ),
    );
  }
}
