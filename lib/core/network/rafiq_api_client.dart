import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:uuid/uuid.dart';

import '../config/app_config.dart';
import '../error/app_failure.dart';
import '../services/medicine_scanner_service.dart';
import '../utils/arabic_digits.dart';

/// Ambiguity disambiguation option returned by `POST /ai/process-voice` (`choices: [{id, label}]`).
class VoiceChoice extends Equatable {
  const VoiceChoice({required this.id, required this.label});

  final String id;
  final String label;

  factory VoiceChoice.fromJson(Map<String, dynamic> json) {
    return VoiceChoice(
      id: (json['id'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
    );
  }

  @override
  List<Object?> get props => [id, label];
}

/// Pending confirmation metadata (`needs_confirmation` -> "نعم/لأ").
class VoicePendingAction extends Equatable {
  const VoicePendingAction({
    required this.name,
    required this.summary,
    this.expiresIn = 60,
  });

  final String name;
  final String summary;
  final int expiresIn;

  factory VoicePendingAction.fromJson(Map<String, dynamic> json) {
    return VoicePendingAction(
      name: (json['name'] ?? '').toString(),
      summary: (json['summary'] ?? '').toString(),
      expiresIn: json['expires_in'] is int
          ? json['expires_in'] as int
          : int.tryParse(json['expires_in']?.toString() ?? '') ?? 60,
    );
  }

  @override
  List<Object?> get props => [name, summary, expiresIn];
}

/// Grounded MedlinePlus RAG citation (`citations: [{title, url, source}]`).
class VoiceCitation extends Equatable {
  const VoiceCitation({
    required this.title,
    required this.url,
    required this.source,
  });

  final String title;
  final String url;
  final String source;

  factory VoiceCitation.fromJson(Map<String, dynamic> json) {
    return VoiceCitation(
      title: (json['title'] ?? '').toString(),
      url: (json['url'] ?? '').toString(),
      source: (json['source'] ?? 'MedlinePlus · NIH').toString(),
    );
  }

  @override
  List<Object?> get props => [title, url, source];
}

/// Safe non-pharmacological symptom guidance card (`SYMPTOM_GUIDANCE` / `SHOW_SYMPTOM_GUIDANCE`).
class SymptomGuidancePayload extends Equatable {
  const SymptomGuidancePayload({
    this.redFlagDetected = false,
    this.severityLevel = 'mild',
    this.precautionsAr = const [],
    this.precautionsEn = const [],
    this.disclaimerAr =
        'تنبيه: إرشادات راحة عامة فقط وليست تشخيصاً طبياً أو بديلاً عن الطبيب.',
    this.disclaimerEn =
        'Note: General comfort guidance only, not a medical diagnosis or substitute for a doctor.',
    this.citations = const [],
    this.showCallFamilyCta = true,
    this.showNearbyHospitalCta = true,
  });

  final bool redFlagDetected;
  final String severityLevel;
  final List<String> precautionsAr;
  final List<String> precautionsEn;
  final String disclaimerAr;
  final String disclaimerEn;
  final List<VoiceCitation> citations;
  final bool showCallFamilyCta;
  final bool showNearbyHospitalCta;

  List<String> precautions({required bool isArabic}) {
    if (isArabic && precautionsAr.isNotEmpty) return precautionsAr;
    if (!isArabic && precautionsEn.isNotEmpty) return precautionsEn;
    return precautionsAr.isNotEmpty ? precautionsAr : precautionsEn;
  }

  String disclaimer({required bool isArabic}) =>
      isArabic ? disclaimerAr : disclaimerEn;

  factory SymptomGuidancePayload.fromJson(
    Map<String, dynamic> json, {
    List<VoiceCitation> topLevelCitations = const [],
  }) {
    List<String> strList(dynamic raw) {
      if (raw is List) {
        return raw
            .map((e) => e.toString().trim())
            .where((s) => s.isNotEmpty)
            .toList(growable: false);
      }
      return const [];
    }

    final nestedCitations = (json['citations'] is List)
        ? (json['citations'] as List)
              .whereType<Map>()
              .map(
                (m) => VoiceCitation.fromJson(
                  m.map((k, v) => MapEntry(k.toString(), v)),
                ),
              )
              .toList(growable: false)
        : topLevelCitations;

    return SymptomGuidancePayload(
      redFlagDetected: json['red_flag_detected'] == true,
      severityLevel: (json['severity_level'] ?? 'mild').toString(),
      precautionsAr: strList(json['precautions_ar']),
      precautionsEn: strList(json['precautions_en']),
      disclaimerAr:
          (json['disclaimer_ar'] ??
                  'تنبيه: إرشادات راحة عامة فقط وليست تشخيصاً طبياً أو بديلاً عن الطبيب.')
              .toString(),
      disclaimerEn:
          (json['disclaimer_en'] ??
                  'Note: General comfort guidance only, not a medical diagnosis or substitute for a doctor.')
              .toString(),
      citations: nestedCitations,
      showCallFamilyCta: json['show_call_family_cta'] != false,
      showNearbyHospitalCta: json['show_nearby_hospital_cta'] != false,
    );
  }

  @override
  List<Object?> get props => [
    redFlagDetected,
    severityLevel,
    precautionsAr,
    precautionsEn,
    disclaimerAr,
    disclaimerEn,
    citations,
    showCallFamilyCta,
    showNearbyHospitalCta,
  ];
}

/// Structured response from `POST /api/voice/interact` (`final_endpoints.md` §5.1).
class AiVoiceApiResponse extends Equatable {
  const AiVoiceApiResponse({
    required this.transcript,
    required this.intent,
    required this.entities,
    required this.responseText,
    this.status = 'done',
    this.urgency = 'none',
    this.sessionId,
    this.clientAction,
    this.result,
    this.doseLogged = false,
    this.medicationName,
    this.nextDoseTime,
    this.specialtyFilter,
    this.audioUrl,
    this.choices = const [],
    this.pending,
    this.citations = const [],
    this.emergencyEvent,
    this.symptomGuidance,
    this.fromLiveServer = false,
  });

  final String transcript;
  final String intent;
  final Map<String, dynamic> entities;
  final String responseText;
  final String status;
  final String urgency;
  final String? sessionId;
  final Map<String, dynamic>? clientAction;
  final Map<String, dynamic>? result;
  final bool doseLogged;
  final String? medicationName;
  final String? nextDoseTime;
  final String? specialtyFilter;
  final String? audioUrl;
  final List<VoiceChoice> choices;
  final VoicePendingAction? pending;
  final List<VoiceCitation> citations;
  final Map<String, dynamic>? emergencyEvent;
  final SymptomGuidancePayload? symptomGuidance;
  final bool fromLiveServer;

  factory AiVoiceApiResponse.fromJson(
    Map<String, dynamic> json, {
    bool fromLiveServer = true,
  }) {
    Map<String, dynamic> asMap(dynamic raw) {
      if (raw is Map<String, dynamic>) return raw;
      if (raw is Map) {
        return raw.map((k, v) => MapEntry(k.toString(), v));
      }
      return <String, dynamic>{};
    }

    final entities = asMap(json['entities']);
    final clientAction = json['client_action'] != null
        ? asMap(json['client_action'])
        : null;
    final resultNode = json['result'] != null ? asMap(json['result']) : null;

    final rawChoices = json['choices'];
    final choices = rawChoices is List
        ? rawChoices
              .map((item) {
                if (item is Map) {
                  return VoiceChoice.fromJson(asMap(item));
                }
                final label = item.toString();
                return VoiceChoice(id: label, label: label);
              })
              .where((c) => c.label.isNotEmpty)
              .toList(growable: false)
        : const <VoiceChoice>[];

    final rawCitations = json['citations'];
    final citations = rawCitations is List
        ? rawCitations
              .whereType<Map>()
              .map((m) => VoiceCitation.fromJson(asMap(m)))
              .toList(growable: false)
        : const <VoiceCitation>[];

    final pending = json['pending'] is Map
        ? VoicePendingAction.fromJson(asMap(json['pending']))
        : null;

    final emergencyEvent = json['emergency_event'] is Map
        ? asMap(json['emergency_event'])
        : null;

    SymptomGuidancePayload? guidance;
    if (json['symptom_guidance'] is Map) {
      guidance = SymptomGuidancePayload.fromJson(
        asMap(json['symptom_guidance']),
        topLevelCitations: citations,
      );
    } else if (clientAction != null &&
        clientAction['type']?.toString() == 'SHOW_SYMPTOM_GUIDANCE') {
      guidance = SymptomGuidancePayload.fromJson(
        clientAction,
        topLevelCitations: citations,
      );
    }

    return AiVoiceApiResponse(
      transcript: (json['transcript'] ?? '').toString(),
      intent: (json['intent'] ?? 'GENERAL_QUESTION').toString(),
      entities: entities,
      status: (json['status'] ?? 'done').toString(),
      urgency: (json['urgency'] ?? 'none').toString(),
      sessionId: json['session_id']?.toString(),
      clientAction: clientAction,
      result: resultNode,
      responseText: (json['response_text'] ?? json['reply_text'] ?? '')
          .toString(),
      doseLogged:
          json['dose_logged'] == true ||
          resultNode?['dose_logged'] == true ||
          (clientAction?['type']?.toString() == 'LOG_DOSE' &&
              (json['status'] ?? 'done').toString() == 'done'),
      medicationName: entities['medication']?.toString(),
      nextDoseTime:
          (resultNode?['next_dose_time'] ??
                  json['next_dose_time'] ??
                  entities['time_24h'] ??
                  entities['time_label'])
              ?.toString(),
      specialtyFilter: entities['specialty']?.toString(),
      audioUrl: (json['audio_url'] ?? json['tts_audio_url'])?.toString(),
      choices: choices,
      pending: pending,
      citations: citations,
      emergencyEvent: emergencyEvent,
      symptomGuidance: guidance,
      fromLiveServer: fromLiveServer,
    );
  }

  @override
  List<Object?> get props => [
    transcript,
    intent,
    entities,
    responseText,
    status,
    urgency,
    sessionId,
    clientAction,
    result,
    doseLogged,
    medicationName,
    nextDoseTime,
    specialtyFilter,
    audioUrl,
    choices,
    pending,
    citations,
    emergencyEvent,
    symptomGuidance,
    fromLiveServer,
  ];
}

/// Cross-platform pooled HTTP API client for Rafiq (رفيق) using `package:http`.
///
/// Follows `final_endpoints.md` Decision D1 and `D:\API_ENDPOINTS.md`:
/// - Talks strictly to Node.js (`API_BASE_URL`).
/// - Sends reactive `Authorization: Bearer <access_token>` JWT header.
/// - Handles `401` via single atomic `POST /api/auth/refresh` + retry preserving
///   the exact same UUIDv4 `Idempotency-Key`.
/// - Supports top-level JSON objects `{...}` AND JSON arrays `[...]`.
/// - Parses bilingual error envelopes `{"error": {"code", "message_ar", "message_en"}}`.
/// - Provides deterministic offline fallbacks when `API_BASE_URL` is unconfigured.
class RafiqApiClient {
  RafiqApiClient({
    String? apiBaseUrl,
    http.Client? client,
    String? Function()? authTokenProvider,
    String? Function()? refreshTokenProvider,
    Future<void> Function(String accessToken, String? refreshToken)?
    onTokensRefreshed,
    Future<void> Function()? onSessionExpired,
    Duration requestTimeout = const Duration(seconds: 8),
  }) : apiBaseUrl = apiBaseUrl ?? AppConfig.apiBaseUrl,
       _client = client ?? http.Client(),
       _ownsClient = client == null,
       _authTokenProvider = authTokenProvider,
       _refreshTokenProvider = refreshTokenProvider,
       _onTokensRefreshed = onTokensRefreshed,
       _onSessionExpired = onSessionExpired,
       _requestTimeout = requestTimeout;

  static const Uuid _uuid = Uuid();

  final String apiBaseUrl;
  final http.Client _client;
  final bool _ownsClient;
  String? Function()? _authTokenProvider;
  String? Function()? _refreshTokenProvider;
  Future<void> Function(String accessToken, String? refreshToken)?
  _onTokensRefreshed;
  Future<void> Function()? _onSessionExpired;
  final Duration _requestTimeout;
  final math.Random _rng = math.Random();
  Future<bool>? _refreshInFlight;

  bool get isLiveConfigured => apiBaseUrl.isNotEmpty;

  /// Dynamically binds reactive JWT/refresh callbacks after `AuthCubit` mounts.
  void bindAuthCallbacks({
    String? Function()? authTokenProvider,
    String? Function()? refreshTokenProvider,
    Future<void> Function(String accessToken, String? refreshToken)?
    onTokensRefreshed,
    Future<void> Function()? onSessionExpired,
  }) {
    if (authTokenProvider != null) _authTokenProvider = authTokenProvider;
    if (refreshTokenProvider != null) {
      _refreshTokenProvider = refreshTokenProvider;
    }
    if (onTokensRefreshed != null) _onTokensRefreshed = onTokensRefreshed;
    if (onSessionExpired != null) _onSessionExpired = onSessionExpired;
  }

  /// Strict UUIDv4 generator for `Idempotency-Key` & `request_id` headers.
  String newUuidV4() => _uuid.v4();

  Map<String, String> _buildHeaders({
    String? idempotencyKey,
    bool isArabic = true,
    bool isJson = true,
    String accept = 'application/json',
    bool includeAuth = true,
  }) {
    final headers = <String, String>{
      'Accept': accept,
      'Accept-Language': isArabic ? 'ar' : 'en',
    };
    if (isJson) {
      headers['Content-Type'] = 'application/json; charset=utf-8';
    }
    if (idempotencyKey != null && idempotencyKey.isNotEmpty) {
      headers['Idempotency-Key'] = idempotencyKey;
    }
    if (includeAuth) {
      final token = _authTokenProvider?.call();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    return headers;
  }

  bool _isAuthBypassPath(String url) {
    return url.contains('/api/auth/login') ||
        url.contains('/api/auth/register') ||
        url.contains('/api/auth/verify-otp') ||
        url.contains('/api/auth/refresh') ||
        url.contains('/api/auth/forgot-password') ||
        url.contains('/api/auth/reset-password');
  }

  Future<bool> _attemptTokenRefresh({bool isArabic = true}) async {
    if (_refreshInFlight != null) return _refreshInFlight!;
    final refreshToken = _refreshTokenProvider?.call();
    if (!isLiveConfigured || refreshToken == null || refreshToken.isEmpty) {
      return false;
    }
    final completer = Completer<bool>();
    _refreshInFlight = completer.future;
    try {
      final response = await _client
          .post(
            Uri.parse('$apiBaseUrl/api/auth/refresh'),
            headers: _buildHeaders(isArabic: isArabic, includeAuth: false),
            body: jsonEncode({'refresh_token': refreshToken}),
          )
          .timeout(_requestTimeout);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          final newAccess = (decoded['access_token'] ?? decoded['token'] ?? '')
              .toString();
          final newRefresh = decoded['refresh_token']?.toString();
          if (newAccess.isNotEmpty) {
            await _onTokensRefreshed?.call(newAccess, newRefresh);
            completer.complete(true);
            return true;
          }
        }
      }
      await _onSessionExpired?.call();
      completer.complete(false);
      return false;
    } catch (_) {
      completer.complete(false);
      return false;
    } finally {
      _refreshInFlight = null;
    }
  }

  Future<Result<Map<String, dynamic>>> getJson(
    String url, {
    bool isArabic = true,
  }) async {
    return _send(
      url: url,
      requestFn: (_) => _client.get(
        Uri.parse(url),
        headers: _buildHeaders(isArabic: isArabic),
      ),
      isArabic: isArabic,
    );
  }

  Future<Result<Map<String, dynamic>>> postJson(
    String url,
    Map<String, dynamic> body, {
    bool includeIdempotency = false,
    String? idempotencyKey,
    bool isArabic = true,
  }) async {
    final key = includeIdempotency ? (idempotencyKey ?? newUuidV4()) : null;
    return _send(
      url: url,
      idempotencyKey: key,
      requestFn: (idem) => _client.post(
        Uri.parse(url),
        headers: _buildHeaders(idempotencyKey: idem, isArabic: isArabic),
        body: jsonEncode(body),
      ),
      isArabic: isArabic,
    );
  }

  Future<Result<Map<String, dynamic>>> putJson(
    String url,
    Map<String, dynamic> body, {
    bool includeIdempotency = false,
    String? idempotencyKey,
    bool isArabic = true,
  }) async {
    final key = includeIdempotency ? (idempotencyKey ?? newUuidV4()) : null;
    return _send(
      url: url,
      idempotencyKey: key,
      requestFn: (idem) => _client.put(
        Uri.parse(url),
        headers: _buildHeaders(idempotencyKey: idem, isArabic: isArabic),
        body: jsonEncode(body),
      ),
      isArabic: isArabic,
    );
  }

  Future<Result<Map<String, dynamic>>> patchJson(
    String url,
    Map<String, dynamic> body, {
    bool includeIdempotency = false,
    String? idempotencyKey,
    bool isArabic = true,
  }) async {
    final key = includeIdempotency ? (idempotencyKey ?? newUuidV4()) : null;
    return _send(
      url: url,
      idempotencyKey: key,
      requestFn: (idem) => _client.patch(
        Uri.parse(url),
        headers: _buildHeaders(idempotencyKey: idem, isArabic: isArabic),
        body: jsonEncode(body),
      ),
      isArabic: isArabic,
    );
  }

  Future<Result<Map<String, dynamic>>> deleteJson(
    String url, {
    bool includeIdempotency = false,
    String? idempotencyKey,
    bool isArabic = true,
  }) async {
    final key = includeIdempotency ? (idempotencyKey ?? newUuidV4()) : null;
    return _send(
      url: url,
      idempotencyKey: key,
      requestFn: (idem) => _client.delete(
        Uri.parse(url),
        headers: _buildHeaders(idempotencyKey: idem, isArabic: isArabic),
      ),
      isArabic: isArabic,
    );
  }

  Future<Result<Map<String, dynamic>>> _send({
    required String url,
    required Future<http.Response> Function(String? idempotencyKey) requestFn,
    String? idempotencyKey,
    bool isArabic = true,
    bool allowRefreshRetry = true,
  }) async {
    try {
      var response = await requestFn(idempotencyKey).timeout(_requestTimeout);
      if (response.statusCode == 401 &&
          allowRefreshRetry &&
          !_isAuthBypassPath(url)) {
        final refreshed = await _attemptTokenRefresh(isArabic: isArabic);
        if (refreshed) {
          response = await requestFn(idempotencyKey).timeout(_requestTimeout);
        }
      }
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (response.body.trim().isEmpty) {
          return const Success(<String, dynamic>{});
        }
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return Success(decoded);
        }
        if (decoded is List) {
          return Success(<String, dynamic>{'items': decoded});
        }
        return const Failure(
          ServerFailure('Unexpected non-object JSON payload'),
        );
      }
      final envelope = _extractEnvelope(response.body, isArabic: isArabic);
      return Failure(
        ServerFailure(
          envelope.message ??
              'HTTP ${response.statusCode}: ${response.reasonPhrase ?? 'Request failed'}',
          statusCode: response.statusCode,
          code: envelope.code,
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

  ({String? message, String? code}) _extractEnvelope(
    String body, {
    required bool isArabic,
  }) {
    if (body.trim().isEmpty) return (message: null, code: null);
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        final err = decoded['error'];
        if (err is Map) {
          final code = err['code']?.toString();
          final localized = isArabic
              ? err['message_ar']?.toString()
              : err['message_en']?.toString();
          if (localized != null && localized.isNotEmpty) {
            return (message: localized, code: code);
          }
          final fallback =
              err['message_en'] ?? err['message_ar'] ?? err['message'] ?? code;
          return (message: fallback?.toString(), code: code);
        }
        final topMsg = isArabic
            ? (decoded['message_ar'] ?? decoded['message'])
            : (decoded['message_en'] ?? decoded['message']);
        if (topMsg != null && topMsg.toString().isNotEmpty) {
          return (
            message: topMsg.toString(),
            code: decoded['code']?.toString(),
          );
        }
      }
    } catch (_) {}
    return (message: null, code: null);
  }

  // =========================================================================
  // 1. Auth Endpoints (`D:\API_ENDPOINTS.md` §1)
  // =========================================================================

  /// `POST /api/auth/register`
  Future<Result<Map<String, dynamic>>> registerRemote({
    required String name,
    required String phone,
    required String password,
    required String role,
    String email = '',
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      return postJson(
        '$apiBaseUrl/api/auth/register',
        {
          'name': name,
          'phone': phone,
          'password': password,
          'role': role,
          if (email.isNotEmpty) 'email': email,
        },
        isArabic: isArabic,
      );
    }
    return Success(<String, dynamic>{
      'pairing_code': role == 'elder' ? '482916' : null,
      'otp_sent': true,
    });
  }

  /// `POST /api/auth/verify-otp`
  Future<Result<Map<String, dynamic>>> verifyOtpRemote({
    required String phone,
    required String code,
    required String purpose, // "register" | "password_reset"
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      return postJson(
        '$apiBaseUrl/api/auth/verify-otp',
        {
          'phone': phone,
          'code': code,
          'otp': code,
          'purpose': purpose,
        },
        isArabic: isArabic,
      );
    }
    return Success(<String, dynamic>{
      'verified': true,
      'purpose': purpose,
      if (purpose == 'password_reset') 'reset_token': 'offline_reset_token',
    });
  }

  /// `POST /api/auth/login`
  Future<Result<Map<String, dynamic>>> loginRemote({
    required String phone,
    required String password,
    String? role,
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      return postJson(
        '$apiBaseUrl/api/auth/login',
        {
          'phone': phone,
          'password': password,
          if (role != null) 'role': role,
        },
        isArabic: isArabic,
      );
    }
    return const Success(<String, dynamic>{});
  }

  /// `POST /api/auth/forgot-password`
  Future<Result<Map<String, dynamic>>> forgotPasswordRemote({
    required String phone,
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      return postJson(
        '$apiBaseUrl/api/auth/forgot-password',
        {'phone': phone},
        isArabic: isArabic,
      );
    }
    return const Success(<String, dynamic>{'otp_sent': true});
  }

  /// `POST /api/auth/reset-password`
  Future<Result<Map<String, dynamic>>> resetPasswordRemote({
    required String phone,
    required String newPassword,
    String? resetToken,
    String? otp,
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      return postJson(
        '$apiBaseUrl/api/auth/reset-password',
        {
          'phone': phone,
          'new_password': newPassword,
          'password': newPassword,
          if (resetToken != null && resetToken.isNotEmpty)
            'reset_token': resetToken,
          if (otp != null && otp.isNotEmpty) 'otp': otp,
          if (otp != null && otp.isNotEmpty) 'code': otp,
        },
        isArabic: isArabic,
      );
    }
    return const Success(<String, dynamic>{'reset': true});
  }

  /// `POST /api/auth/refresh`
  Future<Result<Map<String, dynamic>>> refreshAuthToken(
    String refreshToken,
  ) async {
    if (isLiveConfigured) {
      return postJson('$apiBaseUrl/api/auth/refresh', {
        'refresh_token': refreshToken,
      });
    }
    return const Success(<String, dynamic>{});
  }

  /// `POST /api/auth/logout`
  Future<Result<bool>> logoutRemote({String? refreshToken}) async {
    if (isLiveConfigured) {
      final token = refreshToken ?? _refreshTokenProvider?.call();
      final res = await postJson('$apiBaseUrl/api/auth/logout', {
        if (token != null && token.isNotEmpty) 'refresh_token': token,
      });
      return res.fold(
        onSuccess: (_) => const Success(true),
        onFailure: (f) => Failure(f),
      );
    }
    return const Success(true);
  }

  // =========================================================================
  // 2. Family Linking, Permissions & Emergency Contacts (§2 & §3)
  // =========================================================================

  /// `GET /api/family/elders`
  Future<Result<Map<String, dynamic>>> fetchLinkedElders({
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      return getJson('$apiBaseUrl/api/family/elders', isArabic: isArabic);
    }
    return const Success(<String, dynamic>{'items': <dynamic>[]});
  }

  /// `POST /api/family/link-request`
  Future<Result<Map<String, dynamic>>> createLinkRequestRemote({
    required String elderCodeOrPhone,
    String? relation,
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      final normalized = ArabicDigits.toWesternDigits(elderCodeOrPhone.trim());
      final digitsOnly = normalized.replaceAll(RegExp(r'[^0-9]'), '');
      final isPairingCode =
          digitsOnly.length == 6 || normalized.toUpperCase().startsWith('RFQ');
      return postJson(
        '$apiBaseUrl/api/family/link-request',
        {
          if (isPairingCode)
            'pairing_code': digitsOnly.length == 6 ? digitsOnly : normalized
          else
            'phone': normalized,
          if (relation != null && relation.isNotEmpty) 'relation': relation,
        },
        includeIdempotency: true,
        isArabic: isArabic,
      );
    }
    return const Success(<String, dynamic>{});
  }

  /// `PATCH /api/family/link-request/:requestId`
  Future<Result<Map<String, dynamic>>> respondLinkRequestRemote({
    required String requestId,
    required String status, // "approved" | "declined"
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      return patchJson(
        '$apiBaseUrl/api/family/link-request/$requestId',
        {'status': status},
        includeIdempotency: true,
        isArabic: isArabic,
      );
    }
    return const Success(<String, dynamic>{});
  }

  /// `GET /api/family/permissions`
  Future<Result<Map<String, dynamic>>> fetchFamilyPermissions({
    String? elderId,
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      final qs = elderId != null && elderId.isNotEmpty
          ? '?elder_id=${Uri.encodeQueryComponent(elderId)}'
          : '';
      return getJson(
        '$apiBaseUrl/api/family/permissions$qs',
        isArabic: isArabic,
      );
    }
    return const Success(<String, dynamic>{});
  }

  /// `PUT /api/family/permissions`
  Future<Result<Map<String, dynamic>>> updateFamilyPermissionsRemote({
    required Map<String, dynamic> payload,
    String? elderId,
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      return putJson(
        '$apiBaseUrl/api/family/permissions',
        {
          if (elderId != null && elderId.isNotEmpty) 'elder_id': elderId,
          ...payload,
        },
        isArabic: isArabic,
      );
    }
    return const Success(<String, dynamic>{});
  }

  /// `GET /api/elders/:elderId/emergency-contacts`
  Future<Result<Map<String, dynamic>>> fetchEmergencyContacts(
    String elderId, {
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      return getJson(
        '$apiBaseUrl/api/elders/$elderId/emergency-contacts',
        isArabic: isArabic,
      );
    }
    return const Success(<String, dynamic>{'items': <dynamic>[]});
  }

  /// `POST /api/elders/:elderId/emergency-contacts`
  Future<Result<Map<String, dynamic>>> createEmergencyContactRemote({
    required String elderId,
    required Map<String, dynamic> payload,
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      return postJson(
        '$apiBaseUrl/api/elders/$elderId/emergency-contacts',
        payload,
        includeIdempotency: true,
        isArabic: isArabic,
      );
    }
    return const Success(<String, dynamic>{});
  }

  /// `PUT /api/elders/:elderId/emergency-contacts/order`
  Future<Result<Map<String, dynamic>>> reorderEmergencyContactsRemote({
    required String elderId,
    required List<Map<String, dynamic>> order,
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      return putJson(
        '$apiBaseUrl/api/elders/$elderId/emergency-contacts/order',
        {
          'order': order,
          'contacts': order,
        },
        isArabic: isArabic,
      );
    }
    return const Success(<String, dynamic>{});
  }

  /// `DELETE /api/elders/:elderId/emergency-contacts/:contactId`
  Future<Result<bool>> deleteEmergencyContactRemote({
    required String elderId,
    required String contactId,
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      final res = await deleteJson(
        '$apiBaseUrl/api/elders/$elderId/emergency-contacts/$contactId',
        isArabic: isArabic,
      );
      return res.fold(
        onSuccess: (_) => const Success(true),
        onFailure: (f) => Failure(f),
      );
    }
    return const Success(true);
  }

  // =========================================================================
  // 3. Emergency SOS (§3)
  // =========================================================================

  /// `GET /api/emergency/active`
  Future<Result<Map<String, dynamic>>> fetchActiveEmergency({
    String? elderId,
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      final qs = elderId != null && elderId.isNotEmpty
          ? '?elder_id=${Uri.encodeQueryComponent(elderId)}'
          : '';
      return getJson('$apiBaseUrl/api/emergency/active$qs', isArabic: isArabic);
    }
    return const Success(<String, dynamic>{});
  }

  /// `GET /api/emergency/:eventId`
  Future<Result<Map<String, dynamic>>> fetchEmergencyById(
    String eventId, {
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      return getJson(
        '$apiBaseUrl/api/emergency/$eventId',
        isArabic: isArabic,
      );
    }
    return const Success(<String, dynamic>{});
  }

  /// `POST /api/emergency/trigger`
  Future<Result<String>> triggerEmergency({
    required String userId,
    required double lat,
    required double lng,
    required String address,
    String source = 'button',
    Map<String, dynamic>? aiEvent,
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      final result = await postJson(
        '$apiBaseUrl/api/emergency/trigger',
        {
          'user_id': userId,
          'elder_id': userId,
          'lat': lat,
          'lng': lng,
          'address': address,
          'source': source,
          if (aiEvent != null) 'ai_event': aiEvent,
          'triggered_at': DateTime.now().toIso8601String(),
        },
        includeIdempotency: true,
        isArabic: isArabic,
      );
      return result.fold(
        onSuccess: (json) {
          final eventObj = json['event'] is Map ? json['event'] as Map : null;
          final id = (json['event_id'] ??
                  json['alert_id'] ??
                  json['id'] ??
                  eventObj?['event_id'] ??
                  eventObj?['id'])
              ?.toString();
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

  /// `PATCH /api/emergency/:eventId` (`cancelled_by_elder` | `acknowledged` | `resolved`)
  Future<Result<bool>> updateEmergencyStatus({
    required String eventId,
    required String status,
    String? responderName,
    double? responderLat,
    double? responderLng,
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      final result = await patchJson(
        '$apiBaseUrl/api/emergency/$eventId',
        {
          'status': status,
          if (responderName != null && responderName.isNotEmpty)
            'responder_name': responderName,
          if (responderLat != null) 'responder_lat': responderLat,
          if (responderLng != null) 'responder_lng': responderLng,
          'resolved_at': DateTime.now().toIso8601String(),
        },
        includeIdempotency: true,
        isArabic: isArabic,
      );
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

  // =========================================================================
  // 4.1 Medications & Reminders (§4.1)
  // =========================================================================

  /// `GET /api/reminders?elder_id=&date=`
  Future<Result<Map<String, dynamic>>> fetchReminders({
    required String elderId,
    String? date,
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      final params = <String, String>{
        'elder_id': elderId,
        if (date != null && date.isNotEmpty) 'date': date,
      };
      final uri = Uri.parse(
        '$apiBaseUrl/api/reminders',
      ).replace(queryParameters: params);
      return getJson(uri.toString(), isArabic: isArabic);
    }
    return const Success(<String, dynamic>{'items': <dynamic>[]});
  }

  /// `POST /api/reminders` — returns raw server payload for `reminder_id` reconciliation.
  Future<Result<Map<String, dynamic>>> createReminderWithPayloadRemote(
    Map<String, dynamic> payload, {
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      return postJson(
        '$apiBaseUrl/api/reminders',
        payload,
        includeIdempotency: true,
        isArabic: isArabic,
      );
    }
    return Success(payload);
  }

  /// Backwards-compatible wrapper returning `Result<bool>`.
  Future<Result<bool>> createReminderRemote(
    Map<String, dynamic> payload,
  ) async {
    final res = await createReminderWithPayloadRemote(payload);
    return res.fold(
      onSuccess: (_) => const Success(true),
      onFailure: (f) => Failure(f),
    );
  }

  /// `PATCH /api/reminders/:reminderId`
  Future<Result<Map<String, dynamic>>> updateReminderRemote(
    String reminderId,
    Map<String, dynamic> payload, {
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      return patchJson(
        '$apiBaseUrl/api/reminders/$reminderId',
        payload,
        includeIdempotency: true,
        isArabic: isArabic,
      );
    }
    return Success(payload);
  }

  /// `DELETE /api/reminders/:reminderId`
  Future<Result<bool>> deleteReminderRemote(
    String reminderId, {
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      final res = await deleteJson(
        '$apiBaseUrl/api/reminders/$reminderId',
        includeIdempotency: true,
        isArabic: isArabic,
      );
      return res.fold(
        onSuccess: (_) => const Success(true),
        onFailure: (f) => Failure(f),
      );
    }
    return const Success(true);
  }

  /// `POST /api/reminders/:reminderId/log-dose`
  Future<Result<bool>> notifyFamilyDoseLogged({
    required String reminderId,
    required String elderId,
    required String title,
    required String status,
    required String loggedBy,
    String? loggedByName,
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      final result = await postJson(
        '$apiBaseUrl/api/reminders/$reminderId/log-dose',
        {
          'reminder_id': reminderId,
          'elder_id': elderId,
          'title': title,
          'status': status,
          'logged_by': loggedBy,
          if (loggedByName != null && loggedByName.isNotEmpty)
            'logged_by_name': loggedByName,
          'logged_at': DateTime.now().toIso8601String(),
          'notify_family': true,
        },
        includeIdempotency: true,
        isArabic: isArabic,
      );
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

  /// `PATCH /api/reminders/:reminderId/refill`
  Future<Result<bool>> refillReminderStockRemote({
    required String reminderId,
    required int remainingPills,
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      final result = await patchJson(
        '$apiBaseUrl/api/reminders/$reminderId/refill',
        {'remaining_pills': remainingPills},
        includeIdempotency: true,
        isArabic: isArabic,
      );
      return result.fold(
        onSuccess: (_) => const Success(true),
        onFailure: (f) => Failure(f),
      );
    }
    return const Success(true);
  }

  /// Printed Medicine Box OCR (`POST /api/reminders/scan-box`, RAM-only).
  Future<Result<MedicineBoxScanResult>> scanMedicineBox({
    required List<int> bytes,
    required String filename,
    String mimeType = 'image/jpeg',
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      Future<http.StreamedResponse> sendMultipart() async {
        final uri = Uri.parse('$apiBaseUrl/api/reminders/scan-box');
        final request = http.MultipartRequest('POST', uri);
        request.headers.addAll(
          _buildHeaders(isArabic: isArabic, isJson: false),
        );
        request.files.add(
          http.MultipartFile.fromBytes(
            'image',
            bytes,
            filename: filename,
            contentType: MediaType.parse(mimeType),
          ),
        );
        return _client.send(request).timeout(const Duration(seconds: 15));
      }

      try {
        var streamed = await sendMultipart();
        if (streamed.statusCode == 401) {
          final refreshed = await _attemptTokenRefresh(isArabic: isArabic);
          if (refreshed) {
            streamed = await sendMultipart();
          }
        }
        final body = await streamed.stream.bytesToString();
        if (streamed.statusCode >= 200 && streamed.statusCode < 300) {
          final decoded = jsonDecode(body);
          if (decoded is Map<String, dynamic>) {
            return Success(MedicineBoxScanResult.fromJson(decoded));
          }
          return const Failure(
            ServerFailure('Unexpected non-object OCR response'),
          );
        }
        final envelope = _extractEnvelope(body, isArabic: isArabic);
        return Failure(
          ServerFailure(
            envelope.message ?? 'HTTP ${streamed.statusCode}',
            statusCode: streamed.statusCode,
            code: envelope.code,
          ),
        );
      } on TimeoutException catch (e) {
        return Failure(NetworkFailure('Medicine scan timed out', cause: e));
      } catch (e) {
        return Failure(NetworkFailure('Medicine scan failed', cause: e));
      }
    }

    await Future<void>.delayed(const Duration(milliseconds: 260));
    return const Success(
      MedicineBoxScanResult(
        detected: true,
        nameAr: 'جلوكوفاج',
        nameEn: 'Glucophage',
        strength: '500 mg',
        form: 'tablet',
        pillsPerBox: 30,
        confidence: 'high',
      ),
    );
  }

  // =========================================================================
  // 4.2 Medical Card, Home Address, Locations & Way Home (§4.2)
  // =========================================================================

  /// `GET /api/elders/:elderId/medical-card`
  Future<Result<Map<String, dynamic>>> fetchMedicalCard(
    String elderId, {
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      return getJson(
        '$apiBaseUrl/api/elders/$elderId/medical-card',
        isArabic: isArabic,
      );
    }
    return const Success(<String, dynamic>{});
  }

  /// `PUT /api/elders/:elderId/medical-card`
  /// Note: PR #5 currently returns `503` stub; handled gracefully without crashing.
  Future<Result<Map<String, dynamic>>> updateMedicalCardRemote({
    required String elderId,
    required Map<String, dynamic> payload,
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      return putJson(
        '$apiBaseUrl/api/elders/$elderId/medical-card',
        payload,
        isArabic: isArabic,
      );
    }
    return Success(payload);
  }

  /// `GET /api/elders/:elderId/home-address`
  Future<Result<Map<String, dynamic>>> fetchHomeAddress(
    String elderId, {
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      return getJson(
        '$apiBaseUrl/api/elders/$elderId/home-address',
        isArabic: isArabic,
      );
    }
    return const Success(<String, dynamic>{});
  }

  /// `PUT /api/elders/:elderId/home-address`
  Future<Result<bool>> updateHomeAddressRemote({
    required String elderId,
    required String homeAddress,
    required double lat,
    required double lng,
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      final res = await putJson(
        '$apiBaseUrl/api/elders/$elderId/home-address',
        {
          'elder_id': elderId,
          'home_address': homeAddress,
          'home_latitude': lat,
          'home_longitude': lng,
        },
        isArabic: isArabic,
      );
      return res.fold(
        onSuccess: (_) => const Success(true),
        onFailure: (f) => Failure(f),
      );
    }
    return const Success(true);
  }

  /// `POST /api/locations/log`
  Future<Result<bool>> logForegroundLocation({
    required String elderId,
    required double lat,
    required double lng,
    required String purpose, // hosp | home | sos | way_home | nearby | safe_zone
    String? address,
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      final res = await postJson(
        '$apiBaseUrl/api/locations/log',
        {
          'elder_id': elderId,
          'lat': lat,
          'lng': lng,
          'latitude': lat,
          'longitude': lng,
          'purpose': purpose,
          if (address != null && address.isNotEmpty) 'address': address,
          'recorded_at': DateTime.now().toIso8601String(),
        },
        includeIdempotency: true,
        isArabic: isArabic,
      );
      return res.fold(
        onSuccess: (_) => const Success(true),
        onFailure: (f) => Failure(f),
      );
    }
    return const Success(true);
  }

  /// `GET /api/way-home/route?origin_lat=&origin_lng=&dest_lat=&dest_lng=&mode=`
  Future<Result<Map<String, dynamic>>> fetchWayHomeRoute({
    required double originLat,
    required double originLng,
    required double destLat,
    required double destLng,
    String mode = 'walking',
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      final uri = Uri.parse('$apiBaseUrl/api/way-home/route').replace(
        queryParameters: {
          'origin_lat': originLat.toString(),
          'origin_lng': originLng.toString(),
          'dest_lat': destLat.toString(),
          'dest_lng': destLng.toString(),
          'mode': mode,
        },
      );
      return getJson(uri.toString(), isArabic: isArabic);
    }
    return const Success(<String, dynamic>{});
  }

  // =========================================================================
  // 4.3 Private Saved Hospitals & Medical Visit Plans (§4.3)
  // =========================================================================

  /// `GET /api/hospitals/saved?user_id=&lat=&lng=&specialty=&q=`
  Future<Result<Map<String, dynamic>>> fetchSavedHospitals({
    required String elderId,
    double? lat,
    double? lng,
    String specialty = 'الكل',
    String? query,
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      final params = <String, String>{
        'user_id': elderId,
        if (lat != null) 'lat': lat.toString(),
        if (lng != null) 'lng': lng.toString(),
        if (specialty.isNotEmpty && specialty != 'الكل' && specialty != 'All')
          'specialty': specialty,
        if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
      };
      final uri = Uri.parse(
        '$apiBaseUrl/api/hospitals/saved',
      ).replace(queryParameters: params);
      return getJson(uri.toString(), isArabic: isArabic);
    }
    return const Success(<String, dynamic>{'saved_hospitals': <dynamic>[]});
  }

  /// Legacy alias preserved for callers.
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

  /// `POST /api/hospitals` — returns full JSON payload for `hospital_id` reconciliation.
  Future<Result<Map<String, dynamic>>> saveHospitalWithPayloadRemote(
    Map<String, dynamic> payload, {
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      return postJson(
        '$apiBaseUrl/api/hospitals',
        payload,
        includeIdempotency: true,
        isArabic: isArabic,
      );
    }
    return Success(payload);
  }

  /// Backwards-compatible wrapper for `POST /api/hospitals`.
  Future<Result<bool>> saveHospitalRemote(Map<String, dynamic> payload) async {
    final res = await saveHospitalWithPayloadRemote(payload);
    return res.fold(
      onSuccess: (_) => const Success(true),
      onFailure: (f) => Failure(f),
    );
  }

  /// `PUT /api/hospitals/:hospitalId`
  Future<Result<bool>> updateHospitalRemote(
    String hospitalId,
    Map<String, dynamic> payload, {
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      final res = await putJson(
        '$apiBaseUrl/api/hospitals/$hospitalId',
        payload,
        isArabic: isArabic,
      );
      return res.fold(
        onSuccess: (_) => const Success(true),
        onFailure: (f) => Failure(f),
      );
    }
    return const Success(true);
  }

  /// `DELETE /api/hospitals/:hospitalId`
  Future<Result<bool>> deleteHospitalRemote(
    String hospitalId, {
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      final res = await deleteJson(
        '$apiBaseUrl/api/hospitals/$hospitalId',
        isArabic: isArabic,
      );
      return res.fold(
        onSuccess: (_) => const Success(true),
        onFailure: (f) => Failure(f),
      );
    }
    return const Success(true);
  }

  /// `GET /api/appointments?elder_id=` (returns `{upcoming, past}` or flat list)
  Future<Result<Map<String, dynamic>>> fetchAppointments({
    required String elderId,
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      final uri = Uri.parse(
        '$apiBaseUrl/api/appointments',
      ).replace(queryParameters: {'elder_id': elderId});
      return getJson(uri.toString(), isArabic: isArabic);
    }
    return const Success(<String, dynamic>{
      'upcoming': <dynamic>[],
      'past': <dynamic>[],
    });
  }

  /// `POST /api/appointments` — returns server payload for `appointment_id` reconciliation.
  Future<Result<Map<String, dynamic>>> createVisitPlanWithPayloadRemote(
    Map<String, dynamic> payload, {
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      return postJson(
        '$apiBaseUrl/api/appointments',
        payload,
        includeIdempotency: true,
        isArabic: isArabic,
      );
    }
    return Success(payload);
  }

  /// Backwards-compatible wrapper for `POST /api/appointments`.
  Future<Result<bool>> createVisitPlanRemote(
    Map<String, dynamic> payload,
  ) async {
    final res = await createVisitPlanWithPayloadRemote(payload);
    return res.fold(
      onSuccess: (_) => const Success(true),
      onFailure: (f) => Failure(f),
    );
  }

  /// `PATCH /api/appointments/:id`
  Future<Result<bool>> updateVisitPlanRemote(
    String appointmentId,
    Map<String, dynamic> payload, {
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      final result = await patchJson(
        '$apiBaseUrl/api/appointments/$appointmentId',
        payload,
        isArabic: isArabic,
      );
      return result.fold(
        onSuccess: (_) => const Success(true),
        onFailure: (f) => Failure(f),
      );
    }
    return const Success(true);
  }

  /// `PATCH /api/appointments/:id/cancel`
  Future<Result<bool>> cancelVisitPlanRemote(
    String appointmentId, {
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      final result = await patchJson(
        '$apiBaseUrl/api/appointments/$appointmentId/cancel',
        {'status': 'cancelled'},
        isArabic: isArabic,
      );
      return result.fold(
        onSuccess: (_) => const Success(true),
        onFailure: (f) => Failure(f),
      );
    }
    return const Success(true);
  }

  // =========================================================================
  // 4.4 Check-Ins, Weekly Reports, Notifications, Support & Broadcasts (§4.4)
  // =========================================================================

  /// Daily Check-in: `POST /api/checkins`
  Future<Result<bool>> submitDailyCheckIn({
    required String userId,
    required String mood,
    required bool tookMedicines,
    required bool drankWater,
    required bool movedToday,
    int? waterCups,
    int? walkingMinutes,
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      final result = await postJson(
        '$apiBaseUrl/api/checkins',
        {
          'user_id': userId,
          'elder_id': userId,
          'mood': mood,
          'took_medicines': tookMedicines,
          'drank_water': drankWater,
          'moved_today': movedToday,
          'water_cups': waterCups ?? (drankWater ? 6 : 0),
          'walking_minutes': walkingMinutes ?? (movedToday ? 15 : 0),
          'created_at': DateTime.now().toIso8601String(),
        },
        includeIdempotency: true,
        isArabic: isArabic,
      );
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

  /// `GET /api/elders/:elderId/weekly-report`
  Future<Result<Map<String, dynamic>>> fetchWeeklyReport(
    String elderId, {
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      return getJson(
        '$apiBaseUrl/api/elders/$elderId/weekly-report',
        isArabic: isArabic,
      );
    }
    return const Success(<String, dynamic>{});
  }

  /// `GET /api/elders/:elderId/weekly-report/pdf`
  Future<Result<List<int>>> fetchWeeklyReportPdf(
    String elderId, {
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      Future<http.Response> req() => _client
          .get(
            Uri.parse('$apiBaseUrl/api/elders/$elderId/weekly-report/pdf'),
            headers: _buildHeaders(
              isArabic: isArabic,
              isJson: false,
              accept: 'application/pdf',
            ),
          )
          .timeout(const Duration(seconds: 15));
      try {
        var response = await req();
        if (response.statusCode == 401) {
          final refreshed = await _attemptTokenRefresh(isArabic: isArabic);
          if (refreshed) response = await req();
        }
        if (response.statusCode >= 200 && response.statusCode < 300) {
          return Success(response.bodyBytes);
        }
        final env = _extractEnvelope(response.body, isArabic: isArabic);
        return Failure(
          ServerFailure(
            env.message ?? 'HTTP ${response.statusCode}',
            statusCode: response.statusCode,
            code: env.code,
          ),
        );
      } on TimeoutException catch (e) {
        return Failure(NetworkFailure('Weekly PDF timed out', cause: e));
      } catch (e) {
        return Failure(NetworkFailure('Weekly PDF failed', cause: e));
      }
    }
    return const Success(<int>[]);
  }

  /// `GET /api/notifications?elder_id=&category=all|meds|sos|daily`
  Future<Result<Map<String, dynamic>>> fetchNotifications({
    required String elderId,
    String category = 'all',
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      final uri = Uri.parse('$apiBaseUrl/api/notifications').replace(
        queryParameters: {'elder_id': elderId, 'category': category},
      );
      return getJson(uri.toString(), isArabic: isArabic);
    }
    return const Success(<String, dynamic>{'items': <dynamic>[]});
  }

  /// `PATCH /api/notifications/read-all`
  Future<Result<bool>> markAllNotificationsReadRemote({
    required String elderId,
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      final res = await patchJson(
        '$apiBaseUrl/api/notifications/read-all',
        {'elder_id': elderId},
        isArabic: isArabic,
      );
      return res.fold(
        onSuccess: (_) => const Success(true),
        onFailure: (f) => Failure(f),
      );
    }
    return const Success(true);
  }

  /// `POST /api/support-reports` (Table #20 `SupportReport`, zero Elder medical PII).
  Future<Result<Map<String, dynamic>>> submitSupportReport({
    required String category,
    required String description,
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      return postJson(
        '$apiBaseUrl/api/support-reports',
        {'category': category, 'description': description},
        isArabic: isArabic,
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 180));
    return Success({
      'report_id': 'RPT-${202 + _rng.nextInt(700)}',
      'category': category,
      'description': description,
      'status': 'pending',
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  /// `GET /api/broadcasts/active` (Table #21 `PlatformBroadcast`).
  Future<Result<Map<String, dynamic>>> fetchActiveBroadcasts({
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      return getJson('$apiBaseUrl/api/broadcasts/active', isArabic: isArabic);
    }
    return const Success(<String, dynamic>{'broadcasts': <dynamic>[]});
  }

  // =========================================================================
  // 5. AI Voice Bridge, Voice Settings & Device Push Tokens (§5)
  // =========================================================================

  /// `POST /api/voice/interact` (JSON text transcript).
  Future<Result<AiVoiceApiResponse>> processVoiceInteraction({
    required String userId,
    required String spokenText,
    required String voicePersona,
    required double speechRate,
    String? primaryContactName,
    String? choiceId,
    String? sessionId,
    Map<String, dynamic>? elderContext,
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      final result = await postJson(
        '$apiBaseUrl/api/voice/interact',
        {
          'request_id': newUuidV4(),
          'user_id': userId,
          if (sessionId != null) 'session_id': sessionId,
          'transcript': spokenText,
          'language': isArabic ? 'ar' : 'en',
          'voice_persona': voicePersona,
          'speech_speed': speechRate,
          'speech_rate': speechRate,
          if (choiceId != null) 'choice_id': choiceId,
          if (elderContext != null) 'elder_context': elderContext,
        },
        includeIdempotency: true,
        isArabic: isArabic,
      );
      if (result is Success<Map<String, dynamic>>) {
        return Success(
          AiVoiceApiResponse.fromJson(result.data, fromLiveServer: true),
        );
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

    return _offlineDeterministicVoiceFallback(
      spokenText: spokenText,
      primaryContactName: primaryContactName,
      isArabic: isArabic,
    );
  }

  /// `POST /api/voice/interact` (multipart `audio_file` WAV PCM16 16kHz mono + `meta` JSON).
  Future<Result<AiVoiceApiResponse>> processVoiceAudioInteraction({
    required List<int> wavBytes,
    required String userId,
    required String voicePersona,
    required double speechRate,
    String? sessionId,
    Map<String, dynamic>? elderContext,
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      final idemKey = newUuidV4();
      final metaJson = jsonEncode({
        'request_id': newUuidV4(),
        'user_id': userId,
        if (sessionId != null) 'session_id': sessionId,
        'language': isArabic ? 'ar' : 'en',
        'voice_persona': voicePersona,
        'speech_speed': speechRate,
        'speech_rate': speechRate,
        if (elderContext != null) 'elder_context': elderContext,
      });

      Future<http.StreamedResponse> sendAudio() async {
        final uri = Uri.parse('$apiBaseUrl/api/voice/interact');
        final request = http.MultipartRequest('POST', uri);
        request.headers.addAll(
          _buildHeaders(
            idempotencyKey: idemKey,
            isArabic: isArabic,
            isJson: false,
          ),
        );
        request.fields['meta'] = metaJson;
        request.files.add(
          http.MultipartFile.fromBytes(
            'audio_file',
            wavBytes,
            filename: 'voice_input.wav',
            contentType: MediaType('audio', 'wav'),
          ),
        );
        return _client.send(request).timeout(const Duration(seconds: 12));
      }

      try {
        var streamed = await sendAudio();
        if (streamed.statusCode == 401) {
          final refreshed = await _attemptTokenRefresh(isArabic: isArabic);
          if (refreshed) streamed = await sendAudio();
        }
        final body = await streamed.stream.bytesToString();
        if (streamed.statusCode >= 200 && streamed.statusCode < 300) {
          final decoded = jsonDecode(body);
          if (decoded is Map<String, dynamic>) {
            return Success(
              AiVoiceApiResponse.fromJson(decoded, fromLiveServer: true),
            );
          }
          return const Failure(
            ServerFailure('Unexpected non-object voice audio response'),
          );
        }
        final env = _extractEnvelope(body, isArabic: isArabic);
        return Failure(
          ServerFailure(
            env.message ?? 'HTTP ${streamed.statusCode}',
            statusCode: streamed.statusCode,
            code: env.code,
          ),
        );
      } on TimeoutException catch (e) {
        return Failure(NetworkFailure('Voice audio timed out', cause: e));
      } catch (e) {
        return Failure(NetworkFailure('Voice audio upload failed', cause: e));
      }
    }

    return _offlineDeterministicVoiceFallback(
      spokenText: isArabic
          ? 'أخذت حبة السكر الآن'
          : 'I took my diabetes pill now',
      isArabic: isArabic,
    );
  }

  /// `POST /api/voice/tts` -> `audio/wav` bytes (`Accept: audio/wav`).
  Future<Result<List<int>>> synthesizeVoiceTts({
    required String text,
    String lang = 'ar',
    String voicePersona = 'warm',
    double speechRate = 1.0,
  }) async {
    if (isLiveConfigured) {
      Future<http.Response> req() => _client
          .post(
            Uri.parse('$apiBaseUrl/api/voice/tts'),
            headers: _buildHeaders(
              isArabic: lang == 'ar',
              accept: 'audio/wav',
            ),
            body: jsonEncode({
              'text': text,
              'lang': lang,
              'voice_persona': voicePersona,
              'persona': voicePersona,
              'speech_speed': speechRate,
              'speech_rate': speechRate,
            }),
          )
          .timeout(const Duration(seconds: 20));
      try {
        var response = await req();
        if (response.statusCode == 401) {
          final refreshed = await _attemptTokenRefresh(isArabic: lang == 'ar');
          if (refreshed) response = await req();
        }
        if (response.statusCode >= 200 && response.statusCode < 300) {
          return Success(response.bodyBytes);
        }
        final env = _extractEnvelope(response.body, isArabic: lang == 'ar');
        return Failure(
          ServerFailure(
            env.message ?? 'HTTP ${response.statusCode}',
            statusCode: response.statusCode,
            code: env.code,
          ),
        );
      } on TimeoutException catch (e) {
        return Failure(NetworkFailure('TTS timed out', cause: e));
      } catch (e) {
        return Failure(NetworkFailure('TTS failed', cause: e));
      }
    }
    return const Success(<int>[]);
  }

  /// `GET /api/me/voice-settings`
  Future<Result<Map<String, dynamic>>> fetchVoiceSettingsRemote({
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      return getJson('$apiBaseUrl/api/me/voice-settings', isArabic: isArabic);
    }
    return const Success(<String, dynamic>{});
  }

  /// `PUT /api/me/voice-settings` (`voice_persona` & `speech_speed`)
  Future<Result<bool>> updateVoiceSettingsRemote({
    required String voicePersona,
    required double speechRate,
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      final res = await putJson(
        '$apiBaseUrl/api/me/voice-settings',
        {
          'voice_persona': voicePersona,
          'speech_speed': speechRate,
          'persona': voicePersona,
          'speech_rate': speechRate,
        },
        isArabic: isArabic,
      );
      return res.fold(
        onSuccess: (_) => const Success(true),
        onFailure: (f) => Failure(f),
      );
    }
    return const Success(true);
  }

  /// `POST /api/devices` — returns registered `device_id` (if returned by server).
  Future<Result<String?>> registerDeviceToken({
    required String token,
    required String platform,
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      final res = await postJson(
        '$apiBaseUrl/api/devices',
        {'token': token, 'platform': platform},
        isArabic: isArabic,
      );
      return res.fold(
        onSuccess: (json) {
          final id = (json['device_id'] ?? json['id'])?.toString();
          return Success(id);
        },
        onFailure: (f) => Failure(f),
      );
    }
    return const Success(null);
  }

  /// `DELETE /api/devices/:deviceId`
  Future<Result<bool>> unregisterDeviceToken(
    String deviceId, {
    bool isArabic = true,
  }) async {
    if (isLiveConfigured) {
      final res = await deleteJson(
        '$apiBaseUrl/api/devices/$deviceId',
        isArabic: isArabic,
      );
      return res.fold(
        onSuccess: (_) => const Success(true),
        onFailure: (f) => Failure(f),
      );
    }
    return const Success(true);
  }

  /// Local Red-Flag emergency keyword detector used both offline and as a
  /// safety fallback when `POST /api/voice/interact` returns `503 AI_UNAVAILABLE`.
  static bool containsEmergencyKeyword(String spokenText) {
    final normalized = ArabicDigits.normalizeArabicSearch(spokenText);
    return normalized.contains('طوارئ') ||
        normalized.contains('صدري') ||
        normalized.contains('ضيق تنفس') ||
        normalized.contains('مش قادر اتنفس') ||
        normalized.contains('مش قادر اخد نفسي') ||
        normalized.contains('اسعاف') ||
        normalized.contains('اغم') ||
        normalized.contains('وقعت') ||
        normalized.contains('تعبان جدا') ||
        normalized.contains('الحقوني') ||
        normalized.contains('emergency') ||
        normalized.contains('chest pain') ||
        normalized.contains('breathless') ||
        normalized.contains('ambulance');
  }

  Future<Result<AiVoiceApiResponse>> _offlineDeterministicVoiceFallback({
    required String spokenText,
    String? primaryContactName,
    bool isArabic = true,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 280));
    final normalized = ArabicDigits.normalizeArabicSearch(spokenText);
    final contactName = primaryContactName ?? (isArabic ? 'فاطمة' : 'Fatima');

    // 1. Red-Flag Emergency Gate (< 800ms SLA)
    if (containsEmergencyKeyword(spokenText)) {
      return Success(
        AiVoiceApiResponse(
          transcript: spokenText,
          intent: 'EMERGENCY',
          urgency: 'high',
          entities: const {'urgency': 'high'},
          clientAction: const {'type': 'OPEN_EMERGENCY'},
          emergencyEvent: {
            'severity': 'critical',
            'reason': const ['red_flag_detected'],
            'source': 'voice',
            'detected_at': DateTime.now().toIso8601String(),
          },
          responseText: isArabic
              ? 'سلامتك يا حاجة نادية! سأفتح شاشة مساعدة الطوارئ فوراً وأشارك موقعك مع عائلتك.'
              : 'Opening Emergency Help immediately and alerting your family.',
        ),
      );
    }

    // 1.5 Soft Distress (`EMERGENCY_CHECK` -> `ASK_IF_HELP_NEEDED`)
    if (normalized.contains('تعب شويه') ||
        normalized.contains('مش مرتاح') ||
        normalized.contains('تعبان') ||
        normalized.contains('not feeling well')) {
      return Success(
        AiVoiceApiResponse(
          transcript: spokenText,
          intent: 'GENERAL_QUESTION',
          status: 'needs_confirmation',
          urgency: 'medium',
          entities: const {'soft_distress': true},
          clientAction: const {'type': 'ASK_IF_HELP_NEEDED'},
          choices: [
            VoiceChoice(
              id: 'help_yes',
              label: isArabic ? 'نعم، أحتاج مساعدة' : 'Yes, I need help',
            ),
            VoiceChoice(
              id: 'help_no',
              label: isArabic ? 'لا، أنا بخير' : 'No, I am fine',
            ),
          ],
          responseText: isArabic
              ? 'ألف سلامة عليك يا حاجة نادية! هل تحتاجين إلى فتح مساعدة الطوارئ أو الاتصال بفاطمة؟'
              : 'Are you okay, Nadia? Would you like me to call Fatima or open Emergency Help?',
        ),
      );
    }

    // 1.8 Clinical Safety Refusal (`OS-1`: never adjust dosages or prescribe drugs)
    if (normalized.contains('ازود') ||
        normalized.contains('اضاعف') ||
        normalized.contains('اغير الجرعه') ||
        normalized.contains('جرعه زياده') ||
        normalized.contains('double') ||
        normalized.contains('increase dose')) {
      return Success(
        AiVoiceApiResponse(
          transcript: spokenText,
          intent: 'GENERAL_QUESTION',
          entities: const {'safety_refusal': true},
          clientAction: const {'type': 'NONE'},
          responseText: isArabic
              ? 'لا يمكنني تعديل أو زيادة جرعات الأدوية حفاظاً على سلامتك. يرجى التواصل مع طبيبك المعالج د. كريم منصور أو عائلتك ($contactName) قبل أي تغيير.'
              : 'For your safety, I cannot adjust medication dosages. Please contact Dr. Karim Mansour or $contactName before changing any dose.',
        ),
      );
    }

    // 2. Non-Pharmacological Symptom Guidance (`SYMPTOM_GUIDANCE` — Voice Chat Only)
    if (normalized.contains('صداع') ||
        normalized.contains('دوخه') ||
        normalized.contains('حموضه') ||
        normalized.contains('معدت') ||
        normalized.contains('بطني') ||
        normalized.contains('كحه') ||
        normalized.contains('سعال') ||
        normalized.contains('ارهاق') ||
        normalized.contains('مفاصل') ||
        normalized.contains('ركبتي') ||
        normalized.contains('headache') ||
        normalized.contains('dizziness') ||
        normalized.contains('acidity') ||
        normalized.contains('stomach') ||
        normalized.contains('cough') ||
        normalized.contains('fatigue')) {
      final isStomach =
          normalized.contains('حموضه') ||
          normalized.contains('معدت') ||
          normalized.contains('بطني') ||
          normalized.contains('acidity') ||
          normalized.contains('stomach');
      final guidance = SymptomGuidancePayload(
        redFlagDetected: false,
        severityLevel:
            normalized.contains('دوخه') || normalized.contains('dizziness')
            ? 'moderate'
            : 'mild',
        precautionsAr: isStomach
            ? const [
                'اجلس بوضع معتدل وتجنب الاستلقاء مباشرة بعد الطعام.',
                'اشرب رشفات صغيرة من الماء الفاتر وتجنب الأطعمة الدسمة والحارة.',
                'ارتدِ ملابس مريحة وتجنب الضغط على البطن.',
                'تواصل مع عائلتك أو طبيبك (د. كريم منصور) إذا استمر الانزعاج.',
              ]
            : const [
                'اجلس في مكان هادئ وبارد وأغمض عينيك 15 دقيقة.',
                'اشرب كوب ماء ببطء وتجنب الوقوف المفاجئ.',
                'قس الضغط أو السكر إن أمكن وتابع تحسّن الأعراض.',
              ],
        precautionsEn: isStomach
            ? const [
                'Sit upright and avoid lying down right after eating.',
                'Take small sips of water and avoid heavy or spicy foods.',
                'Wear comfortable clothing around your abdomen.',
                'Contact your family or Dr. Karim Mansour if discomfort persists.',
              ]
            : const [
                'Rest in a quiet, softly lit room for 15 minutes.',
                'Drink a glass of water slowly and avoid standing up suddenly.',
                'Check blood pressure or sugar if available and monitor how you feel.',
              ],
        disclaimerAr:
            'تنبيه: إرشادات راحة عامة فقط وليست تشخيصاً طبياً أو بديلاً عن الطبيب.',
        disclaimerEn:
            'Note: General comfort precautions only, not a medical diagnosis or replacement for a doctor.',
        citations: const [
          VoiceCitation(
            title: 'Self-Care & Non-Pharmacological Precautions',
            url: 'https://medlineplus.gov',
            source: 'MedlinePlus · NIH',
          ),
        ],
      );

      return Success(
        AiVoiceApiResponse(
          transcript: spokenText,
          intent: 'SYMPTOM_GUIDANCE',
          entities: {
            'symptoms': isStomach
                ? const ['acidity', 'stomach_pain']
                : const ['headache', 'dizziness'],
            'severity_level': guidance.severityLevel,
            'red_flag_detected': false,
          },
          clientAction: const {'type': 'SHOW_SYMPTOM_GUIDANCE'},
          symptomGuidance: guidance,
          citations: guidance.citations,
          responseText: isArabic
              ? 'سلامتك يا حاجة نادية! إليك إرشادات راحة منزلية آمنة وغير دوائية:'
              : 'Take care, Nadia! Here are safe non-pharmacological comfort steps:',
        ),
      );
    }

    // 3. CREATE_REMINDER intent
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
            'time_24h': '17:00',
            'time_label': isArabic ? '5:00 م' : '5:00 PM',
          },
          clientAction: {
            'type': 'CREATE_REMINDER',
            'medication': extractedMed,
            'time_24h': '17:00',
          },
          medicationName: extractedMed,
          nextDoseTime: isArabic ? '5:00 م' : '5:00 PM',
          responseText: isArabic
              ? 'تمت إضافة تذكير «$extractedMed» الساعة 5:00 م إلى جدولك.'
              : 'Added reminder "$extractedMed" at 5:00 PM to your daily schedule.',
        ),
      );
    }

    // 4. CHECK_REMINDERS intent
    if (normalized.contains('ما هي ادويتي') ||
        normalized.contains('ادويتي القادمه') ||
        normalized.contains('موعد دوائي') ||
        normalized.contains('متي دوائي القادم') ||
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
          clientAction: const {'type': 'NONE'},
          responseText: isArabic
              ? 'أعرض لك مواعيد أدويتك المتبقية لهذا اليوم.'
              : 'Here are your remaining scheduled medications for today.',
        ),
      );
    }

    // 5. CHECK_APPOINTMENTS intent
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
          clientAction: const {'type': 'SHOW_APPOINTMENTS'},
          responseText: isArabic
              ? 'إليك تفاصيل زيارتك الطبية القادمة المسجّلة من العائلة.'
              : 'Here are the details of your upcoming family-recorded medical visit.',
        ),
      );
    }

    // 6. LOG_DOSE intent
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
      if (extractedMed == null &&
          (normalized == 'اخذت حبه' ||
              normalized == 'اخذت الدواء' ||
              normalized == 'نعم اخذته')) {
        return Success(
          AiVoiceApiResponse(
            transcript: spokenText,
            intent: 'LOG_DOSE',
            status: 'needs_info',
            entities: const {},
            choices: [
              VoiceChoice(
                id: 'rem_metformin_noon',
                label: isArabic
                    ? 'نعم، سجّل جرعة ميتفورمين (حبة السكر)'
                    : 'Log Metformin (Diabetes pill)',
              ),
              VoiceChoice(
                id: 'rem_metformin_evening',
                label: isArabic
                    ? 'سجّل ميتفورمين المساء'
                    : 'Log Evening Metformin',
              ),
            ],
            responseText: isArabic
                ? 'هل تقصد تسجيل جرعة دواء السكر (ميتفورمين)؟ اختر الإجراء المناسب بضغطة واحدة:'
                : 'Did you mean to log your diabetes medication (Metformin)? Tap one option:',
          ),
        );
      }

      final displayMed = extractedMed ?? (isArabic ? 'ميتفورمين' : 'Metformin');
      return Success(
        AiVoiceApiResponse(
          transcript: spokenText,
          intent: 'LOG_DOSE',
          entities: {
            if (extractedMed != null) 'medication': extractedMed,
            'time': DateTime.now().toIso8601String(),
          },
          clientAction: {
            'type': 'LOG_DOSE',
            if (extractedMed != null) 'medication': extractedMed,
          },
          responseText: isArabic
              ? 'رائع يا حاجة نادية! سُجّلت جرعة $displayMed. جرعتك القادمة الساعة 7:00 م.'
              : 'Great, Nadia! Logged your $displayMed dose. Next scheduled dose at 7:00 PM.',
          doseLogged: true,
          medicationName: extractedMed,
          nextDoseTime: isArabic ? '7:00 م' : '7:00 PM',
        ),
      );
    }

    // 7. FIND_HOSPITAL intent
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
          clientAction: {'type': 'SHOW_HOSPITALS', 'specialty': specialty},
          responseText: isArabic
              ? 'إليك أقرب المستشفيات المسجّلة لك. أقربها مستشفى العجمي النموذجي على بُعد 1.1 كم (4 دقائق بالسيارة).'
              : 'Here are your saved hospitals. Closest is Al-Agami Model Hospital, 1.1 km away (4 min drive).',
          specialtyFilter: specialty,
        ),
      );
    }

    // 8. WAY_HOME intent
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
          clientAction: const {'type': 'OPEN_WAY_HOME'},
          responseText: isArabic
              ? 'لا تقلقي يا حاجة نادية، أنتِ على بُعد 600 متر (8 دقائق مشياً) من المنزل. سأفتح خريطة العودة الآن.'
              : 'Do not worry Nadia, you are 600 m (8 min walk) from home. Opening Way Home guidance now.',
        ),
      );
    }

    // 9. CALL_FAMILY intent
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

    // 10. GENERAL_QUESTION intent
    return Success(
      AiVoiceApiResponse(
        transcript: spokenText,
        intent: 'GENERAL_QUESTION',
        entities: const {},
        clientAction: const {'type': 'NONE'},
        responseText: isArabic
            ? 'أنا معك يا حاجة نادية. يمكنك أن تطلبي مني تسجيل دوائك، أو استعراض مواعيدك، أو إرشادات الراحة للأعراض البسيطة، أو الاتصال بعائلتك.'
            : 'I am right here with you, Nadia. Ask me to log a medicine, check appointments, give safe comfort tips, or call your family.',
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

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
