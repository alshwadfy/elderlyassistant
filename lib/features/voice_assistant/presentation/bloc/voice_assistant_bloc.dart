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
    this.userId = 'elder_hassan',
    this.voicePersona = 'warm',
    this.speechRate = 1.0,
    this.isArabic = true,
  });

  final String spokenText;
  final String userId;
  final String voicePersona;
  final double speechRate;
  final bool isArabic;

  @override
  List<Object?> get props => [
    spokenText,
    userId,
    voicePersona,
    speechRate,
    isArabic,
  ];
}

class VoiceNavigationEffectCleared extends VoiceAssistantEvent {
  const VoiceNavigationEffectCleared();
}

/// 9-Step AI Voice Assistant State Machine (`Bloc`).
///
/// Key guarantees:
/// 1. `droppable()` drops duplicate tremor taps during `processing`.
/// 2. Full `try/catch` + `Result` prevents permanent `processing` lockup.
/// 3. Uses live repositories: logs matched medication in `MedicationRepository`,
///    applies `specialtyFilter` in `HealthcareRepository`, resolves live Priority #1
///    in `FamilyRepository`, and emits navigation effects for `EMERGENCY` / `WAY_HOME`.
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
               text: 'صباح الخير يا حسن! هل أخذت حبة الصباح؟',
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
               text: 'رائع! جرعتك القادمة الساعة 1:00 م.',
               timeLabel: '10:31 ص',
             ),
           ],
         ),
       ) {
    on<VoiceListeningStarted>(_onListeningStarted);
    on<VoiceListeningCancelled>(_onListeningCancelled);
    on<VoiceCommandSubmitted>(_onCommandSubmitted, transformer: droppable());
    on<VoiceNavigationEffectCleared>(_onClearNavEffect);
  }

  final RafiqApiClient _apiClient;
  final MedicationRepository _medicationRepository;
  final HealthcareRepository _healthcareRepository;
  final FamilyRepository _familyRepository;
  int _sessionEpoch = 0;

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
        state.pendingDialPhone != null) {
      emit(
        state.copyWith(
          navigationEffect: VoiceNavigationEffect.none,
          clearPendingDialPhone: true,
        ),
      );
    }
  }

  EmergencyContactEntity? _resolveRequestedContact(
    Map<String, dynamic> entities,
  ) {
    final contacts = _familyRepository.currentContacts;
    if (contacts.isEmpty) return null;

    final rawName = ArabicDigits.normalizeArabicSearch(
      (entities['contact_name'] ?? '').toString(),
    );
    final rawRelation = ArabicDigits.normalizeArabicSearch(
      (entities['relation'] ?? '').toString(),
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
    final primaryContactLabel = primaryContact != null
        ? '${primaryContact.name} (${primaryContact.relation})'
        : (event.isArabic ? 'فاطمة (الابنة)' : 'Fatima (Daughter)');

    try {
      final result = await _apiClient.processVoiceInteraction(
        userId: event.userId,
        spokenText: trimmed,
        voicePersona: event.voicePersona,
        speechRate: event.speechRate,
        primaryContactName: primaryContact?.name,
        isArabic: event.isArabic,
      );

      if (isClosed || capturedEpoch != _sessionEpoch) return;

      final newBubbles = <ChatBubble>[...updatedWithUser];
      var navEffect = VoiceNavigationEffect.none;
      String? dialPhoneTarget;

      result.fold(
        onSuccess: (aiResult) {
          final replyTime = DateFormatters.formatTime(
            DateTime.now(),
            isArabic: event.isArabic,
          );
          if (aiResult.intent == 'CREATE_REMINDER') {
            final title = (aiResult.medicationName?.trim().isNotEmpty ?? false)
                ? aiResult.medicationName!.trim()
                : (event.isArabic ? 'تذكير صوتي جديد' : 'New Voice Reminder');
            final timeAr = aiResult.nextDoseTime ?? '5:00 م';
            _medicationRepository.addReminder(
              ReminderEntity(
                reminderId:
                    'rem_voice_${DateTime.now().microsecondsSinceEpoch}',
                elderId: event.userId,
                elderName: 'حسن إبراهيم',
                type: ReminderType.medication,
                title: title,
                scheduledTime: DateTime.now(),
                timeLabelAr: timeAr,
                timeLabelEn: '5:00 PM',
                repeatPattern: event.isArabic ? 'يومياً' : 'Daily',
                status: ReminderStatus.pending,
                startDate: DateTime.now(),
                remainingPills: 30,
              ),
            );
            newBubbles.add(
              ChatBubble(
                kind: ChatBubbleKind.doseLogged,
                badgeTitle: event.isArabic
                    ? '✓ أُضيف التذكير ($title)'
                    : '✓ Reminder Added ($title)',
                text: aiResult.responseText,
                timeLabel: replyTime,
              ),
            );
          } else if (aiResult.intent == 'CHECK_APPOINTMENTS') {
            final upcomingVisit = _healthcareRepository.currentVisits
                .where(
                  (v) =>
                      v.elderId == event.userId &&
                      v.status == VisitStatus.upcoming,
                )
                .firstOrNull;
            if (upcomingVisit == null) {
              newBubbles.add(
                ChatBubble(
                  kind: ChatBubbleKind.assistant,
                  text: event.isArabic
                      ? 'لا توجد زيارات طبية قادمة مسجّلة لك حالياً.'
                      : 'You have no upcoming medical visits scheduled right now.',
                  timeLabel: replyTime,
                ),
              );
            } else {
              final summary = event.isArabic
                  ? 'زيارتك القادمة في ${upcomingVisit.hospitalName} مع ${upcomingVisit.doctorName} (${upcomingVisit.specialty}) يوم ${upcomingVisit.dateLabelAr} الساعة ${upcomingVisit.timeLabelAr}. المرافق: ${upcomingVisit.companionName}.'
                  : 'Your next visit is at ${upcomingVisit.hospitalName} with ${upcomingVisit.doctorName} on ${upcomingVisit.dateLabelEn} at ${upcomingVisit.timeLabelEn}. Companion: ${upcomingVisit.companionName}.';
              newBubbles.add(
                ChatBubble(
                  kind: ChatBubbleKind.appointmentInfo,
                  badgeTitle: event.isArabic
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
                .where((r) => r.elderId == event.userId && r.isPending)
                .toList();
            final summaryText = pending.isEmpty
                ? (event.isArabic
                      ? 'أحسنت يا حسن! أكملت جميع أدويتك وتذكيراتك لهذا اليوم.'
                      : 'Well done! You completed all scheduled medications today.')
                : (event.isArabic
                      ? 'لديك ${pending.length} تذكيرات قادمة اليوم، أقربها «${pending.first.title}» الساعة ${pending.first.timeLabelAr}.'
                      : 'You have ${pending.length} upcoming reminders today; next is "${pending.first.title}" at ${pending.first.timeLabelEn}.');
            newBubbles.add(
              ChatBubble(
                kind: ChatBubbleKind.assistant,
                text: summaryText,
                timeLabel: replyTime,
              ),
            );
          } else if (aiResult.intent == 'LOG_DOSE' || aiResult.doseLogged) {
            final medTitle = _medicationRepository.logDoseByMedicationName(
              aiResult.medicationName,
              elderId: event.userId,
            );
            if (medTitle != null) {
              newBubbles.add(
                ChatBubble(
                  kind: ChatBubbleKind.doseLogged,
                  badgeTitle: event.isArabic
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
                  text: event.isArabic
                      ? 'لم أجد دواءً بهذا الاسم في جدولك الحالي. يمكنك فتح تبويب أدويتي للاختيار.'
                      : 'No matching medicine was found in your schedule. Open My Medicines to select it.',
                  timeLabel: replyTime,
                ),
              );
            }
          } else if (aiResult.intent == 'FIND_HOSPITAL' ||
              aiResult.intent == 'FIND_DOCTOR') {
            final filteredHospitals = _healthcareRepository.filterHospitals(
              specialty: aiResult.specialtyFilter ?? 'الكل',
            );
            newBubbles.add(
              ChatBubble(
                kind: ChatBubbleKind.assistant,
                text: aiResult.responseText,
                timeLabel: replyTime,
              ),
            );
            if (filteredHospitals.isNotEmpty) {
              newBubbles.add(
                ChatBubble(
                  kind: ChatBubbleKind.doctors,
                  text: event.isArabic
                      ? 'المستشفيات القريبة منك'
                      : 'Nearby Hospitals',
                  doctors: filteredHospitals,
                  timeLabel: replyTime,
                ),
              );
            }
          } else if (aiResult.intent == 'CALL_FAMILY') {
            final matchedContact = _resolveRequestedContact(aiResult.entities);
            final label = matchedContact != null
                ? '${matchedContact.name} (${matchedContact.relation})'
                : primaryContactLabel;
            final phone = matchedContact?.phone ?? '+20 10 1234 5678';
            dialPhoneTarget = phone;
            navEffect = VoiceNavigationEffect.dialPhone;
            newBubbles.add(
              ChatBubble(
                kind: ChatBubbleKind.familyCall,
                badgeTitle: event.isArabic
                    ? '📞 اتصال بالعائلة · $label'
                    : '📞 Calling Family · $label',
                text: event.isArabic
                    ? 'جارٍ الاتصال بـ ${matchedContact?.name ?? primaryContact?.name ?? "فاطمة"} الآن ($phone).'
                    : 'Calling ${matchedContact?.name ?? primaryContact?.name ?? "Fatima"} now ($phone).',
                actionPhone: phone,
                timeLabel: replyTime,
              ),
            );
          } else if (aiResult.intent == 'EMERGENCY') {
            navEffect = VoiceNavigationEffect.openEmergency;
            newBubbles.add(
              ChatBubble(
                kind: ChatBubbleKind.assistant,
                text: aiResult.responseText,
                timeLabel: replyTime,
              ),
            );
          } else if (aiResult.intent == 'WAY_HOME') {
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
          newBubbles.add(
            ChatBubble(
              kind: ChatBubbleKind.error,
              text: event.isArabic
                  ? 'تعذّر الاتصال بالمساعد الصوتي الآن. حاول مرة أخرى.'
                  : 'Could not reach the voice service right now. Please try again.',
              timeLabel: DateFormatters.formatTime(
                DateTime.now(),
                isArabic: event.isArabic,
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
        ),
      );

      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (!isClosed && capturedEpoch == _sessionEpoch) {
        emit(state.copyWith(status: VoiceAssistantStatus.idle));
      }
    } catch (_) {
      // Recovery guarantee: NEVER remain stuck in processing on unexpected throw!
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
}
