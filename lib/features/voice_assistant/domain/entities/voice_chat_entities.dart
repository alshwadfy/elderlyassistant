import 'package:equatable/equatable.dart';
import '../../../healthcare/domain/entities/hospital_entity.dart';

enum VoiceAssistantStatus { idle, listening, processing, speaking }

enum ChatBubbleKind { assistant, user, doseLogged, doctors, familyCall, error }

enum VoiceNavigationEffect { none, openEmergency, openWayHome }

class ChatBubble extends Equatable {
  const ChatBubble({
    required this.kind,
    required this.text,
    this.timeLabel = '',
    this.badgeTitle,
    this.doctors = const [],
  });

  final ChatBubbleKind kind;
  final String text;
  final String timeLabel;
  final String? badgeTitle;
  final List<HospitalEntity> doctors;

  @override
  List<Object?> get props => [kind, text, timeLabel, badgeTitle, doctors];
}

class VoiceAssistantState extends Equatable {
  const VoiceAssistantState({
    required this.status,
    required this.history,
    this.currentTranscript = '',
    this.navigationEffect = VoiceNavigationEffect.none,
  });

  final VoiceAssistantStatus status;
  final List<ChatBubble> history;
  final String currentTranscript;
  final VoiceNavigationEffect navigationEffect;

  VoiceAssistantState copyWith({
    VoiceAssistantStatus? status,
    List<ChatBubble>? history,
    String? currentTranscript,
    VoiceNavigationEffect? navigationEffect,
  }) {
    return VoiceAssistantState(
      status: status ?? this.status,
      history: history ?? this.history,
      currentTranscript: currentTranscript ?? this.currentTranscript,
      navigationEffect: navigationEffect ?? this.navigationEffect,
    );
  }

  @override
  List<Object?> get props => [
    status,
    history,
    currentTranscript,
    navigationEffect,
  ];
}
