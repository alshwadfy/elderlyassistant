import 'dart:async';
import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../error/app_failure.dart';
import '../utils/arabic_digits.dart';

/// Structured response from `POST /api/voice/interact` and `POST /ai/process-voice`.
class AiVoiceApiResponse extends Equatable {
  const AiVoiceApiResponse({
    required this.transcript,
    required this.intent,
    required this.entities,
    required this.responseText,
    this.clientAction,
    this.doseLogged = false,
    this.medicationName,
    this.nextDoseTime,
    this.specialtyFilter,
    this.audioUrl,
  });

  final String transcript;
  final String intent;
  final Map<String, dynamic> entities;
  final String responseText;

  /// Optional explicit command envelope telling the mobile client which local
  /// Cubit / OS process to execute (e.g. `DIAL_PHONE`, `ADD_REMINDER`,
  /// `CHECK_APPOINTMENTS`, `LOG_DOSE`, `OPEN_SCREEN`, `TRIGGER_SOS`).
  final Map<String, dynamic>? clientAction;
  final bool doseLogged;
  final String? medicationName;
  final String? nextDoseTime;
  final String? specialtyFilter;
  final String? audioUrl;

  factory AiVoiceApiResponse.fromJson(Map<String, dynamic> json) {
    final rawEntities = json['entities'];
    final entities = rawEntities is Map<String, dynamic>
        ? rawEntities
        : rawEntities is Map
        ? rawEntities.map((k, v) => MapEntry(k.toString(), v))
        : <String, dynamic>{};

    final rawAction = json['client_action'];
    final clientAction = rawAction is Map<String, dynamic>
        ? rawAction
        : rawAction is Map
        ? rawAction.map((k, v) => MapEntry(k.toString(), v))
        : null;

    return AiVoiceApiResponse(
      transcript: (json['transcript'] ?? '').toString(),
      intent: (json['intent'] ?? 'GENERAL_QUESTION').toString(),
      entities: entities,
      clientAction: clientAction,
      responseText: (json['response_text'] ?? json['reply_text'] ?? '')
          .toString(),
      doseLogged: json['dose_logged'] == true,
      medicationName: entities['medication']?.toString(),
      nextDoseTime: (json['next_dose_time'] ?? entities['time_label'])
          ?.toString(),
      specialtyFilter: entities['specialty']?.toString(),
      audioUrl: (json['audio_url'] ?? json['tts_audio_url'])?.toString(),
    );
  }

  @override
  List<Object?> get props => [
    transcript,
    intent,
    entities,
    clientAction,
    responseText,
    doseLogged,
    medicationName,
    nextDoseTime,
    specialtyFilter,
    audioUrl,
  ];
}

/// Cross-platform pooled HTTP API client for Rafiq (رفيق) using `package:http`.
///
/// Works identically across Android, iOS, Desktop, and Web (no `dart:io` sockets).
/// Uses typed `Result<T>` errors without silently swallowing failures, and sends
/// real `PATCH` requests for status updates. When `AppConfig.apiBaseUrl` is empty
/// (local/offline demo mode), deterministic Sequence Diagram 1-4 fallbacks are used.
class RafiqApiClient {
  RafiqApiClient({
    String? apiBaseUrl,
    String? aiBaseUrl,
    http.Client? client,
    String? Function()? authTokenProvider,
    Duration requestTimeout = const Duration(seconds: 6),
  }) : apiBaseUrl = apiBaseUrl ?? AppConfig.apiBaseUrl,
       aiBaseUrl = aiBaseUrl ?? AppConfig.aiBaseUrl,
       _client = client ?? http.Client(),
       _ownsClient = client == null,
       _authTokenProvider = authTokenProvider,
       _requestTimeout = requestTimeout;

  final String apiBaseUrl;
  final String aiBaseUrl;
  final http.Client _client;
  final bool _ownsClient;
  final String? Function()? _authTokenProvider;
  final Duration _requestTimeout;

  bool get isLiveConfigured => apiBaseUrl.isNotEmpty;

  Map<String, String> _buildHeaders() {
    final headers = <String, String>{
      'Content-Type': 'application/json; charset=utf-8',
      'Accept': 'application/json',
    };
    final token = _authTokenProvider?.call();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  Future<Result<Map<String, dynamic>>> getJson(String url) async {
    return _send(() => _client.get(Uri.parse(url), headers: _buildHeaders()));
  }

  Future<Result<Map<String, dynamic>>> postJson(
    String url,
    Map<String, dynamic> body,
  ) async {
    return _send(
      () => _client.post(
        Uri.parse(url),
        headers: _buildHeaders(),
        body: jsonEncode(body),
      ),
    );
  }

  Future<Result<Map<String, dynamic>>> patchJson(
    String url,
    Map<String, dynamic> body,
  ) async {
    return _send(
      () => _client.patch(
        Uri.parse(url),
        headers: _buildHeaders(),
        body: jsonEncode(body),
      ),
    );
  }

  Future<Result<Map<String, dynamic>>> deleteJson(String url) async {
    return _send(
      () => _client.delete(Uri.parse(url), headers: _buildHeaders()),
    );
  }

  Future<Result<Map<String, dynamic>>> _send(
    Future<http.Response> Function() requestFn,
  ) async {
    try {
      final response = await requestFn().timeout(_requestTimeout);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (response.body.trim().isEmpty) {
          return const Success(<String, dynamic>{});
        }
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return Success(decoded);
        }
        return const Failure(
          ServerFailure('Unexpected non-object JSON payload'),
        );
      }
      return Failure(
        ServerFailure(
          'HTTP ${response.statusCode}: ${response.reasonPhrase ?? 'Request failed'}',
          statusCode: response.statusCode,
        ),
      );
    } on TimeoutException catch (e) {
      return Failure(NetworkFailure('Request timed out', cause: e));
    } on FormatException catch (e) {
      return Failure(ServerFailure('Malformed response JSON', cause: e));
    } catch (e) {
      return Failure(NetworkFailure('Network request failed', cause: e));
    }
  }

  /// Sequence Diagrams 1 & 2:
  /// `POST /api/voice/interact` -> FastAPI `POST /ai/process-voice`.
  Future<Result<AiVoiceApiResponse>> processVoiceInteraction({
    required String userId,
    required String spokenText,
    required String voicePersona,
    required double speechRate,
    String? primaryContactName,
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      final result = await postJson('$apiBaseUrl/api/voice/interact', {
        'user_id': userId,
        'transcript': spokenText,
        'voice_persona': voicePersona,
        'speech_rate': speechRate,
      });
      if (result is Success<Map<String, dynamic>>) {
        return Success(AiVoiceApiResponse.fromJson(result.data));
      }
      if (result is Failure<Map<String, dynamic>>) {
        if (kDebugMode) {
          debugPrint(
            '[RafiqApiClient] processVoiceInteraction: ${result.failure.message}',
          );
        }
        return Failure(result.failure);
      }
    }

    // Deterministic offline NLU fallback when backend URL is not configured
    await Future<void>.delayed(const Duration(milliseconds: 350));
    final normalized = ArabicDigits.normalizeArabicSearch(spokenText);
    final contactName = primaryContactName ?? (isArabic ? 'فاطمة' : 'Fatima');

    // 1. EMERGENCY intent (prioritized before general phrases)
    if (normalized.contains('طوارئ') ||
        normalized.contains('تعبان') ||
        normalized.contains('اسعاف') ||
        normalized.contains('اغم') ||
        normalized.contains('اتنفس') ||
        normalized.contains('emergency') ||
        normalized.contains('ambulance')) {
      return Success(
        AiVoiceApiResponse(
          transcript: spokenText,
          intent: 'EMERGENCY',
          entities: const {'urgency': 'high'},
          responseText: isArabic
              ? 'سأفتح شاشة مساعدة الطوارئ فورًا وأشارك موقعك مع عائلتك.'
              : 'Opening Emergency Help now and sharing your live location with your family.',
        ),
      );
    }

    // 2. CREATE_REMINDER intent (voice reminder creation: FR-2.1)
    if (normalized.contains('ذكرني') ||
        normalized.contains('نبهني') ||
        normalized.contains('اضف تذكير') ||
        normalized.contains('اضافه تذكير') ||
        normalized.contains('remind me') ||
        normalized.contains('add reminder')) {
      final extractedMed =
          _extractMedicationEntity(normalized) ??
          (isArabic ? 'تذكير صوتي جديد' : 'New Voice Reminder');
      return Success(
        AiVoiceApiResponse(
          transcript: spokenText,
          intent: 'CREATE_REMINDER',
          entities: {
            'medication': extractedMed,
            'time_label': isArabic ? '5:00 م' : '5:00 PM',
          },
          medicationName: extractedMed,
          nextDoseTime: isArabic ? '5:00 م' : '5:00 PM',
          responseText: isArabic
              ? 'تمت إضافة تذكير «$extractedMed» الساعة 5:00 م إلى جدولك.'
              : 'Added reminder "$extractedMed" at 5:00 PM to your daily schedule.',
        ),
      );
    }

    // 3. CHECK_REMINDERS intent (query upcoming schedule without logging a dose)
    if (normalized.contains('ما هي ادويتي') ||
        normalized.contains('ادويتي القادمه') ||
        normalized.contains('موعد دوائي') ||
        normalized.contains('جدول اليوم') ||
        normalized.contains('ما هو جدولي') ||
        normalized.contains('check reminders') ||
        normalized.contains('upcoming meds') ||
        normalized.contains('next dose')) {
      return Success(
        AiVoiceApiResponse(
          transcript: spokenText,
          intent: 'CHECK_REMINDERS',
          entities: const {},
          responseText: isArabic
              ? 'أعرض لك مواعيد أدويتك المتبقية لهذا اليوم.'
              : 'Here are your remaining scheduled medications for today.',
        ),
      );
    }

    // 3.5 CHECK_APPOINTMENTS intent (query upcoming medical visits / doctor appointments)
    if (normalized.contains('زيارت') ||
        normalized.contains('زياره') ||
        normalized.contains('موعد الطبيب') ||
        normalized.contains('موعد الدكتور') ||
        normalized.contains('مواعيدي الطبيه') ||
        normalized.contains('حجز') ||
        normalized.contains('ميعاد الدكتور') ||
        normalized.contains('appointment') ||
        normalized.contains('next visit')) {
      return Success(
        AiVoiceApiResponse(
          transcript: spokenText,
          intent: 'CHECK_APPOINTMENTS',
          entities: const {'scope': 'upcoming'},
          clientAction: const {
            'type': 'QUERY_LOCAL_STATE',
            'target': 'upcoming_visits',
          },
          responseText: isArabic
              ? 'إليك تفاصيل زيارتك الطبية القادمة المسجّلة من العائلة.'
              : 'Here are the details of your upcoming family-recorded medical visit.',
        ),
      );
    }

    // 4. LOG_DOSE intent (extracts actual requested medication!)
    if (normalized.contains('اخذت') ||
        normalized.contains('شربت') ||
        normalized.contains('تناولت') ||
        normalized.contains('ميتفورمين') ||
        normalized.contains('املوديبين') ||
        normalized.contains('امولوديبين') ||
        normalized.contains('سكر') ||
        normalized.contains('ضغط') ||
        normalized.contains('فطور') ||
        normalized.contains('دواء') ||
        normalized.contains('حبه') ||
        normalized.contains('فيتامين') ||
        normalized.contains('نعم') ||
        normalized.contains('took') ||
        normalized.contains('pill') ||
        normalized.contains('med') ||
        normalized.contains('metformin') ||
        normalized.contains('amlodipine')) {
      final extractedMed = _extractMedicationEntity(normalized);
      final displayMed = extractedMed ?? (isArabic ? 'ميتفورمين' : 'Metformin');
      return Success(
        AiVoiceApiResponse(
          transcript: spokenText,
          intent: 'LOG_DOSE',
          entities: {
            if (extractedMed != null) 'medication': extractedMed,
            'time': DateTime.now().toIso8601String(),
          },
          responseText: isArabic
              ? 'رائع! سُجّلت جرعة $displayMed. جرعتك القادمة الساعة 7:00 م.'
              : 'Great! Logged your $displayMed dose. Next scheduled dose at 7:00 PM.',
          doseLogged: true,
          medicationName: extractedMed,
          nextDoseTime: isArabic ? '7:00 م' : '7:00 PM',
        ),
      );
    }

    // 3. FIND_HOSPITAL / FIND_DOCTOR intent
    if (normalized.contains('مستشف') ||
        normalized.contains('طبيب') ||
        normalized.contains('دكتور') ||
        normalized.contains('عياده') ||
        normalized.contains('قلب') ||
        normalized.contains('عيون') ||
        normalized.contains('عظام') ||
        normalized.contains('اسنان') ||
        normalized.contains('جلديه') ||
        normalized.contains('اقرب') ||
        normalized.contains('hospital') ||
        normalized.contains('doctor') ||
        normalized.contains('clinic')) {
      var specialty = isArabic ? 'الكل' : 'All';
      if (normalized.contains('قلب') || normalized.contains('cardio')) {
        specialty = 'القلب';
      } else if (normalized.contains('عيون') || normalized.contains('eye')) {
        specialty = 'العيون';
      } else if (normalized.contains('عظام') || normalized.contains('ortho')) {
        specialty = 'العظام';
      } else if (normalized.contains('اسنان') ||
          normalized.contains('dental')) {
        specialty = 'الأسنان';
      } else if (normalized.contains('جلد') || normalized.contains('derm')) {
        specialty = 'الجلدية';
      }
      return Success(
        AiVoiceApiResponse(
          transcript: spokenText,
          intent: 'FIND_HOSPITAL',
          entities: {'specialty': specialty, 'location': 'near_me'},
          responseText: isArabic
              ? 'إليك أقرب المستشفيات المناسبة لطلبك. أقربها مستشفى الأمل على بُعد 1.2 كم (5 دقائق بالسيارة).'
              : 'Here are the nearest matching hospitals. Closest is Al-Amal Hospital, 1.2 km away (5 min by car).',
          specialtyFilter: specialty,
        ),
      );
    }

    // 4. WAY_HOME intent
    if (normalized.contains('بيت') ||
        normalized.contains('منزل') ||
        normalized.contains('ارجع') ||
        normalized.contains('طريق') ||
        normalized.contains('تائه') ||
        normalized.contains('home') ||
        normalized.contains('way')) {
      return Success(
        AiVoiceApiResponse(
          transcript: spokenText,
          intent: 'WAY_HOME',
          entities: const {'destination': 'home'},
          responseText: isArabic
              ? 'لا تقلق يا حسن، أنت على بُعد 600 متر (8 دقائق مشيًا) من المنزل. سأفتح خريطة العودة الآن.'
              : 'Do not worry Hassan, you are 600 m (8 min walk) from home. Opening Way Home guidance now.',
        ),
      );
    }

    // 5. CALL_FAMILY intent (extracts specific requested person or relation!)
    if (normalized.contains('اتصل') ||
        normalized.contains('كلم') ||
        normalized.contains('ابنت') ||
        normalized.contains('بنتي') ||
        normalized.contains('ابن') ||
        normalized.contains('فاطم') ||
        normalized.contains('طارق') ||
        normalized.contains('مني') ||
        normalized.contains('عائل') ||
        normalized.contains('family') ||
        normalized.contains('call')) {
      String? targetName;
      String? targetRelation;
      if (normalized.contains('طارق') || normalized.contains('tarek')) {
        targetName = 'طارق';
        targetRelation = 'الابن';
      } else if (normalized.contains('مني') || normalized.contains('mona')) {
        targetName = 'منى';
        targetRelation = 'الابنة';
      } else if (normalized.contains('فاطم') || normalized.contains('fatima')) {
        targetName = 'فاطمة';
        targetRelation = 'الابنة';
      } else if (normalized.contains('ابني') || normalized.contains('son')) {
        targetRelation = 'الابن';
      } else if (normalized.contains('ابنت') ||
          normalized.contains('بنتي') ||
          normalized.contains('daughter')) {
        targetRelation = 'الابنة';
      }

      final displayWho = targetName ?? contactName;
      return Success(
        AiVoiceApiResponse(
          transcript: spokenText,
          intent: 'CALL_FAMILY',
          entities: {
            if (targetName != null) 'contact_name': targetName,
            if (targetRelation != null) 'relation': targetRelation,
          },
          clientAction: {
            'type': 'DIAL_PHONE',
            if (targetName != null) 'contact_name': targetName,
            if (targetRelation != null) 'relation': targetRelation,
          },
          responseText: isArabic
              ? 'جارٍ الاتصال بـ $displayWho الآن على الرقم المسجّل.'
              : 'Calling $displayWho now on their saved number.',
        ),
      );
    }

    // 6. Default GENERAL_QUESTION intent
    return Success(
      AiVoiceApiResponse(
        transcript: spokenText,
        intent: 'GENERAL_QUESTION',
        entities: const {},
        responseText: isArabic
            ? 'أنا معك يا حسن. يمكنك أن تطلب مني تسجيل دوائك، أو البحث عن أقرب مستشفى، أو الاتصال بعائلتك.'
            : 'I am right here with you, Hassan. Ask me to log a medicine, find nearby hospitals, or call your family.',
      ),
    );
  }

  String? _extractMedicationEntity(String normalizedQuery) {
    if (normalizedQuery.contains('ميتفورمين المساء') ||
        (normalizedQuery.contains('ميتفورمين') &&
            normalizedQuery.contains('مساء'))) {
      return 'ميتفورمين المساء';
    }
    if (normalizedQuery.contains('ميتفورمين') ||
        normalizedQuery.contains('سكر') ||
        normalizedQuery.contains('metformin')) {
      return 'ميتفورمين';
    }
    if (normalizedQuery.contains('املوديبين') ||
        normalizedQuery.contains('امولوديبين') ||
        normalizedQuery.contains('الصباح') ||
        normalizedQuery.contains('ضغط') ||
        normalizedQuery.contains('amlodipine')) {
      return 'أملوديبين';
    }
    if (normalizedQuery.contains('ماء') || normalizedQuery.contains('water')) {
      return 'اشرب الماء';
    }
    if (normalizedQuery.contains('علاج طبيعي') ||
        normalizedQuery.contains('تمارين')) {
      return 'تمارين العلاج الطبيعي';
    }
    if (normalizedQuery.contains('فيتامين') ||
        normalizedQuery.contains('vitamin')) {
      return 'فيتامين';
    }
    if (normalizedQuery.contains('اسبرين') ||
        normalizedQuery.contains('aspirin')) {
      return 'أسبرين';
    }
    return null;
  }

  /// Sequence Diagram 3: `POST /api/emergency/trigger`
  Future<Result<String>> triggerEmergency({
    required String userId,
    required double lat,
    required double lng,
    required String address,
  }) async {
    if (isLiveConfigured) {
      final result = await postJson('$apiBaseUrl/api/emergency/trigger', {
        'user_id': userId,
        'lat': lat,
        'lng': lng,
        'address': address,
        'triggered_at': DateTime.now().toIso8601String(),
      });
      return result.fold(
        onSuccess: (json) {
          final id = json['event_id']?.toString();
          if (id == null || id.isEmpty) {
            return const Failure(
              ServerFailure('Emergency API omitted event_id'),
            );
          }
          return Success(id);
        },
        onFailure: (f) {
          if (kDebugMode) {
            debugPrint(
              '[RafiqApiClient] triggerEmergency failed: ${f.message}',
            );
          }
          return Failure(f);
        },
      );
    }
    return Success('emg_${DateTime.now().millisecondsSinceEpoch}');
  }

  /// Sequence Diagram 3: `PATCH /api/emergency/{id}`
  Future<Result<bool>> updateEmergencyStatus({
    required String eventId,
    required String status,
  }) async {
    if (isLiveConfigured) {
      final result = await patchJson('$apiBaseUrl/api/emergency/$eventId', {
        'status': status,
        'resolved_at': DateTime.now().toIso8601String(),
      });
      return result.fold(
        onSuccess: (_) => const Success(true),
        onFailure: (f) {
          if (kDebugMode) {
            debugPrint(
              '[RafiqApiClient] updateEmergencyStatus failed: ${f.message}',
            );
          }
          return Failure(f);
        },
      );
    }
    return const Success(true);
  }

  /// Daily Check-in: `POST /api/checkins`
  Future<Result<bool>> submitDailyCheckIn({
    required String userId,
    required String mood,
    required bool tookMedicines,
    required bool drankWater,
    required bool movedToday,
  }) async {
    if (isLiveConfigured) {
      final result = await postJson('$apiBaseUrl/api/checkins', {
        'user_id': userId,
        'mood': mood,
        'took_medicines': tookMedicines,
        'drank_water': drankWater,
        'moved_today': movedToday,
        'created_at': DateTime.now().toIso8601String(),
      });
      return result.fold(
        onSuccess: (_) => const Success(true),
        onFailure: (f) {
          if (kDebugMode) {
            debugPrint(
              '[RafiqApiClient] submitDailyCheckIn failed: ${f.message}',
            );
          }
          return Failure(f);
        },
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 220));
    return const Success(true);
  }

  /// Sequence Diagrams 1 & 4: `POST /api/reminders/{id}/log-dose`
  Future<Result<bool>> notifyFamilyDoseLogged({
    required String reminderId,
    required String elderId,
    required String title,
    required String status,
    required String loggedBy,
  }) async {
    if (isLiveConfigured) {
      final result =
          await postJson('$apiBaseUrl/api/reminders/$reminderId/log-dose', {
            'reminder_id': reminderId,
            'elder_id': elderId,
            'title': title,
            'status': status,
            'logged_by': loggedBy,
            'logged_at': DateTime.now().toIso8601String(),
            'notify_family': true,
          });
      return result.fold(
        onSuccess: (_) => const Success(true),
        onFailure: (f) {
          if (kDebugMode) {
            debugPrint(
              '[RafiqApiClient] notifyFamilyDoseLogged failed: ${f.message}',
            );
          }
          return Failure(f);
        },
      );
    }
    return const Success(true);
  }

  /// Sequence Diagram 2: `GET /api/hospitals/nearby?lat=...&lng=...&specialty=...`
  Future<Result<Map<String, dynamic>>> fetchNearbyHospitals({
    required double lat,
    required double lng,
    String specialty = 'الكل',
  }) async {
    if (isLiveConfigured) {
      final q = Uri.encodeQueryComponent(specialty);
      return getJson(
        '$apiBaseUrl/api/hospitals/nearby?lat=$lat&lng=$lng&specialty=$q',
      );
    }
    return const Success(<String, dynamic>{'providers': <dynamic>[]});
  }

  /// Sequence Diagram 4 (Flow A): `POST /api/reminders`
  Future<Result<bool>> createReminderRemote(
    Map<String, dynamic> payload,
  ) async {
    if (isLiveConfigured) {
      final result = await postJson('$apiBaseUrl/api/reminders', payload);
      return result.fold(
        onSuccess: (_) => const Success(true),
        onFailure: (f) => Failure(f),
      );
    }
    return const Success(true);
  }

  /// Medication Stock Refill: `PATCH /api/reminders/{id}/refill`
  Future<Result<bool>> refillReminderStockRemote({
    required String reminderId,
    required int remainingPills,
  }) async {
    if (isLiveConfigured) {
      final result = await patchJson(
        '$apiBaseUrl/api/reminders/$reminderId/refill',
        {'remaining_pills': remainingPills},
      );
      return result.fold(
        onSuccess: (_) => const Success(true),
        onFailure: (f) => Failure(f),
      );
    }
    return const Success(true);
  }

  /// Sequence Diagram 4 (Flow B): `POST /api/appointments`
  Future<Result<bool>> createVisitPlanRemote(
    Map<String, dynamic> payload,
  ) async {
    if (isLiveConfigured) {
      final result = await postJson('$apiBaseUrl/api/appointments', payload);
      return result.fold(
        onSuccess: (_) => const Success(true),
        onFailure: (f) => Failure(f),
      );
    }
    return const Success(true);
  }

  /// Visit Plan Update: `PATCH /api/appointments/{id}`
  Future<Result<bool>> updateVisitPlanRemote(
    String appointmentId,
    Map<String, dynamic> payload,
  ) async {
    if (isLiveConfigured) {
      final result = await patchJson(
        '$apiBaseUrl/api/appointments/$appointmentId',
        payload,
      );
      return result.fold(
        onSuccess: (_) => const Success(true),
        onFailure: (f) => Failure(f),
      );
    }
    return const Success(true);
  }

  /// Shared Appointment / Visit Plan Cancellation: `PATCH /api/appointments/{id}/cancel`
  Future<Result<bool>> cancelVisitPlanRemote(String appointmentId) async {
    if (isLiveConfigured) {
      final result = await patchJson(
        '$apiBaseUrl/api/appointments/$appointmentId/cancel',
        {'status': 'cancelled'},
      );
      return result.fold(
        onSuccess: (_) => const Success(true),
        onFailure: (f) => Failure(f),
      );
    }
    return const Success(true);
  }

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
