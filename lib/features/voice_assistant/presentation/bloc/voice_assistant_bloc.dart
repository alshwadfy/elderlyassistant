import 'dart:typed_data';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/network/rafiq_api_client.dart';
import '../../../../core/utils/arabic_digits.dart';
import '../../../../core/utils/date_formatters.dart';
import '../../../family/data/repositories/family_repository_impl.dart';
import '../../../family/domain/entities/emergency_contact_entity.dart';
import '../../../family/domain/repositories/family_repository.dart';
import '../../../healthcare/data/repositories/healthcare_repository_impl.dart';
import '../../../healthcare/domain/entities/visit_plan_entity.dart';
import '../../../healthcare/domain/repositories/healthcare_repository.dart';
import '../../../medications/data/repositories/medication_repository_impl.dart';
import '../../../medications/domain/entities/reminder_entity.dart';
import '../../../medications/domain/repositories/medication_repository.dart';
import '../../domain/entities/voice_chat_entities.dart';

export '../../domain/entities/voice_chat_entities.dart';

sealed class VoiceAssistantEvent extends Equatable {
  const VoiceAssistantEvent();

  @override
  List<Object?> get props => [];
}

class VoiceListeningStarted extends VoiceAssistantEvent {
  const VoiceListeningStarted();
}

class VoiceListeningCancelled extends VoiceAssistantEvent {
  const VoiceListeningCancelled();
}

class VoiceCommandSubmitted extends VoiceAssistantEvent {
  const VoiceCommandSubmitted(
    this.spokenText, {
    this.userId = 'elder_nadia',
    this.firstName,
    this.voicePersona = 'warm',
    this.speechRate = 1.0,
    this.isArabic = true,
    this.choiceId,
  });

  final String spokenText;
  final String userId;
  final String? firstName;
  final String voicePersona;
  final double speechRate;
  final bool isArabic;
  final String? choiceId;

  @override
  List<Object?> get props => [
    spokenText,
    userId,
    firstName,
    voicePersona,
    speechRate,
    isArabic,
    choiceId,
  ];
}

class VoiceAudioSubmitted extends VoiceAssistantEvent {
  const VoiceAudioSubmitted(
    this.wavBytes, {
    this.userId = 'elder_nadia',
    this.firstName,
    this.voicePersona = 'warm',
    this.speechRate = 1.0,
    this.isArabic = true,
  });

  final Uint8List wavBytes;
  final String userId;
  final String? firstName;
  final String voicePersona;
  final double speechRate;
  final bool isArabic;

  @override
  List<Object?> get props => [
    wavBytes.length,
    userId,
    firstName,
    voicePersona,
    speechRate,
    isArabic,
  ];
}

class VoiceNavigationEffectCleared extends VoiceAssistantEvent {
  const VoiceNavigationEffectCleared();
}

/// 10-Intent AI Voice Assistant State Machine (`Bloc`).
///
/// Key guarantees:
/// 1. `droppable()` drops duplicate tremor taps during `processing`.
/// 2. Live mode reconciles Node's `result` locally without double-executing
///    `LOG_DOSE` / `CREATE_REMINDER` HTTP writes.
/// 3. Preserves `session_id` across turns and handles `needs_confirmation`
///    (`pending`) cleanly without falling through to execution.
/// 4. Local Red-Flag `EMERGENCY` keyword fallback fires immediately even when
///    `POST /api/voice/interact` returns `503 AI_UNAVAILABLE` or network error.
class VoiceAssistantBloc
    extends Bloc<VoiceAssistantEvent, VoiceAssistantState> {
  VoiceAssistantBloc({
    RafiqApiClient? apiClient,
    required MedicationRepository medicationRepository,
    HealthcareRepository? healthcareRepository,
    FamilyRepository? familyRepository,
  }) : _apiClient = apiClient ?? RafiqApiClient(),
       _medicationRepository = medicationRepository,
       _healthcareRepository =
           healthcareRepository ?? HealthcareRepositoryImpl(),
       _familyRepository = familyRepository ?? FamilyRepositoryImpl(),
       super(
         const VoiceAssistantState(
           status: VoiceAssistantStatus.idle,
           history: [
             ChatBubble(
               kind: ChatBubbleKind.assistant,
               text: 'صباح الخير يا حاجة نادية! هل أخذتِ حبة الصباح؟',
               timeLabel: '10:30 ص',
             ),
             ChatBubble(
               kind: ChatBubbleKind.user,
               text: '«نعم، أخذتها الآن مع الفطور.»',
               timeLabel: '10:31 ص',
             ),
             ChatBubble(
               kind: ChatBubbleKind.doseLogged,
               badgeTitle: '✓ سُجّلت الجرعة',
               text: 'رائع! جرعتك القادمة الساعة 1:30 م.',
               timeLabel: '10:31 ص',
             ),
           ],
         ),
       ) {
    on<VoiceListeningStarted>(_onListeningStarted);
    on<VoiceListeningCancelled>(_onListeningCancelled);
    on<VoiceCommandSubmitted>(_onCommandSubmitted, transformer: droppable());
    on<VoiceAudioSubmitted>(_onAudioSubmitted, transformer: droppable());
    on<VoiceNavigationEffectCleared>(_onClearNavEffect);
  }

  final RafiqApiClient _apiClient;
  final MedicationRepository _medicationRepository;
  final HealthcareRepository _healthcareRepository;
  final FamilyRepository _familyRepository;
  int _sessionEpoch = 0;
  String? _activeSessionId;

  String get _sessionId => _activeSessionId ??= _apiClient.newUuidV4();

  void _onListeningStarted(
    VoiceListeningStarted event,
    Emitter<VoiceAssistantState> emit,
  ) {
    if (state.status == VoiceAssistantStatus.processing) return;
    emit(
      state.copyWith(
        status: VoiceAssistantStatus.listening,
        currentTranscript: 'جارٍ الاستماع… تحدث الآن',
      ),
    );
  }

  void _onListeningCancelled(
    VoiceListeningCancelled event,
    Emitter<VoiceAssistantState> emit,
  ) {
    _sessionEpoch++;
    emit(
      state.copyWith(status: VoiceAssistantStatus.idle, currentTranscript: ''),
    );
  }

  void _onClearNavEffect(
    VoiceNavigationEffectCleared event,
    Emitter<VoiceAssistantState> emit,
  ) {
    if (state.navigationEffect != VoiceNavigationEffect.none ||
        state.pendingDialPhone != null ||
        state.pendingAiEmergencyEvent != null) {
      emit(
        state.copyWith(
          navigationEffect: VoiceNavigationEffect.none,
          clearPendingDialPhone: true,
          clearPendingAiEmergencyEvent: true,
        ),
      );
    }
  }

  EmergencyContactEntity? _resolveRequestedContact(
    Map<String, dynamic> entities, {
    Map<String, dynamic>? clientAction,
  }) {
    final contacts = _familyRepository.currentContacts;
    if (contacts.isEmpty) return null;

    final contactId =
        (clientAction?['contact_id'] ?? entities['contact_id'])?.toString() ??
        '';
    if (contactId.isNotEmpty) {
      final byId = contacts.where((c) => c.contactId == contactId).firstOrNull;
      if (byId != null) return byId;
    }

    final rawName = ArabicDigits.normalizeArabicSearch(
      (clientAction?['contact_name'] ?? entities['contact_name'] ?? '')
          .toString(),
    );
    final rawRelation = ArabicDigits.normalizeArabicSearch(
      (clientAction?['relation'] ?? entities['relation'] ?? '').toString(),
    );

    if (rawName.isNotEmpty) {
      for (final c in contacts) {
        final normName = ArabicDigits.normalizeArabicSearch(c.name);
        if (normName.contains(rawName) || rawName.contains(normName)) {
          return c;
        }
      }
    }
    if (rawRelation.isNotEmpty) {
      for (final c in contacts) {
        final normRel = ArabicDigits.normalizeArabicSearch(c.relation);
        if (normRel.contains(rawRelation) || rawRelation.contains(normRel)) {
          return c;
        }
      }
    }
    return contacts.first;
  }

  Map<String, dynamic> _buildElderContext(
    String userId, {
    String? firstName,
  }) {
    final meds = _medicationRepository.currentReminders
        .where((r) => r.elderId == userId)
        .map(
          (r) => {
            'reminder_id': r.reminderId,
            'title': r.title,
            'time_label_ar': r.timeLabelAr,
            'status': r.status.name,
          },
        )
        .toList(growable: false);
    final contacts = _familyRepository.currentContacts
        .map(
          (c) => {
            'contact_id': c.contactId,
            'name': c.name,
            'relation': c.relation,
            'is_emergency': c.isEmergencyContact,
          },
        )
        .toList(growable: false);
    final nextVisit = _healthcareRepository.currentVisits
        .where((v) => v.elderId == userId && v.status == VisitStatus.upcoming)
        .firstOrNull;
    final medicalProfile = _familyRepository.getMedicalProfile(userId);
    final doctorName = medicalProfile.resolvedDoctorName.trim();
    final resolvedFirstName = (firstName != null && firstName.trim().isNotEmpty)
        ? firstName.trim()
        : (_familyRepository.linkedElders
                  .where((e) => e.elderId == userId)
                  .firstOrNull
                  ?.name
                  .split(RegExp(r'\s+'))
                  .lastOrNull ??
              'نادية');

    return {
      'first_name': resolvedFirstName,
      'timezone': 'Africa/Cairo',
      'now': DateTime.now().toIso8601String(),
      if (doctorName.isNotEmpty) 'treating_doctor_name': doctorName,
      'medications': meds,
      'contacts': contacts,
      if (nextVisit != null)
        'next_visit': {
          'visit_id': nextVisit.appointmentId,
          'doctor_name': nextVisit.doctorName,
          'hospital_name': nextVisit.hospitalName,
          'scheduled_at': nextVisit.dateTime.toIso8601String(),
        },
    };
  }

  Future<void> _onAudioSubmitted(
    VoiceAudioSubmitted event,
    Emitter<VoiceAssistantState> emit,
  ) async {
    if (event.wavBytes.isEmpty) return;
    final capturedEpoch = _sessionEpoch;
    final nowLabel = DateFormatters.formatTime(
      DateTime.now(),
      isArabic: event.isArabic,
    );

    emit(
      state.copyWith(
        status: VoiceAssistantStatus.processing,
        currentTranscript: event.isArabic
            ? 'جارٍ تحويل الصوت إلى نص…'
            : 'Transcribing your voice…',
        navigationEffect: VoiceNavigationEffect.none,
      ),
    );

    final primaryContact = _familyRepository.currentContacts.firstOrNull;
    try {
      final result = await _apiClient.processVoiceAudioInteraction(
        wavBytes: event.wavBytes,
        userId: event.userId,
        voicePersona: event.voicePersona,
        speechRate: event.speechRate,
        sessionId: _sessionId,
        elderContext: _buildElderContext(
          event.userId,
          firstName: event.firstName,
        ),
        isArabic: event.isArabic,
      );

      if (isClosed || capturedEpoch != _sessionEpoch) return;

      final transcriptText = result.dataOrNull?.transcript.trim();
      final userDisplay = (transcriptText != null && transcriptText.isNotEmpty)
          ? '«$transcriptText»'
          : (event.isArabic ? '«رسالة صوتية»' : '“Voice message”');
      final updatedWithUser = [
        ...state.history,
        ChatBubble(
          kind: ChatBubbleKind.user,
          text: userDisplay,
          timeLabel: nowLabel,
        ),
      ];

      await _handleApiResult(
        result: result,
        rawInputText: transcriptText ?? '',
        updatedWithUser: updatedWithUser,
        userId: event.userId,
        isArabic: event.isArabic,
        primaryContact: primaryContact,
        capturedEpoch: capturedEpoch,
        emit: emit,
      );
    } catch (_) {
      if (!isClosed) {
        emit(
          state.copyWith(
            status: VoiceAssistantStatus.idle,
            history: [
              ...state.history,
              ChatBubble(
                kind: ChatBubbleKind.error,
                text: event.isArabic
                    ? 'حدث خطأ غير متوقع أثناء معالجة الصوت. يمكنك المحاولة مرة أخرى.'
                    : 'An unexpected error occurred while processing audio. Please retry.',
                isOfflineRecovery: true,
                actionPhone: primaryContact?.phone ?? '+20 10 1234 5678',
                timeLabel: nowLabel,
              ),
            ],
          ),
        );
      }
    }
  }

  Future<void> _onCommandSubmitted(
    VoiceCommandSubmitted event,
    Emitter<VoiceAssistantState> emit,
  ) async {
    final trimmed = event.spokenText.trim();
    if (trimmed.isEmpty) return;

    final capturedEpoch = _sessionEpoch;
    final nowLabel = DateFormatters.formatTime(
      DateTime.now(),
      isArabic: event.isArabic,
    );
    final formattedUserText = trimmed.startsWith('«') ? trimmed : '«$trimmed»';
    final updatedWithUser = [
      ...state.history,
      ChatBubble(
        kind: ChatBubbleKind.user,
        text: formattedUserText,
        timeLabel: nowLabel,
      ),
    ];

    emit(
      state.copyWith(
        status: VoiceAssistantStatus.processing,
        currentTranscript: trimmed,
        history: updatedWithUser,
        navigationEffect: VoiceNavigationEffect.none,
      ),
    );

    final primaryContact = _familyRepository.currentContacts.firstOrNull;

    try {
      final result = await _apiClient.processVoiceInteraction(
        userId: event.userId,
        spokenText: trimmed,
        voicePersona: event.voicePersona,
        speechRate: event.speechRate,
        primaryContactName: primaryContact?.name,
        choiceId: event.choiceId,
        sessionId: _sessionId,
        elderContext: _buildElderContext(
          event.userId,
          firstName: event.firstName,
        ),
        isArabic: event.isArabic,
      );

      if (isClosed || capturedEpoch != _sessionEpoch) return;

      await _handleApiResult(
        result: result,
        rawInputText: trimmed,
        updatedWithUser: updatedWithUser,
        userId: event.userId,
        isArabic: event.isArabic,
        primaryContact: primaryContact,
        capturedEpoch: capturedEpoch,
        emit: emit,
      );
    } catch (_) {
      if (!isClosed) {
        emit(
          state.copyWith(
            status: VoiceAssistantStatus.idle,
            history: [
              ...updatedWithUser,
              ChatBubble(
                kind: ChatBubbleKind.error,
                text: event.isArabic
                    ? 'حدث خطأ غير متوقع أثناء المعالجة. يمكنك المحاولة مرة أخرى.'
                    : 'An unexpected error occurred while processing. Please retry.',
                isOfflineRecovery: true,
                actionPhone: primaryContact?.phone ?? '+20 10 1234 5678',
                timeLabel: DateFormatters.formatTime(
                  DateTime.now(),
                  isArabic: event.isArabic,
                ),
              ),
            ],
          ),
        );
      }
    }
  }

  Future<void> _handleApiResult({
    required dynamic result,
    required String rawInputText,
    required List<ChatBubble> updatedWithUser,
    required String userId,
    required bool isArabic,
    required EmergencyContactEntity? primaryContact,
    required int capturedEpoch,
    required Emitter<VoiceAssistantState> emit,
  }) async {
    final primaryContactLabel = primaryContact != null
        ? '${primaryContact.name} (${primaryContact.relation})'
        : (isArabic ? 'فاطمة (الابنة)' : 'Fatima (Daughter)');
    final newBubbles = <ChatBubble>[...updatedWithUser];
    var navEffect = VoiceNavigationEffect.none;
    String? dialPhoneTarget;
    Map<String, dynamic>? pendingAiEmergency;
    String? spokenReply;

    result.fold(
      onSuccess: (AiVoiceApiResponse aiResult) {
        if (aiResult.sessionId != null && aiResult.sessionId!.isNotEmpty) {
          _activeSessionId = aiResult.sessionId;
        }
        final replyTime = DateFormatters.formatTime(
          DateTime.now(),
          isArabic: isArabic,
        );
        final actionType = aiResult.clientAction?['type']?.toString();
        spokenReply = aiResult.responseText;

        if (aiResult.intent == 'EMERGENCY' ||
            actionType == 'OPEN_EMERGENCY' ||
            (aiResult.symptomGuidance?.redFlagDetected ?? false)) {
          navEffect = VoiceNavigationEffect.openEmergency;
          pendingAiEmergency = aiResult.emergencyEvent;
          newBubbles.add(
            ChatBubble(
              kind: ChatBubbleKind.assistant,
              text: aiResult.responseText,
              timeLabel: replyTime,
            ),
          );
        } else if (aiResult.intent == 'SYMPTOM_GUIDANCE' ||
            actionType == 'SHOW_SYMPTOM_GUIDANCE') {
          final guidance =
              aiResult.symptomGuidance ?? const SymptomGuidancePayload();
          newBubbles.add(
            ChatBubble(
              kind: ChatBubbleKind.symptomGuidance,
              badgeTitle: isArabic
                  ? 'إرشادات راحة منزلية آمنة'
                  : 'Safe Home Comfort Guidance',
              text: aiResult.responseText,
              symptomGuidance: guidance,
              actionPhone: primaryContact?.phone ?? '+20 10 1234 5678',
              timeLabel: replyTime,
            ),
          );
        } else if (actionType == 'ASK_IF_HELP_NEEDED' ||
            aiResult.status == 'needs_confirmation' ||
            aiResult.status == 'pending' ||
            aiResult.pending != null ||
            (aiResult.status == 'needs_info' && aiResult.choices.isNotEmpty)) {
          // Never fall through to CREATE_REMINDER / LOG_DOSE while awaiting
          // confirmation (`pending` / `needs_confirmation`) or disambiguation.
          final effectiveChoices = aiResult.choices.isNotEmpty
              ? aiResult.choices
              : [
                  VoiceChoice(
                    id: 'confirm_yes',
                    label: isArabic ? 'نعم، تأكيد' : 'Yes, confirm',
                  ),
                  VoiceChoice(
                    id: 'confirm_no',
                    label: isArabic ? 'لا، إلغاء' : 'No, cancel',
                  ),
                ];
          final summaryText = aiResult.responseText.isNotEmpty
              ? aiResult.responseText
              : (aiResult.pending?.summary ?? '');
          newBubbles.add(
            ChatBubble(
              kind: ChatBubbleKind.clarification,
              badgeTitle: aiResult.status == 'needs_confirmation'
                  ? (isArabic ? 'تأكيد الإجراء' : 'Confirm Action')
                  : (isArabic
                        ? 'توضيح المساعد الذكي'
                        : 'Assistant Clarification'),
              text: summaryText,
              choices: effectiveChoices,
              actionPhone: primaryContact?.phone ?? '+20 10 1234 5678',
              timeLabel: replyTime,
            ),
          );
        } else if (aiResult.intent == 'CREATE_REMINDER') {
          final title = (aiResult.medicationName?.trim().isNotEmpty ?? false)
              ? aiResult.medicationName!.trim()
              : (isArabic ? 'تذكير صوتي جديد' : 'New Voice Reminder');
          final timeAr = aiResult.nextDoseTime ?? '5:00 م';

          if (aiResult.fromLiveServer) {
            // Live mode: Node already created the reminder and returned it in `result`.
            // Reconcile locally with ZERO duplicate HTTP POST!
            final createdPayload = aiResult.result?['reminder'] is Map
                ? (aiResult.result!['reminder'] as Map).map(
                    (k, v) => MapEntry(k.toString(), v),
                  )
                : aiResult.result;
            final repo = _medicationRepository;
            if (repo is MedicationRepositoryImpl &&
                createdPayload != null &&
                createdPayload.isNotEmpty) {
              final entity = ReminderEntity.fromJson({
                'elder_id': userId,
                'title': title,
                ...createdPayload,
              });
              if (entity.reminderId.isNotEmpty) {
                repo.applyRemoteUpsert(entity);
              }
            }
          } else {
            _medicationRepository.addReminder(
              ReminderEntity(
                reminderId:
                    'rem_voice_${DateTime.now().microsecondsSinceEpoch}',
                elderId: userId,
                elderName: 'الحجة نادية سعيد',
                type: ReminderType.medication,
                title: title,
                scheduledTime: DateTime.now(),
                timeLabelAr: timeAr,
                timeLabelEn: '5:00 PM',
                repeatPattern: isArabic ? 'يومياً' : 'Daily',
                status: ReminderStatus.pending,
                startDate: DateTime.now(),
                remainingPills: 30,
              ),
            );
          }

          newBubbles.add(
            ChatBubble(
              kind: ChatBubbleKind.doseLogged,
              badgeTitle: isArabic
                  ? '✓ أُضيف التذكير ($title)'
                  : '✓ Reminder Added ($title)',
              text: aiResult.responseText,
              timeLabel: replyTime,
            ),
          );
        } else if (aiResult.intent == 'CHECK_APPOINTMENTS') {
          final upcomingVisit = _healthcareRepository.currentVisits
              .where(
                (v) => v.elderId == userId && v.status == VisitStatus.upcoming,
              )
              .firstOrNull;
          if (upcomingVisit == null) {
            final noVisitText = aiResult.responseText.isNotEmpty &&
                    aiResult.fromLiveServer
                ? aiResult.responseText
                : (isArabic
                      ? 'لا توجد زيارات طبية قادمة مسجّلة لك حالياً.'
                      : 'You have no upcoming medical visits scheduled right now.');
            spokenReply = noVisitText;
            newBubbles.add(
              ChatBubble(
                kind: ChatBubbleKind.assistant,
                text: noVisitText,
                timeLabel: replyTime,
              ),
            );
          } else {
            final summary = isArabic
                ? 'زيارتك القادمة في ${upcomingVisit.hospitalName} مع ${upcomingVisit.doctorName} (${upcomingVisit.specialty}) يوم ${upcomingVisit.dateLabelAr} الساعة ${upcomingVisit.timeLabelAr}. المرافق: ${upcomingVisit.companionName}.'
                : 'Your next visit is at ${upcomingVisit.hospitalName} with ${upcomingVisit.doctorName} on ${upcomingVisit.dateLabelEn} at ${upcomingVisit.timeLabelEn}. Companion: ${upcomingVisit.companionName}.';
            spokenReply = summary;
            newBubbles.add(
              ChatBubble(
                kind: ChatBubbleKind.appointmentInfo,
                badgeTitle: isArabic
                    ? '📅 الزيارة الطبية القادمة'
                    : '📅 Next Medical Visit',
                text: summary,
                visitPlan: upcomingVisit,
                timeLabel: replyTime,
              ),
            );
          }
        } else if (aiResult.intent == 'CHECK_REMINDERS') {
          final pending = _medicationRepository.currentReminders
              .where((r) => r.elderId == userId && r.isPending)
              .toList();
          final summaryText = pending.isEmpty
              ? (isArabic
                    ? 'أحسنتِ! أكملتِ جميع أدويتك وتذكيراتك لهذا اليوم.'
                    : 'Well done! You completed all scheduled medications today.')
              : (isArabic
                    ? 'لديك ${pending.length} تذكيرات قادمة اليوم، أقربها «${pending.first.title}» الساعة ${pending.first.timeLabelAr}.'
                    : 'You have ${pending.length} upcoming reminders today; next is "${pending.first.title}" at ${pending.first.timeLabelEn}.');
          spokenReply = summaryText;
          newBubbles.add(
            ChatBubble(
              kind: ChatBubbleKind.assistant,
              text: summaryText,
              timeLabel: replyTime,
            ),
          );
        } else if (aiResult.intent == 'LOG_DOSE' || aiResult.doseLogged) {
          final serverReminderId =
              (aiResult.clientAction?['reminder_id'] ??
                      aiResult.entities['reminder_id'] ??
                      aiResult.result?['reminder_id'])
                  ?.toString();

          if (aiResult.fromLiveServer) {
            // Live mode: Node ALREADY executed `LOG_DOSE` in PostgreSQL!
            // Reconcile locally without calling `POST /api/reminders/:id/log-dose` again.
            final repo = _medicationRepository;
            String? matchedTitle = aiResult.medicationName;
            if (repo is MedicationRepositoryImpl &&
                serverReminderId != null &&
                serverReminderId.isNotEmpty) {
              final rawPills = aiResult.result?['remaining_pills'];
              final pills = rawPills is int
                  ? rawPills
                  : int.tryParse(rawPills?.toString() ?? '');
              repo.applyRemoteDoseLogged(
                serverReminderId,
                remainingPills: pills,
              );
              matchedTitle ??= repo.currentReminders
                  .where((r) => r.reminderId == serverReminderId)
                  .firstOrNull
                  ?.title;
            }
            newBubbles.add(
              ChatBubble(
                kind: ChatBubbleKind.doseLogged,
                badgeTitle: matchedTitle != null && matchedTitle.isNotEmpty
                    ? (isArabic
                          ? '✓ سُجّلت الجرعة ($matchedTitle)'
                          : '✓ Dose Logged ($matchedTitle)')
                    : (isArabic ? '✓ سُجّلت الجرعة' : '✓ Dose Logged'),
                text: aiResult.responseText,
                timeLabel: replyTime,
              ),
            );
          } else {
            String? medTitle;
            if (serverReminderId != null && serverReminderId.isNotEmpty) {
              final found = _medicationRepository.currentReminders
                  .where((r) => r.reminderId == serverReminderId)
                  .firstOrNull;
              if (found != null) {
                _medicationRepository.setStatus(
                  found.reminderId,
                  ReminderStatus.completed,
                  actor: DoseLoggedBy.elder,
                );
                medTitle = found.title;
              }
            }
            medTitle ??= _medicationRepository.logDoseByMedicationName(
              aiResult.medicationName,
              elderId: userId,
            );
            if (medTitle != null) {
              newBubbles.add(
                ChatBubble(
                  kind: ChatBubbleKind.doseLogged,
                  badgeTitle: isArabic
                      ? '✓ سُجّلت الجرعة ($medTitle)'
                      : '✓ Dose Logged ($medTitle)',
                  text: aiResult.responseText,
                  timeLabel: replyTime,
                ),
              );
            } else {
              newBubbles.add(
                ChatBubble(
                  kind: ChatBubbleKind.error,
                  text: isArabic
                      ? 'لم أجد دواءً بهذا الاسم في جدولك الحالي. يمكنك فتح سجلاتي للاختيار.'
                      : 'No matching medicine was found in your schedule. Open My Records to select it.',
                  timeLabel: replyTime,
                ),
              );
            }
          }
        } else if (aiResult.intent == 'FIND_HOSPITAL' ||
            aiResult.intent == 'FIND_DOCTOR') {
          final filteredHospitals = _healthcareRepository.filterHospitals(
            specialty: aiResult.specialtyFilter ?? 'الكل',
            elderId: userId,
          );
          final hospitalsToShow = filteredHospitals.isNotEmpty
              ? filteredHospitals
              : _healthcareRepository.filterHospitals(
                  specialty: aiResult.specialtyFilter ?? 'الكل',
                );
          newBubbles.add(
            ChatBubble(
              kind: ChatBubbleKind.assistant,
              text: aiResult.responseText,
              timeLabel: replyTime,
            ),
          );
          if (hospitalsToShow.isNotEmpty) {
            newBubbles.add(
              ChatBubble(
                kind: ChatBubbleKind.doctors,
                text: isArabic
                    ? 'المستشفيات المسجّلة القريبة منك'
                    : 'Nearby Saved Hospitals',
                doctors: hospitalsToShow,
                timeLabel: replyTime,
              ),
            );
          }
        } else if (aiResult.intent == 'CALL_FAMILY' ||
            actionType == 'DIAL_PHONE') {
          final matchedContact = _resolveRequestedContact(
            aiResult.entities,
            clientAction: aiResult.clientAction,
          );
          final serverResolvedPhone =
              (aiResult.clientAction?['phone'] ??
                      aiResult.result?['phone'] ??
                      '')
                  .toString()
                  .trim();
          final phone = serverResolvedPhone.isNotEmpty
              ? serverResolvedPhone
              : (matchedContact?.phone ?? '+20 10 1234 5678');
          final label = matchedContact != null
              ? '${matchedContact.name} (${matchedContact.relation})'
              : primaryContactLabel;
          dialPhoneTarget = phone;
          navEffect = VoiceNavigationEffect.dialPhone;
          newBubbles.add(
            ChatBubble(
              kind: ChatBubbleKind.familyCall,
              badgeTitle: isArabic
                  ? '📞 اتصال بالعائلة · $label'
                  : '📞 Calling Family · $label',
              text: isArabic
                  ? 'جارٍ الاتصال بـ ${matchedContact?.name ?? primaryContact?.name ?? "فاطمة"} الآن ($phone).'
                  : 'Calling ${matchedContact?.name ?? primaryContact?.name ?? "Fatima"} now ($phone).',
              actionPhone: phone,
              timeLabel: replyTime,
            ),
          );
        } else if (aiResult.intent == 'WAY_HOME' ||
            actionType == 'OPEN_WAY_HOME') {
          navEffect = VoiceNavigationEffect.openWayHome;
          newBubbles.add(
            ChatBubble(
              kind: ChatBubbleKind.assistant,
              text: aiResult.responseText,
              timeLabel: replyTime,
            ),
          );
        } else {
          newBubbles.add(
            ChatBubble(
              kind: ChatBubbleKind.assistant,
              text: aiResult.responseText,
              timeLabel: replyTime,
            ),
          );
        }
      },
      onFailure: (failure) {
        // Safety Decision D7 (`final_endpoints.md`): SOS NEVER depends on AI.
        // If AI returns `503 AI_UNAVAILABLE` or network fails on an urgent
        // utterance, local emergency keyword fallback triggers SOS immediately!
        if (RafiqApiClient.containsEmergencyKeyword(rawInputText)) {
          navEffect = VoiceNavigationEffect.openEmergency;
          pendingAiEmergency = {
            'severity': 'critical',
            'reason': const ['offline_keyword_fallback'],
            'source': 'voice',
            'detected_at': DateTime.now().toIso8601String(),
          };
          final fallbackMsg = isArabic
              ? 'سلامتك! سأفتح شاشة مساعدة الطوارئ فوراً وأشارك موقعك مع عائلتك.'
              : 'Opening Emergency Help immediately and alerting your family.';
          spokenReply = fallbackMsg;
          newBubbles.add(
            ChatBubble(
              kind: ChatBubbleKind.assistant,
              text: fallbackMsg,
              timeLabel: DateFormatters.formatTime(
                DateTime.now(),
                isArabic: isArabic,
              ),
            ),
          );
          return;
        }
        newBubbles.add(
          ChatBubble(
            kind: ChatBubbleKind.error,
            text: isArabic
                ? 'لا يوجد اتصال بالمساعد الصوتي حالياً. الأزرار السريعة والطوارئ والاتصال بالعائلة تعمل بدون إنترنت.'
                : 'Voice service is currently unavailable. Quick buttons, SOS, and family calls work offline.',
            actionPhone: primaryContact?.phone ?? '+20 10 1234 5678',
            isOfflineRecovery: true,
            timeLabel: DateFormatters.formatTime(
              DateTime.now(),
              isArabic: isArabic,
            ),
          ),
        );
      },
    );

    emit(
      state.copyWith(
        status: VoiceAssistantStatus.speaking,
        history: newBubbles,
        navigationEffect: navEffect,
        pendingDialPhone: dialPhoneTarget,
        clearPendingDialPhone: dialPhoneTarget == null,
        pendingAiEmergencyEvent: pendingAiEmergency,
        clearPendingAiEmergencyEvent: pendingAiEmergency == null,
        lastReplyText: spokenReply,
        clearLastReplyText: spokenReply == null,
      ),
    );

    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!isClosed && capturedEpoch == _sessionEpoch) {
      emit(state.copyWith(status: VoiceAssistantStatus.idle));
    }
  }
}
