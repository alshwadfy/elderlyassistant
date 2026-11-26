import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_emergency_bar.dart';
import '../../../../core/widgets/rafiq_sky_header.dart';
import '../../../emergency/presentation/screens/emergency_screen.dart';
import '../../domain/entities/app_settings.dart';
import '../cubit/app_settings_cubit.dart';

class AppearanceScreen extends StatelessWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final settings = context.watch<AppSettingsCubit>().state;
    final cubit = context.read<AppSettingsCubit>();

    return Scaffold(
      backgroundColor: c.background,
      body: Column(
        children: [
          RafiqSkyHeader(
            title: l10n.appearanceTitle,
            subtitle: l10n.isArabic
                ? 'اختر مظهر النهار أو الليل أو التبديل التلقائي'
                : 'Choose Day, Night, or automatic time switching',
            onBack: () => Navigator.of(context).maybePop(),
            backLabel: l10n.back,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _ChoiceCard(
                    title: l10n.isArabic ? 'تلقائي حسب الوقت' : 'Auto by Time',
                    badgeText: l10n.recommendedBadge,
                    subtitle: l10n.isArabic
                        ? 'مظهر نهاري مشرق صباحاً، وليلي هادئ مساءً.'
                        : 'Bright Day sky in daylight, calm Night sky in evening.',
                    icon: Icons.wb_twilight_rounded,
                    isSelected:
                        settings.appearanceMode == AppAppearanceMode.auto,
                    onTap: () =>
                        cubit.setAppearanceMode(AppAppearanceMode.auto),
                  ),
                  const SizedBox(height: 12),
                  _ChoiceCard(
                    title: l10n.isArabic ? 'دائماً فاتح' : 'Always Light (Day)',
                    subtitle: l10n.isArabic
                        ? 'مظهر نهاري واضح وساطع طوال اليوم (☀).'
                        : 'Clear, sunlit appearance all day long.',
                    icon: Icons.wb_sunny_rounded,
                    isSelected:
                        settings.appearanceMode == AppAppearanceMode.light,
                    onTap: () =>
                        cubit.setAppearanceMode(AppAppearanceMode.light),
                  ),
                  const SizedBox(height: 12),
                  _ChoiceCard(
                    title: l10n.isArabic
                        ? 'دائماً داكن'
                        : 'Always Dark (Night)',
                    subtitle: l10n.isArabic
                        ? 'مظهر ليلي مريح للعينين في الإضاءة الخافتة (☾).'
                        : 'Eye-friendly dark navy palette for low light.',
                    icon: Icons.nightlight_round,
                    isSelected:
                        settings.appearanceMode == AppAppearanceMode.dark,
                    onTap: () =>
                        cubit.setAppearanceMode(AppAppearanceMode.dark),
                  ),
                  const SizedBox(height: 16),
                  RafiqEmergencyButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const EmergencyScreen(),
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

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.isSelected,
    required this.onTap,
    this.badgeText,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;
  final String? badgeText;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isSelected ? c.primaryContainer : c.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected ? c.primary : c.cardBorder,
              width: isSelected ? 2 : c.borderWidth,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isSelected ? c.primary : c.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: isSelected ? Colors.white : c.primary),
              ),
              const SizedBox(width: 12),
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
                              fontSize: 17.5,
                              fontWeight: FontWeight.w800,
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                        if (badgeText != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: c.primary,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              badgeText!,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                isSelected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: isSelected ? c.primary : c.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
