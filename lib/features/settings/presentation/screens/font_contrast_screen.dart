import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_emergency_bar.dart';
import '../../../../core/widgets/rafiq_sky_header.dart';
import '../../../emergency/presentation/screens/emergency_screen.dart';
import '../cubit/app_settings_cubit.dart';

class FontContrastScreen extends StatelessWidget {
  const FontContrastScreen({super.key});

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
            title: l10n.fontContrastTitle,
            subtitle: l10n.isArabic
                ? 'اضبط حجم النص ووضوح الألوان لراحة عينيك'
                : 'Adjust font size and contrast for easier reading',
            onBack: () => Navigator.of(context).maybePop(),
            backLabel: l10n.back,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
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
                          l10n.fontSize,
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _OptionPill(
                                label: l10n.extraLargeLabel,
                                isSelected: settings.fontScale >= 1.25,
                                onTap: () => cubit.setFontScale(1.30),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _OptionPill(
                                label: l10n.largeLabel,
                                isSelected:
                                    settings.fontScale >= 1.10 &&
                                    settings.fontScale < 1.25,
                                onTap: () => cubit.setFontScale(1.15),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _OptionPill(
                                label: l10n.normalLabel,
                                isSelected: settings.fontScale < 1.10,
                                onTap: () => cubit.setFontScale(1.0),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(18),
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
                          l10n.contrastLabel,
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _OptionPill(
                                label: l10n.highContrastMode,
                                isSelected: settings.highContrast,
                                onTap: () => cubit.setHighContrast(true),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _OptionPill(
                                label: l10n.normalLabel,
                                isSelected: !settings.highContrast,
                                onTap: () => cubit.setHighContrast(false),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: settings.highContrast ? c.primary : c.cardBorder,
                        width: settings.highContrast ? 2.5 : c.borderWidth,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.isArabic
                              ? 'معاينة القراءة'
                              : 'Live Reading Preview',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: c.primary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          l10n.isArabic
                              ? 'الدواء القادم: ميتفورمين الساعة 1:00 م مع الغداء.'
                              : 'Next dose: Metformin at 1:00 PM with lunch.',
                          style: TextStyle(
                            fontSize: 18.5,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                      ],
                    ),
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

class _OptionPill extends StatelessWidget {
  const _OptionPill({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 50),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? c.primary : c.surfaceVariant,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? c.primary : c.cardBorder,
              width: c.borderWidth,
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: isSelected ? Colors.white : c.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
