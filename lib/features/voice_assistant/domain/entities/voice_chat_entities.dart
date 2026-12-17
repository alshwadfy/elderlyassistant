import 'package:equatable/equatable.dart';
import '../../../../core/network/rafiq_api_client.dart';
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
  symptomGuidance,
  clarification,
  error,
}

enum VoiceNavigationEffect {
  none,
  openEmergency,
  openWayHome,
  openNextVisit,
  openHospitals,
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
    this.symptomGuidance,
    this.choices = const [],
    this.isOfflineRecovery = false,
  });

  final ChatBubbleKind kind;
  final String text;
  final String timeLabel;
  final String? badgeTitle;
  final List<HospitalEntity> doctors;
  final String? actionPhone;
  final VisitPlanEntity? visitPlan;
  final SymptomGuidancePayload? symptomGuidance;
  final List<VoiceChoice> choices;
  final bool isOfflineRecovery;

  @override
  List<Object?> get props => [
    kind,
    text,
    timeLabel,
    badgeTitle,
    doctors,
    actionPhone,
    visitPlan,
    symptomGuidance,
    choices,
    isOfflineRecovery,
  ];
}

class VoiceAssistantState extends Equatable {
  const VoiceAssistantState({
    required this.status,
    required this.history,
    this.currentTranscript = '',
    this.navigationEffect = VoiceNavigationEffect.none,
    this.pendingDialPhone,
    this.pendingAiEmergencyEvent,
    this.lastReplyText,
  });

  final VoiceAssistantStatus status;
  final List<ChatBubble> history;
  final String currentTranscript;
  final VoiceNavigationEffect navigationEffect;
  final String? pendingDialPhone;
  final Map<String, dynamic>? pendingAiEmergencyEvent;
  final String? lastReplyText;

  VoiceAssistantState copyWith({
    VoiceAssistantStatus? status,
    List<ChatBubble>? history,
    String? currentTranscript,
    VoiceNavigationEffect? navigationEffect,
    String? pendingDialPhone,
    bool clearPendingDialPhone = false,
    Map<String, dynamic>? pendingAiEmergencyEvent,
    bool clearPendingAiEmergencyEvent = false,
    String? lastReplyText,
    bool clearLastReplyText = false,
  }) {
    return VoiceAssistantState(
      status: status ?? this.status,
      history: history ?? this.history,
      currentTranscript: currentTranscript ?? this.currentTranscript,
      navigationEffect: navigationEffect ?? this.navigationEffect,
      pendingDialPhone: clearPendingDialPhone
          ? null
          : (pendingDialPhone ?? this.pendingDialPhone),
      pendingAiEmergencyEvent: clearPendingAiEmergencyEvent
          ? null
          : (pendingAiEmergencyEvent ?? this.pendingAiEmergencyEvent),
      lastReplyText: clearLastReplyText
          ? null
          : (lastReplyText ?? this.lastReplyText),
    );
  }

  @override
  List<Object?> get props => [
    status,
    history,
    currentTranscript,
    navigationEffect,
    pendingDialPhone,
    pendingAiEmergencyEvent,
    lastReplyText,
  ];
}
