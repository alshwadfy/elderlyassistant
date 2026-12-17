import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/network/rafiq_api_client.dart';
import '../../../../core/services/external_launcher_service.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/services/tts_service.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/services/voice_audio_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_emergency_bar.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/rafiq_sky_header.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../auth/domain/entities/auth_session.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../emergency/presentation/screens/emergency_screen.dart';
import '../../../healthcare/domain/entities/hospital_entity.dart';
import '../../../healthcare/presentation/screens/hospitals_screen.dart';
import '../../../healthcare/presentation/screens/next_visit_screen.dart';
import '../../../settings/presentation/cubit/app_settings_cubit.dart';
import '../../../way_home/presentation/cubit/way_home_cubit.dart';
import '../../../way_home/presentation/screens/way_home_screen.dart';
import '../../presentation/bloc/voice_assistant_bloc.dart';

/// Ask Your Assistant (`اسأل مساعدك`) matching Figma `07_voice.png`:
/// - Auto-scrolling `ListView.builder`
/// - Keyboard fallback (`أو اكتب سؤالك`)
/// - Real Voice Persona & Speech Rate passed from `AppSettingsCubit`
/// - Navigation effect handling for `EMERGENCY` & `WAY_HOME` intents
class VoiceAssistantScreen extends StatefulWidget {
  const VoiceAssistantScreen({super.key, this.onBackToHome});

  final VoidCallback? onBackToHome;

  @override
  State<VoiceAssistantScreen> createState() => _VoiceAssistantScreenState();
}

class _VoiceAssistantScreenState extends State<VoiceAssistantScreen> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _textController = TextEditingController();
  bool _showKeyboardInput = false;

  @override
  void dispose() {
    _scrollController.dispose();
    _textController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String _resolveUserId() {
    final auth = context.read<AuthCubit>().state;
    return (auth.role == UserRole.elder && auth.userId.isNotEmpty)
        ? auth.userId
        : 'elder_nadia';
  }

  Future<void> _speakReplyAudio(String text) async {
    if (!mounted || text.trim().isEmpty) return;
    final settings = context.read<AppSettingsCubit>().state;
    final tts = TtsService.of(context);
    final audioSvc = VoiceAudioService.of(context);
    final api = context.read<RafiqApiClient>();

    // Decision D4 & D8 (`final_endpoints.md`): Arabic tries `POST /api/voice/tts`
    // WAV first, falling back gracefully to native OS `TtsService`. English
    // always uses device TTS directly.
    if (settings.isArabic && api.isLiveConfigured) {
      final ttsRes = await api.synthesizeVoiceTts(
        text: text,
        lang: 'ar',
        voicePersona: settings.voicePersona.name,
        speechRate: settings.numericSpeechRate,
      );
      if (!mounted) return;
      final bytes = ttsRes.dataOrNull;
      if (bytes != null && bytes.isNotEmpty) {
        final played = await audioSvc.playWavBytes(bytes);
        if (played) return;
      }
    }
    await tts.speak(
      text,
      isArabic: settings.isArabic,
      speechRate: settings.numericSpeechRate,
    );
  }

  Future<void> _toggleMicrophone() async {
    final bloc = context.read<VoiceAssistantBloc>();
    final audioSvc = VoiceAudioService.of(context);
    final l10n = context.l10n;
    final settings = context.read<AppSettingsCubit>().state;
    final auth = context.read<AuthCubit>().state;

    if (bloc.state.status == VoiceAssistantStatus.listening) {
      final wavBytes = await audioSvc.stopRecording();
      if (!mounted) return;
      if (wavBytes != null && wavBytes.length > 44) {
        bloc.add(
          VoiceAudioSubmitted(
            wavBytes,
            userId: _resolveUserId(),
            firstName: auth.firstName,
            voicePersona: settings.voicePersona.name,
            speechRate: settings.numericSpeechRate,
            isArabic: settings.isArabic,
          ),
        );
      } else {
        // Offline / headless test fallback when microphone hardware isn't active.
        _submitCommand(
          l10n.isArabic
              ? 'أين أقرب مستشفى للقلب؟'
              : 'Find nearest cardiology hospital',
        );
      }
    } else {
      bloc.add(const VoiceListeningStarted());
      unawaited(audioSvc.startRecording());
    }
  }

  void _submitCommand(String text, {String? choiceId}) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final settings = context.read<AppSettingsCubit>().state;
    final auth = context.read<AuthCubit>().state;

    context.read<VoiceAssistantBloc>().add(
      VoiceCommandSubmitted(
        trimmed,
        userId: _resolveUserId(),
        firstName: auth.firstName,
        voicePersona: settings.voicePersona.name,
        speechRate: settings.numericSpeechRate,
        isArabic: settings.isArabic,
        choiceId: choiceId,
      ),
    );
    _textController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final vaState = context.watch<VoiceAssistantBloc>().state;
    final bloc = context.read<VoiceAssistantBloc>();

    final isBusy =
        vaState.status == VoiceAssistantStatus.processing ||
        vaState.status == VoiceAssistantStatus.listening;

    return BlocListener<VoiceAssistantBloc, VoiceAssistantState>(
      listenWhen: (prev, next) =>
          prev.history.length != next.history.length ||
          prev.navigationEffect != next.navigationEffect,
      listener: (context, state) {
        _scrollToBottom();
        if (state.history.isNotEmpty &&
            state.history.last.kind == ChatBubbleKind.doseLogged) {
          VibrationService.of(context).confirm();
        }
        if (state.status == VoiceAssistantStatus.speaking &&
            state.lastReplyText != null &&
            state.lastReplyText!.isNotEmpty) {
          unawaited(_speakReplyAudio(state.lastReplyText!));
        }
        if (state.navigationEffect == VoiceNavigationEffect.openEmergency) {
          final aiEvent = state.pendingAiEmergencyEvent;
          bloc.add(const VoiceNavigationEffectCleared());
          SafeNavigator.push(
            context,
            EmergencyScreen(source: 'voice', aiEvent: aiEvent),
          );
        } else if (state.navigationEffect ==
            VoiceNavigationEffect.openWayHome) {
          final auth = context.read<AuthCubit>().state;
          context.read<WayHomeCubit>().resetToHome(
            homeAddress: auth.homeAddress,
          );
          bloc.add(const VoiceNavigationEffectCleared());
          SafeNavigator.push(context, const WayHomeScreen());
        } else if (state.navigationEffect ==
            VoiceNavigationEffect.openNextVisit) {
          bloc.add(const VoiceNavigationEffectCleared());
          SafeNavigator.push(context, const NextVisitScreen());
        } else if (state.navigationEffect ==
            VoiceNavigationEffect.openHospitals) {
          bloc.add(const VoiceNavigationEffectCleared());
          SafeNavigator.push(context, const HospitalsScreen());
        } else if (state.navigationEffect == VoiceNavigationEffect.dialPhone &&
            state.pendingDialPhone != null) {
          final phone = state.pendingDialPhone!;
          bloc.add(const VoiceNavigationEffectCleared());
          ExternalLauncherService.of(context).dialPhone(phone);
        }
      },
      child: RafiqMeshScaffold(
        body: Column(
          children: [
            RafiqSkyHeader(
              title: l10n.voiceHeaderTitle,
              subtitle: l10n.voiceTodayLabel,
              onBack:
                  widget.onBackToHome ??
                  (Navigator.of(context).canPop()
                      ? () => Navigator.of(context).maybePop()
                      : null),
              backLabel: l10n.homeTab,
            ),
            Expanded(
              child: ListView.separated(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
                itemCount: vaState.history.length + (isBusy ? 2 : 1),
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  if (index < vaState.history.length) {
                    return _VoiceBubbleCard(
                      bubble: vaState.history[index],
                      onChoiceSelected: (choice) {
                        if (choice.id == 'help_yes') {
                          SafeNavigator.push(context, const EmergencyScreen());
                          return;
                        }
                        if (choice.id == 'help_no') {
                          _submitCommand(
                            l10n.isArabic ? 'شكراً، أنا بخير' : 'Thanks, I am fine',
                            choiceId: choice.id,
                          );
                          return;
                        }
                        _submitCommand(choice.label, choiceId: choice.id);
                      },
                      onRetryVoice: () {
                        VibrationService.of(context).tap();
                        bloc.add(const VoiceListeningStarted());
                      },
                    );
                  }
                  if (isBusy && index == vaState.history.length) {
                    return Row(
                      children: [
                        _AssistantSparkBadge(color: c.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: c.surface,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: c.cardBorder),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: c.primary,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Flexible(
                                  child: Text(
                                    vaState.status ==
                                            VoiceAssistantStatus.listening
                                        ? l10n.listeningNow
                                        : l10n.assistantThinking,
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                      color: c.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.youCanSay,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: c.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _SuggestionChip(
                            label: l10n.isArabic
                                ? 'أخذت حبة السكر'
                                : 'Took diabetes pill',
                            onTap: () => _submitCommand(
                              l10n.isArabic
                                  ? 'أخذت حبة السكر'
                                  : 'I took my diabetes pill',
                            ),
                          ),
                          _SuggestionChip(
                            label: l10n.isArabic
                                ? 'عندي صداع ودوخة خفيفة'
                                : 'Headache & mild dizziness',
                            onTap: () => _submitCommand(
                              l10n.isArabic
                                  ? 'عندي صداع ودوخة خفيفة'
                                  : 'I have a headache and mild dizziness',
                            ),
                          ),
                          _SuggestionChip(
                            label: l10n.isArabic
                                ? 'متى زيارتي القادمة؟'
                                : 'Next doctor visit?',
                            onTap: () => _submitCommand(
                              l10n.isArabic
                                  ? 'متى زيارتي القادمة؟'
                                  : 'When is my next appointment?',
                            ),
                          ),
                          _SuggestionChip(
                            label: l10n.chipNearestHospital,
                            onTap: () => _submitCommand(
                              l10n.isArabic
                                  ? 'أين أقرب مستشفى؟'
                                  : 'Where is the nearest hospital?',
                            ),
                          ),
                          _SuggestionChip(
                            label: l10n.chipCallDaughter,
                            onTap: () => _submitCommand(
                              l10n.isArabic
                                  ? 'اتصل بابنتي'
                                  : 'Call my daughter',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: TextButton.icon(
                          onPressed: () => setState(
                            () => _showKeyboardInput = !_showKeyboardInput,
                          ),
                          icon: Icon(
                            Icons.keyboard_alt_outlined,
                            size: 20,
                            color: c.textSecondary,
                          ),
                          label: Text(
                            l10n.orTypeQuestion,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: c.textSecondary,
                            ),
                          ),
                        ),
                      ),
                      if (_showKeyboardInput)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _textController,
                                  textInputAction: TextInputAction.send,
                                  onSubmitted: _submitCommand,
                                  decoration: InputDecoration(
                                    hintText: l10n.typeQuestionHint,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 12,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              SizedBox(
                                height: 50,
                                child: ElevatedButton(
                                  onPressed: () =>
                                      _submitCommand(_textController.text),
                                  child: Text(l10n.sendBtn),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),

            // Bottom Action Bar + Emergency CTA (`اضغط على الميكروفون للتحدث`)
            Container(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(top: BorderSide(color: c.cardBorder)),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            vaState.status == VoiceAssistantStatus.listening
                                ? l10n.listeningSendHint
                                : l10n.tapMicToSpeak,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton.icon(
                          onPressed: () {
                            VibrationService.of(context).tap();
                            unawaited(_toggleMicrophone());
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: c.primary,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(112, 48),
                            shape: const StadiumBorder(),
                          ),
                          icon: Icon(
                            vaState.status == VoiceAssistantStatus.listening
                                ? Icons.stop_circle_outlined
                                : Icons.mic_rounded,
                            size: 20,
                          ),
                          label: Text(
                            vaState.status == VoiceAssistantStatus.listening
                                ? l10n.sendBtn
                                : l10n.speakBtn,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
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
      ),
    );
  }
}

class _AssistantSparkBadge extends StatelessWidget {
  const _AssistantSparkBadge({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: c.primaryContainer,
        shape: BoxShape.circle,
      ),
      child: Icon(Icons.auto_awesome_rounded, color: color, size: 18),
    );
  }
}

class _VoiceBubbleCard extends StatelessWidget {
  const _VoiceBubbleCard({
    required this.bubble,
    required this.onChoiceSelected,
    required this.onRetryVoice,
  });

  final ChatBubble bubble;
  final ValueChanged<VoiceChoice> onChoiceSelected;
  final VoidCallback onRetryVoice;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final settings = context.read<AppSettingsCubit>().state;

    switch (bubble.kind) {
      case ChatBubbleKind.assistant:
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _AssistantSparkBadge(color: c.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: c.cardBorder, width: c.borderWidth),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            bubble.text,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: c.textPrimary,
                              height: 1.4,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.readAloud,
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          onPressed: () {
                            TtsService.of(context).speak(
                              bubble.text,
                              isArabic: l10n.isArabic,
                              speechRate: settings.numericSpeechRate,
                            );
                          },
                          icon: Icon(
                            Icons.volume_up_rounded,
                            color: c.primary,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                    if (bubble.timeLabel.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        l10n.digits(bubble.timeLabel),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: c.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        );

      case ChatBubbleKind.user:
        return Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 300),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: c.primary,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  bubble.text,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    height: 1.35,
                  ),
                ),
                if (bubble.timeLabel.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    l10n.digits(bubble.timeLabel),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );

      case ChatBubbleKind.doseLogged:
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _AssistantSparkBadge(color: c.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: c.successSurface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: c.successBorder, width: 1.6),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bubble.badgeTitle ?? l10n.badgeDoseLogged,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: c.success,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.digits(bubble.text),
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    if (bubble.timeLabel.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        l10n.digits(bubble.timeLabel),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: c.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        );

      case ChatBubbleKind.symptomGuidance:
        final guidance =
            bubble.symptomGuidance ?? const SymptomGuidancePayload();
        final precautions = guidance.precautions(isArabic: l10n.isArabic);
        return Container(
          key: const Key('symptom_guidance_card'),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: c.primary, width: 1.6),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.health_and_safety_rounded, color: c.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      bubble.badgeTitle ?? l10n.symptomGuidanceTitle,
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: c.primary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.readAloud,
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    onPressed: () {
                      TtsService.of(context).speak(
                        '${bubble.text} ${precautions.join(". ")} ${guidance.disclaimer(isArabic: l10n.isArabic)}',
                        isArabic: l10n.isArabic,
                        speechRate: settings.numericSpeechRate,
                      );
                    },
                    icon: Icon(Icons.volume_up_rounded, color: c.primary),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < precautions.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    '${l10n.digits(i + 1)}. ${precautions[i]}',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                      height: 1.35,
                    ),
                  ),
                ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: c.warningSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: c.warning.withValues(alpha: 0.45)),
                ),
                child: Text(
                  guidance.disclaimer(isArabic: l10n.isArabic),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: c.textPrimary,
                  ),
                ),
              ),
              if (guidance.citations.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  '${l10n.isArabic ? "المصدر:" : "Source:"} ${guidance.citations.first.source}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: c.textSecondary,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  if (guidance.showNearbyHospitalCta)
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton.icon(
                          key: const Key('symptom_nearest_hospital_btn'),
                          onPressed: () => SafeNavigator.push(
                            context,
                            const HospitalsScreen(),
                          ),
                          style: OutlinedButton.styleFrom(
                            shape: const StadiumBorder(),
                          ),
                          icon: const Icon(Icons.local_hospital_outlined, size: 18),
                          label: Text(
                            l10n.nearestSavedHospitalCta,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                  if (guidance.showNearbyHospitalCta &&
                      guidance.showCallFamilyCta)
                    const SizedBox(width: 8),
                  if (guidance.showCallFamilyCta)
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: ElevatedButton.icon(
                          key: const Key('symptom_call_family_btn'),
                          onPressed: () => ExternalLauncherService.of(
                            context,
                          ).dialPhone(bubble.actionPhone ?? '+20 10 1234 5678'),
                          style: ElevatedButton.styleFrom(
                            shape: const StadiumBorder(),
                          ),
                          icon: const Icon(Icons.call_rounded, size: 18),
                          label: Text(
                            l10n.callMyFamilyBtn,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );

      case ChatBubbleKind.clarification:
        return Container(
          key: const Key('voice_clarification_card'),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: c.primary, width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                bubble.badgeTitle ??
                    (l10n.isArabic
                        ? 'توضيح المساعد الذكي'
                        : 'Assistant Clarification'),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: c.primary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                bubble.text,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: c.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              for (final choice in bubble.choices)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SizedBox(
                    height: 48,
                    child: OutlinedButton(
                      onPressed: () => onChoiceSelected(choice),
                      style: OutlinedButton.styleFrom(
                        shape: const StadiumBorder(),
                      ),
                      child: Text(
                        choice.label,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );

      case ChatBubbleKind.error:
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: c.emergencySurface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: c.emergencyBorder, width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                bubble.text,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: c.emergency,
                ),
              ),
              if (bubble.isOfflineRecovery) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    SizedBox(
                      height: 48,
                      child: OutlinedButton.icon(
                        onPressed: onRetryVoice,
                        style: OutlinedButton.styleFrom(
                          shape: const StadiumBorder(),
                        ),
                        icon: const Icon(Icons.mic_rounded, size: 18),
                        label: Text(
                          l10n.isArabic
                              ? 'حاول التحدث مرة أخرى'
                              : 'Try speaking again',
                        ),
                      ),
                    ),
                    SizedBox(
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: () => ExternalLauncherService.of(
                          context,
                        ).dialPhone(bubble.actionPhone ?? '+20 10 1234 5678'),
                        style: ElevatedButton.styleFrom(
                          shape: const StadiumBorder(),
                        ),
                        icon: const Icon(Icons.call_rounded, size: 18),
                        label: Text(
                          l10n.isArabic
                              ? 'اتصل بفاطمة مباشرة (بدون إنترنت)'
                              : 'Call Fatima directly (Offline)',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );

      case ChatBubbleKind.familyCall:
        return SafeTap(
          borderRadius: BorderRadius.circular(18),
          onTap: bubble.actionPhone == null
              ? null
              : () {
                  ExternalLauncherService.of(
                    context,
                  ).dialPhone(bubble.actionPhone!);
                },
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: c.primaryContainer,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.primary, width: 1.5),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: c.primary,
                  child: const Icon(
                    Icons.phone_in_talk_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        bubble.badgeTitle ?? l10n.callBtn,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: c.primary,
                        ),
                      ),
                      Text(
                        bubble.text,
                        style: TextStyle(
                          fontSize: 15.5,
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
        );

      case ChatBubbleKind.appointmentInfo:
        return SafeTap(
          borderRadius: BorderRadius.circular(20),
          onTap: () => SafeNavigator.push(context, const NextVisitScreen()),
          child: RafiqFrostedCard(
            padding: const EdgeInsets.all(14),
            borderRadius: 20,
            borderColor: c.primary,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.calendar_month_rounded, color: c.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        bubble.badgeTitle ?? l10n.nextVisitTitle,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: c.primary,
                        ),
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: c.primary),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.digits(bubble.text),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: c.textPrimary,
                    height: 1.38,
                  ),
                ),
              ],
            ),
          ),
        );

      case ChatBubbleKind.doctors:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final hosp in bubble.doctors) ...[
              _VoiceHospitalMiniCard(hospital: hosp),
              const SizedBox(height: 8),
            ],
          ],
        );
    }
  }
}

class _SuggestionChip extends StatelessWidget {
  const _SuggestionChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: c.cardBorder, width: 1.4),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: c.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class _VoiceHospitalMiniCard extends StatelessWidget {
  const _VoiceHospitalMiniCard({required this.hospital});

  final HospitalEntity hospital;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;

    return SafeTap(
      borderRadius: BorderRadius.circular(18),
      onTap: () => SafeNavigator.push(context, const HospitalsScreen()),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: c.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: c.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.local_hospital_rounded, color: c.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hospital.name,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: c.textPrimary,
                        ),
                      ),
                      Text(
                        hospital.distanceLabel(isArabic: l10n.isArabic),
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
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        VibrationService.of(context).tap();
                        ExternalLauncherService.of(
                          context,
                        ).dialPhone(hospital.phone);
                      },
                      style: OutlinedButton.styleFrom(
                        shape: const StadiumBorder(),
                      ),
                      icon: const Icon(Icons.call_rounded, size: 18),
                      label: Text(l10n.isArabic ? 'اتصل' : 'Call'),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        VibrationService.of(context).tap();
                        context.read<WayHomeCubit>().setDestination(
                          name: hospital.name,
                          address: hospital.address,
                          point: GeoPoint(
                            hospital.latitude,
                            hospital.longitude,
                          ),
                        );
                        SafeNavigator.push(context, const WayHomeScreen());
                      },
                      style: ElevatedButton.styleFrom(
                        shape: const StadiumBorder(),
                      ),
                      icon: const Icon(Icons.directions_rounded, size: 18),
                      label: Text(l10n.directionsBtn),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
