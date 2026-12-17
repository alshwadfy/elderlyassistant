import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/tts_service.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/rafiq_sky_header.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../home/presentation/screens/elder_shell_screen.dart';
import '../../../settings/domain/entities/app_settings.dart';
import '../../../settings/presentation/cubit/app_settings_cubit.dart';
import '../../domain/entities/auth_session.dart';
import '../cubit/auth_cubit.dart';

/// Meet Your Assistant (`223:879` `تعرّف على مساعدك`) with Frosted Glass cards & haptics.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  bool _isPlayingSample = true;
  final TapThrottle _throttle = TapThrottle();

  String _sampleQuoteFor(
    VoicePersona persona,
    String firstName,
    bool isArabic,
  ) {
    return switch (persona) {
      VoicePersona.clear =>
        isArabic
            ? '«صباح الخير يا $firstName. موعد حبة السكر الساعة 1:00 م.»'
            : '“Good morning $firstName. Metformin is scheduled at 1:00 PM.”',
      VoicePersona.family =>
        isArabic
            ? '«صباح النور يا $firstName! طمئنّي عليك اليوم، هل أخذت دواءك؟»'
            : '“Good morning $firstName! Checking in — have you taken your morning dose?”',
      VoicePersona.warm =>
        isArabic
            ? '«صباح الخير يا $firstName!»'
            : '“Good morning, $firstName!”',
    };
  }

  String _ctaTextFor(VoicePersona persona, AppLocalizations l10n) {
    return switch (persona) {
      VoicePersona.clear => l10n.continueClearBtn,
      VoicePersona.family => l10n.continueFamilyBtn,
      VoicePersona.warm => l10n.continueWarmBtn,
    };
  }

  void _selectPersona(BuildContext context, VoicePersona persona) {
    VibrationService.of(context).tap();
    final settingsCubit = context.read<AppSettingsCubit>();
    settingsCubit.setVoicePersona(persona);
    setState(() => _isPlayingSample = true);
    final isArabic = context.l10n.isArabic;
    final firstName = context.read<AuthCubit>().state.firstName;
    final quote = _sampleQuoteFor(persona, firstName, isArabic)
        .replaceAll('«', '')
        .replaceAll('»', '');
    unawaited(
      TtsService.of(context).speak(
        quote,
        isArabic: isArabic,
        speechRate: settingsCubit.state.numericSpeechRate,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final settings = context.watch<AppSettingsCubit>().state;
    final firstName = context.select<AuthCubit, String>(
      (b) => b.state.firstName,
    );

    return RafiqMeshScaffold(
      body: Column(
        children: [
          RafiqSkyHeader(
            title: l10n.meetAssistantTitle,
            subtitle: l10n.meetAssistantSub,
            showSosPill: false,
            onBack: () => Navigator.of(context).maybePop(),
            backLabel: l10n.homeTab,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.chooseAssistantStyle,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: c.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _VoicePersonaCard(
                    title: l10n.voiceWarmTitle,
                    badgeText: l10n.recommendedBadge,
                    description: l10n.voiceWarmDesc,
                    icon: Icons.mic_none_rounded,
                    isSelected: settings.voicePersona == VoicePersona.warm,
                    onSelect: () => _selectPersona(context, VoicePersona.warm),
                    onPlaySample: () =>
                        _selectPersona(context, VoicePersona.warm),
                  ),
                  const SizedBox(height: 12),
                  _VoicePersonaCard(
                    title: l10n.voiceClearTitle,
                    description: l10n.voiceClearDesc,
                    icon: Icons.graphic_eq_rounded,
                    isSelected: settings.voicePersona == VoicePersona.clear,
                    onSelect: () => _selectPersona(context, VoicePersona.clear),
                    onPlaySample: () =>
                        _selectPersona(context, VoicePersona.clear),
                  ),
                  const SizedBox(height: 12),
                  _VoicePersonaCard(
                    title: l10n.voiceFamilyTitle,
                    description: l10n.voiceFamilyDesc,
                    icon: Icons.groups_outlined,
                    isSelected: settings.voicePersona == VoicePersona.family,
                    onSelect: () =>
                        _selectPersona(context, VoicePersona.family),
                    onPlaySample: () =>
                        _selectPersona(context, VoicePersona.family),
                  ),
                  const SizedBox(height: 14),
                  if (_isPlayingSample)
                    RafiqFrostedCard(
                      padding: const EdgeInsets.all(14),
                      borderRadius: 20,
                      borderColor: c.primary.withValues(alpha: 0.45),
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
                              Icons.pause_rounded,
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
                                  l10n.nowPlayingSample(
                                    settings.voicePersonaLabel(
                                      isArabic: l10n.isArabic,
                                    ),
                                  ),
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: c.primary,
                                  ),
                                ),
                                Text(
                                  _sampleQuoteFor(
                                    settings.voicePersona,
                                    firstName,
                                    l10n.isArabic,
                                  ),
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: c.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 18),
                  RafiqGradientButton(
                    label: _ctaTextFor(settings.voicePersona, l10n),
                    icon: Icons.check_circle_outline_rounded,
                    onPressed: () {
                      _throttle.run(() async {
                        VibrationService.of(context).confirm();
                        await context
                            .read<AuthCubit>()
                            .completeOnboardingAuthentication(
                              role: UserRole.elder,
                            );
                        if (!context.mounted) return;
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute(
                            builder: (_) => const ElderShellScreen(),
                          ),
                          (route) => false,
                        );
                      });
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.canChangeToneLater,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: c.textSecondary,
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

class _VoicePersonaCard extends StatelessWidget {
  const _VoicePersonaCard({
    required this.title,
    required this.description,
    required this.icon,
    required this.isSelected,
    required this.onSelect,
    required this.onPlaySample,
    this.badgeText,
  });

  final String title;
  final String? badgeText;
  final String description;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onSelect;
  final VoidCallback onPlaySample;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;

    return Semantics(
      button: true,
      selected: isSelected,
      label: '$title - $description',
      child: SafeTap(
        onTap: onSelect,
        borderRadius: BorderRadius.circular(22),
        child: RafiqFrostedCard(
          padding: const EdgeInsets.all(16),
          borderRadius: 22,
          borderColor: isSelected ? c.primary : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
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
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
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
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isSelected ? c.primary : Colors.transparent,
                      border: Border.all(
                        color: isSelected ? c.primary : c.cardBorder,
                        width: 2,
                      ),
                    ),
                    child: isSelected
                        ? const Icon(
                            Icons.check_rounded,
                            size: 16,
                            color: Colors.white,
                          )
                        : null,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  OutlinedButton.icon(
                    onPressed: onPlaySample,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(132, 48),
                      foregroundColor: c.primary,
                      side: BorderSide(color: c.cardBorder),
                      shape: const StadiumBorder(),
                    ),
                    icon: const Icon(Icons.play_arrow_rounded, size: 20),
                    label: Text(
                      l10n.playSample,
                      style: const TextStyle(fontSize: 14),
                    ),
                  ),
                  if (badgeText != null)
                    Text(
                      badgeText!,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: c.primary,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
