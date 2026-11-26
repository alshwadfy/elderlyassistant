import 'package:flutter/material.dart';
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
import '../../../healthcare/domain/entities/hospital_entity.dart';
import '../../../healthcare/presentation/screens/next_visit_screen.dart';
import '../../../settings/presentation/cubit/app_settings_cubit.dart';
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

  void _submitCommand(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final settings = context.read<AppSettingsCubit>().state;
    final auth = context.read<AuthCubit>().state;
    final userId = auth.userId.startsWith('elder_')
        ? auth.userId
        : 'elder_hassan';

    context.read<VoiceAssistantBloc>().add(
      VoiceCommandSubmitted(
        trimmed,
        userId: userId,
        voicePersona: settings.voicePersona.name,
        speechRate: settings.numericSpeechRate,
        isArabic: settings.isArabic,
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
        if (state.navigationEffect == VoiceNavigationEffect.openEmergency) {
          bloc.add(const VoiceNavigationEffectCleared());
          SafeNavigator.push(context, const EmergencyScreen());
        } else if (state.navigationEffect ==
            VoiceNavigationEffect.openWayHome) {
          bloc.add(const VoiceNavigationEffectCleared());
          SafeNavigator.push(context, const WayHomeScreen());
        } else if (state.navigationEffect ==
            VoiceNavigationEffect.openNextVisit) {
          bloc.add(const VoiceNavigationEffectCleared());
          SafeNavigator.push(context, const NextVisitScreen());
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
                    return _VoiceBubbleCard(bubble: vaState.history[index]);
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
                          _SuggestionChip(
                            label: l10n.chipTookMed,
                            onTap: () => _submitCommand(
                              l10n.isArabic
                                  ? 'أخذت حبة ميتفورمين'
                                  : 'I took Metformin pill',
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
                            if (vaState.status ==
                                VoiceAssistantStatus.listening) {
                              _submitCommand(
                                l10n.isArabic
                                    ? 'أين أقرب مستشفى للقلب؟'
                                    : 'Find nearest cardiology hospital',
                              );
                            } else {
                              bloc.add(const VoiceListeningStarted());
                            }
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
  const _VoiceBubbleCard({required this.bubble});

  final ChatBubble bubble;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;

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
                    Text(
                      bubble.text,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: c.textPrimary,
                        height: 1.4,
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

      case ChatBubbleKind.error:
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: c.emergencySurface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: c.emergencyBorder, width: 1.5),
          ),
          child: Text(
            bubble.text,
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: c.emergency,
            ),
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

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.cardBorder),
      ),
      child: Row(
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
    );
  }
}
