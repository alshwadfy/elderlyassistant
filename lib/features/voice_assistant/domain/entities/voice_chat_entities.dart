import 'package:equatable/equatable.dart';
import '../../../healthcare/domain/entities/hospital_entity.dart';
import '../../../healthcare/domain/entities/visit_plan_entity.dart';

enum VoiceAssistantStatus { idle, listening, processing, speaking }

enum ChatBubbleKind {
  assistant,
  user,
  doseLogged,
  doctors,
  familyCall,
  appointmentInfo,
  error,
}

enum VoiceNavigationEffect {
  none,
  openEmergency,
  openWayHome,
  openNextVisit,
  dialPhone,
}

class ChatBubble extends Equatable {
  const ChatBubble({
    required this.kind,
    required this.text,
    this.timeLabel = '',
    this.badgeTitle,
    this.doctors = const [],
    this.actionPhone,
    this.visitPlan,
  });

  final ChatBubbleKind kind;
  final String text;
  final String timeLabel;
  final String? badgeTitle;
  final List<HospitalEntity> doctors;
  final String? actionPhone;
  final VisitPlanEntity? visitPlan;

  @override
  List<Object?> get props => [
    kind,
    text,
    timeLabel,
    badgeTitle,
    doctors,
    actionPhone,
    visitPlan,
  ];
}

class VoiceAssistantState extends Equatable {
  const VoiceAssistantState({
    required this.status,
    required this.history,
    this.currentTranscript = '',
    this.navigationEffect = VoiceNavigationEffect.none,
    this.pendingDialPhone,
  });

  final VoiceAssistantStatus status;
  final List<ChatBubble> history;
  final String currentTranscript;
  final VoiceNavigationEffect navigationEffect;
  final String? pendingDialPhone;

  VoiceAssistantState copyWith({
    VoiceAssistantStatus? status,
    List<ChatBubble>? history,
    String? currentTranscript,
    VoiceNavigationEffect? navigationEffect,
    String? pendingDialPhone,
    bool clearPendingDialPhone = false,
  }) {
    return VoiceAssistantState(
      status: status ?? this.status,
      history: history ?? this.history,
      currentTranscript: currentTranscript ?? this.currentTranscript,
      navigationEffect: navigationEffect ?? this.navigationEffect,
      pendingDialPhone: clearPendingDialPhone
          ? null
          : (pendingDialPhone ?? this.pendingDialPhone),
    );
  }

  @override
  List<Object?> get props => [
    status,
    history,
    currentTranscript,
    navigationEffect,
    pendingDialPhone,
  ];
}
