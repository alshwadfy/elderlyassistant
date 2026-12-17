import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/tts_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_emergency_bar.dart';
import '../../../../core/widgets/rafiq_sky_header.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../emergency/presentation/screens/emergency_screen.dart';
import '../../domain/entities/app_settings.dart';
import '../cubit/app_settings_cubit.dart';

class VoiceSpeechScreen extends StatelessWidget {
  const VoiceSpeechScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final settings = context.watch<AppSettingsCubit>().state;
    final cubit = context.read<AppSettingsCubit>();
    final firstName = context.select<AuthCubit, String>(
      (b) => b.state.firstName,
    );

    return Scaffold(
      backgroundColor: c.background,
      body: Column(
        children: [
          RafiqSkyHeader(
            title: l10n.voiceSpeechTitle,
            subtitle: l10n.chooseAssistantStyle,
            onBack: () => Navigator.of(context).maybePop(),
            backLabel: l10n.back,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _VoiceTile(
                    title: l10n.voiceWarmTitle,
                    subtitle: l10n.voiceWarmDesc,
                    badge: l10n.recommendedBadge,
                    isSelected: settings.voicePersona == VoicePersona.warm,
                    onTap: () => cubit.setVoicePersona(VoicePersona.warm),
                  ),
                  const SizedBox(height: 10),
                  _VoiceTile(
                    title: l10n.voiceClearTitle,
                    subtitle: l10n.voiceClearDesc,
                    isSelected: settings.voicePersona == VoicePersona.clear,
                    onTap: () => cubit.setVoicePersona(VoicePersona.clear),
                  ),
                  const SizedBox(height: 10),
                  _VoiceTile(
                    title: l10n.voiceFamilyTitle,
                    subtitle: l10n.voiceFamilyDesc,
                    isSelected: settings.voicePersona == VoicePersona.family,
                    onTap: () => cubit.setVoicePersona(VoicePersona.family),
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
                          l10n.isArabic ? 'سرعة الكلام' : 'Speech Speed',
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
                              child: _SpeedPill(
                                label: l10n.isArabic ? 'بطيء' : 'Slow',
                                isSelected:
                                    settings.speechSpeed == SpeechSpeed.slow,
                                onTap: () =>
                                    cubit.setSpeechSpeed(SpeechSpeed.slow),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _SpeedPill(
                                label: l10n.isArabic ? 'عادي' : 'Normal',
                                isSelected:
                                    settings.speechSpeed == SpeechSpeed.normal,
                                onTap: () =>
                                    cubit.setSpeechSpeed(SpeechSpeed.normal),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _SpeedPill(
                                label: l10n.isArabic ? 'سريع' : 'Fast',
                                isSelected:
                                    settings.speechSpeed == SpeechSpeed.fast,
                                onTap: () =>
                                    cubit.setSpeechSpeed(SpeechSpeed.fast),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: OutlinedButton.icon(
                            onPressed: () {
                              final sampleText = l10n.elderGreeting(firstName);
                              unawaited(
                                TtsService.of(context).speak(
                                  sampleText,
                                  isArabic: l10n.isArabic,
                                  speechRate: settings.numericSpeechRate,
                                ),
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    '🔊 ${settings.voicePersonaLabel(isArabic: l10n.isArabic)} (${settings.speechSpeedLabel(isArabic: l10n.isArabic)}): $sampleText',
                                  ),
                                ),
                              );
                            },
                            style: OutlinedButton.styleFrom(
                              shape: const StadiumBorder(),
                            ),
                            icon: const Icon(Icons.volume_up_rounded),
                            label: Text(l10n.playSample),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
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

class _VoiceTile extends StatelessWidget {
  const _VoiceTile({
    required this.title,
    required this.subtitle,
    required this.isSelected,
    required this.onTap,
    this.badge,
  });

  final String title;
  final String subtitle;
  final bool isSelected;
  final VoidCallback onTap;
  final String? badge;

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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 17.5,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        if (badge != null) ...[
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
                              badge!,
                              style: const TextStyle(
                                fontSize: 11,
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

class _SpeedPill extends StatelessWidget {
  const _SpeedPill({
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
          constraints: const BoxConstraints(minHeight: 48),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? c.primary : c.surfaceVariant,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: isSelected ? c.primary : c.cardBorder),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: isSelected ? Colors.white : c.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
