import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_failure.dart';
import '../../../../core/network/rafiq_api_client.dart';
import '../../../../core/realtime/socket_event_models.dart';
import '../../../../core/services/location_service.dart';
import '../../../family/data/repositories/family_repository_impl.dart';
import '../../../family/domain/entities/emergency_contact_entity.dart';
import '../../../family/domain/repositories/family_repository.dart';
import '../../data/repositories/emergency_repository_impl.dart';
import '../../domain/entities/emergency_alert_record.dart';
import '../../domain/repositories/emergency_repository.dart';

enum ContactCallStatus { notCalledYet, calling, noAnswer, responded }

sealed class EmergencyEvent extends Equatable {
  const EmergencyEvent();

  @override
  List<Object?> get props => [];
}

class EmergencySessionStarted extends EmergencyEvent {
  const EmergencySessionStarted({
    this.elderId = 'elder_nadia',
    this.elderName = 'الحجة نادية سعيد',
    this.address = 'العجمي (البيطاش)، الإسكندرية',
    this.source = 'button',
    this.aiEvent,
    this.locationConsentEnabled = true,
  });

  final String elderId;
  final String elderName;
  final String address;
  final String source;
  final Map<String, dynamic>? aiEvent;
  final bool locationConsentEnabled;

  @override
  List<Object?> get props => [
    elderId,
    elderName,
    address,
    source,
    aiEvent,
    locationConsentEnabled,
  ];
}

class _EmergencyCountdownTicked extends EmergencyEvent {
  const _EmergencyCountdownTicked(this.sessionToken);
  final int sessionToken;

  @override
  List<Object?> get props => [sessionToken];
}

class EmergencyDispatchedImmediately extends EmergencyEvent {
  const EmergencyDispatchedImmediately();
}

class EmergencyEscalatedToNextContact extends EmergencyEvent {
  const EmergencyEscalatedToNextContact();
}

class EmergencyEscalationRestarted extends EmergencyEvent {
  const EmergencyEscalationRestarted();
}

class EmergencyContactConnected extends EmergencyEvent {
  const EmergencyContactConnected({
    required this.contactName,
    required this.index,
  });

  final String contactName;
  final int index;

  @override
  List<Object?> get props => [contactName, index];
}

class EmergencyCancelled extends EmergencyEvent {
  const EmergencyCancelled();
}

class _EmergencyContactsUpdated extends EmergencyEvent {
  const _EmergencyContactsUpdated(this.contacts);
  final List<EmergencyContactEntity> contacts;

  @override
  List<Object?> get props => [contacts];
}

class _EmergencyAlertsSynced extends EmergencyEvent {
  const _EmergencyAlertsSynced(this.alerts);
  final List<EmergencyAlertRecord> alerts;

  @override
  List<Object?> get props => [alerts];
}

class _EmergencyLifecycleReceived extends EmergencyEvent {
  const _EmergencyLifecycleReceived(this.lifecycle);
  final EmergencyLifecycleEvent lifecycle;

  @override
  List<Object?> get props => [lifecycle];
}

class EmergencyState extends Equatable {
  const EmergencyState({
    this.countdownSeconds = defaultCancelCountdownSeconds,
    this.isDispatched = false,
    this.isCancelled = false,
    this.wasDispatchedBeforeCancel = false,
    this.eventId,
    this.elderId = 'elder_nadia',
    this.elderName = 'الحجة نادية سعيد',
    this.sharedAddress = 'العجمي (البيطاش)، الإسكندرية',
    this.source = 'button',
    this.aiEvent,
    this.activePriorityIndex = 0,
    this.allContactsExhausted = false,
    this.connectedContactName,
    this.emergencyContacts = const [],
    this.errorMessage,
  });

  /// Locked decision #2: 15-second Elder cancel countdown window (while backend
  /// BullMQ escalation between priority contacts is 12 seconds).
  static const int defaultCancelCountdownSeconds = 15;

  final int countdownSeconds;
  final bool isDispatched;
  final bool isCancelled;
  final bool wasDispatchedBeforeCancel;
  final String? eventId;
  final String elderId;
  final String elderName;
  final String sharedAddress;
  final String source;
  final Map<String, dynamic>? aiEvent;
  final int activePriorityIndex;
  final bool allContactsExhausted;
  final String? connectedContactName;
  final List<EmergencyContactEntity> emergencyContacts;
  final String? errorMessage;

  bool get hasResponder =>
      connectedContactName != null && connectedContactName!.isNotEmpty;

  EmergencyContactEntity? get primaryContact =>
      emergencyContacts.isNotEmpty ? emergencyContacts.first : null;

  ContactCallStatus statusForIndex(int index) {
    if (hasResponder) {
      if (index == activePriorityIndex) return ContactCallStatus.responded;
      return index < activePriorityIndex
          ? ContactCallStatus.noAnswer
          : ContactCallStatus.notCalledYet;
    }
    if (allContactsExhausted) {
      return ContactCallStatus.noAnswer;
    }
    if (index < activePriorityIndex) return ContactCallStatus.noAnswer;
    if (index == activePriorityIndex) return ContactCallStatus.calling;
    return ContactCallStatus.notCalledYet;
  }

  EmergencyState copyWith({
    int? countdownSeconds,
    bool? isDispatched,
    bool? isCancelled,
    bool? wasDispatchedBeforeCancel,
    String? eventId,
    bool clearEventId = false,
    String? elderId,
    String? elderName,
    String? sharedAddress,
    String? source,
    Map<String, dynamic>? aiEvent,
    bool clearAiEvent = false,
    int? activePriorityIndex,
    bool? allContactsExhausted,
    String? connectedContactName,
    bool clearConnectedContact = false,
    List<EmergencyContactEntity>? emergencyContacts,
    String? errorMessage,
    bool clearError = false,
  }) {
    return EmergencyState(
      countdownSeconds: countdownSeconds ?? this.countdownSeconds,
      isDispatched: isDispatched ?? this.isDispatched,
      isCancelled: isCancelled ?? this.isCancelled,
      wasDispatchedBeforeCancel:
          wasDispatchedBeforeCancel ?? this.wasDispatchedBeforeCancel,
      eventId: clearEventId ? null : (eventId ?? this.eventId),
      elderId: elderId ?? this.elderId,
      elderName: elderName ?? this.elderName,
      sharedAddress: sharedAddress ?? this.sharedAddress,
      source: source ?? this.source,
      aiEvent: clearAiEvent ? null : (aiEvent ?? this.aiEvent),
      activePriorityIndex: activePriorityIndex ?? this.activePriorityIndex,
      allContactsExhausted: allContactsExhausted ?? this.allContactsExhausted,
      connectedContactName: clearConnectedContact
          ? null
          : (connectedContactName ?? this.connectedContactName),
      emergencyContacts: emergencyContacts ?? this.emergencyContacts,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
    countdownSeconds,
    isDispatched,
    isCancelled,
    wasDispatchedBeforeCancel,
    eventId,
    elderId,
    elderName,
    sharedAddress,
    source,
    aiEvent,
    activePriorityIndex,
    allContactsExhausted,
    connectedContactName,
    emergencyContacts,
    errorMessage,
  ];
}

/// Race-condition-free Event-Driven SOS State Machine (`Bloc`) for Sequence Diagram 3.
class EmergencyBloc extends Bloc<EmergencyEvent, EmergencyState> {
  EmergencyBloc({
    EmergencyRepository? repository,
    FamilyRepository? familyRepository,
    LocationService? locationService,
    RafiqApiClient? apiClient,
  }) : _repository = repository ?? EmergencyRepositoryImpl(),
       _ownsRepository = repository == null,
       _familyRepository = familyRepository ?? FamilyRepositoryImpl(),
       _ownsFamilyRepository = familyRepository == null,
       _locationService = locationService,
       _apiClient = apiClient,
       super(
         EmergencyState(
           emergencyContacts: _filterEmergencyContacts(
             (familyRepository ?? FamilyRepositoryImpl()).currentContacts,
           ),
         ),
       ) {
    on<EmergencySessionStarted>(_onSessionStarted);
    on<_EmergencyCountdownTicked>(_onCountdownTicked);
    on<EmergencyDispatchedImmediately>(
      _onDispatchedImmediately,
      transformer: droppable(),
    );
    on<EmergencyEscalatedToNextContact>(_onEscalated);
    on<EmergencyEscalationRestarted>(
      _onEscalationRestarted,
      transformer: droppable(),
    );
    on<EmergencyContactConnected>(_onContactConnected);
    on<EmergencyCancelled>(_onCancelled);
    on<_EmergencyContactsUpdated>(_onContactsUpdated);
    on<_EmergencyAlertsSynced>(_onAlertsSynced);
    on<_EmergencyLifecycleReceived>(_onLifecycleReceived);

    _contactsSub = _familyRepository.watchContacts().listen((contacts) {
      if (!isClosed) add(_EmergencyContactsUpdated(contacts));
    });
    _alertsSub = _repository.watchAlerts().listen((alerts) {
      if (!isClosed) add(_EmergencyAlertsSynced(alerts));
    });
    final repo = _repository;
    if (repo is EmergencyRepositoryImpl) {
      _lifecycleSub = repo.watchLifecycleEvents().listen((evt) {
        if (!isClosed) add(_EmergencyLifecycleReceived(evt));
      });
    }
  }

  final EmergencyRepository _repository;
  final bool _ownsRepository;
  final FamilyRepository _familyRepository;
  final bool _ownsFamilyRepository;
  final LocationService? _locationService;
  final RafiqApiClient? _apiClient;
  StreamSubscription<List<EmergencyContactEntity>>? _contactsSub;
  StreamSubscription<List<EmergencyAlertRecord>>? _alertsSub;
  StreamSubscription<EmergencyLifecycleEvent>? _lifecycleSub;
  Timer? _countdownTimer;
  int _sessionToken = 0;
  bool _locationConsentEnabled = true;

  static List<EmergencyContactEntity> _filterEmergencyContacts(
    List<EmergencyContactEntity> all,
  ) {
    return all.where((c) => c.isEmergencyContact).toList(growable: false);
  }

  void _startTimer(int token) {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!isClosed) {
        add(_EmergencyCountdownTicked(token));
      }
    });
  }

  Future<GeoPoint> _resolveSosCoordinates() async {
    final fallbackZone = _familyRepository.getSafeZone(state.elderId);
    final fallback = GeoPoint(fallbackZone.centerLat, fallbackZone.centerLng);
    final loc = _locationService;
    if (loc == null) return fallback;
    try {
      return await loc.getCurrentOrFallback(
        fallback: fallback,
        locationConsentEnabled: _locationConsentEnabled,
      );
    } catch (_) {
      return fallback;
    }
  }

  Future<Result<String>> _triggerOnRepository(GeoPoint coords) {
    final api = _apiClient;
    if (api != null && api.isLiveConfigured) {
      unawaited(
        api.logForegroundLocation(
          elderId: state.elderId,
          lat: coords.latitude,
          lng: coords.longitude,
          purpose: 'sos',
          address: state.sharedAddress,
        ),
      );
    }
    final repo = _repository;
    if (repo is EmergencyRepositoryImpl) {
      return repo.triggerEmergencyWithSource(
        elderId: state.elderId,
        elderName: state.elderName,
        lat: coords.latitude,
        lng: coords.longitude,
        address: state.sharedAddress,
        source: state.source,
        aiEvent: state.aiEvent,
      );
    }
    return repo.triggerEmergency(
      elderId: state.elderId,
      elderName: state.elderName,
      lat: coords.latitude,
      lng: coords.longitude,
      address: state.sharedAddress,
    );
  }

  void _onSessionStarted(
    EmergencySessionStarted event,
    Emitter<EmergencyState> emit,
  ) {
    _sessionToken++;
    final token = _sessionToken;
    _locationConsentEnabled = event.locationConsentEnabled;
    emit(
      EmergencyState(
        countdownSeconds: EmergencyState.defaultCancelCountdownSeconds,
        isDispatched: false,
        isCancelled: false,
        wasDispatchedBeforeCancel: false,
        elderId: event.elderId,
        elderName: event.elderName,
        sharedAddress: event.address,
        source: event.source,
        aiEvent: event.aiEvent,
        activePriorityIndex: 0,
        allContactsExhausted: false,
        emergencyContacts: _filterEmergencyContacts(
          _familyRepository.currentContacts,
        ),
      ),
    );
    _startTimer(token);
  }

  void _onCountdownTicked(
    _EmergencyCountdownTicked event,
    Emitter<EmergencyState> emit,
  ) {
    if (event.sessionToken != _sessionToken ||
        state.isDispatched ||
        state.isCancelled) {
      _countdownTimer?.cancel();
      return;
    }
    if (state.countdownSeconds > 1) {
      emit(state.copyWith(countdownSeconds: state.countdownSeconds - 1));
    } else {
      add(const EmergencyDispatchedImmediately());
    }
  }

  Future<void> _onDispatchedImmediately(
    EmergencyDispatchedImmediately event,
    Emitter<EmergencyState> emit,
  ) async {
    _countdownTimer?.cancel();
    if (state.isDispatched || state.isCancelled) return;

    final dispatchToken = _sessionToken;
    emit(
      state.copyWith(
        countdownSeconds: 0,
        isDispatched: true,
        isCancelled: false,
        activePriorityIndex: 0,
        allContactsExhausted: state.emergencyContacts.isEmpty,
        clearConnectedContact: true,
        clearError: true,
      ),
    );

    final coords = await _resolveSosCoordinates();
    if (dispatchToken != _sessionToken || state.isCancelled) return;

    final result = await _triggerOnRepository(coords);

    await result.fold(
      onSuccess: (eventId) async {
        // Critical race guard: if cancelled (or restarted) while HTTP was in flight,
        // cancel the orphaned server-side alert immediately!
        if (dispatchToken != _sessionToken || state.isCancelled) {
          await _repository.cancelEmergency(eventId: eventId);
          return;
        }
        if (!isClosed) {
          emit(state.copyWith(eventId: eventId, clearError: true));
        }
      },
      onFailure: (failure) async {
        if (!isClosed && dispatchToken == _sessionToken && !state.isCancelled) {
          emit(state.copyWith(errorMessage: failure.message));
        }
      },
    );
  }

  void _onEscalated(
    EmergencyEscalatedToNextContact event,
    Emitter<EmergencyState> emit,
  ) {
    if (state.hasResponder) return;
    final total = state.emergencyContacts.length;
    if (total <= 0 || state.activePriorityIndex + 1 >= total) {
      emit(
        state.copyWith(allContactsExhausted: true, activePriorityIndex: total),
      );
      return;
    }
    emit(
      state.copyWith(
        activePriorityIndex: state.activePriorityIndex + 1,
        allContactsExhausted: false,
      ),
    );
  }

  void _onLifecycleReceived(
    _EmergencyLifecycleReceived event,
    Emitter<EmergencyState> emit,
  ) {
    final evt = event.lifecycle;
    if (!state.isDispatched) return;
    if (state.eventId != null &&
        evt.eventId.isNotEmpty &&
        state.eventId != evt.eventId) {
      return;
    }
    if (evt.kind == EmergencyLifecycleKind.escalated && !state.hasResponder) {
      final total = state.emergencyContacts.length;
      if (total <= 0) return;
      final targetIdx = evt.toPriority != null
          ? (evt.toPriority! - 1).clamp(0, total - 1)
          : (state.activePriorityIndex + 1).clamp(0, total - 1);
      emit(
        state.copyWith(
          activePriorityIndex: targetIdx,
          allContactsExhausted: false,
        ),
      );
    } else if (evt.kind == EmergencyLifecycleKind.allContactsExhausted &&
        !state.hasResponder) {
      emit(
        state.copyWith(
          allContactsExhausted: true,
          activePriorityIndex: state.emergencyContacts.length,
        ),
      );
    }
  }

  void _onContactConnected(
    EmergencyContactConnected event,
    Emitter<EmergencyState> emit,
  ) {
    emit(
      state.copyWith(
        activePriorityIndex: event.index,
        connectedContactName: event.contactName,
        allContactsExhausted: false,
      ),
    );
    if (state.eventId != null) {
      _repository.acknowledgeAlert(
        alertId: state.eventId!,
        caregiverName: event.contactName,
      );
    }
  }

  Future<void> _onEscalationRestarted(
    EmergencyEscalationRestarted event,
    Emitter<EmergencyState> emit,
  ) async {
    _sessionToken++;
    final dispatchToken = _sessionToken;
    emit(
      state.copyWith(
        countdownSeconds: 0,
        isDispatched: true,
        isCancelled: false,
        activePriorityIndex: 0,
        allContactsExhausted: state.emergencyContacts.isEmpty,
        clearConnectedContact: true,
        clearError: true,
      ),
    );
    final coords = await _resolveSosCoordinates();
    if (dispatchToken != _sessionToken || state.isCancelled) return;

    final result = await _triggerOnRepository(coords);
    await result.fold(
      onSuccess: (eventId) async {
        if (dispatchToken != _sessionToken || state.isCancelled) {
          await _repository.cancelEmergency(eventId: eventId);
          return;
        }
        if (!isClosed) emit(state.copyWith(eventId: eventId, clearError: true));
      },
      onFailure: (failure) async {
        if (!isClosed && dispatchToken == _sessionToken && !state.isCancelled) {
          emit(state.copyWith(errorMessage: failure.message));
        }
      },
    );
  }

  Future<void> _onCancelled(
    EmergencyCancelled event,
    Emitter<EmergencyState> emit,
  ) async {
    _sessionToken++;
    _countdownTimer?.cancel();
    final currentEventId = state.eventId;
    final wasDispatched = state.isDispatched;
    emit(
      state.copyWith(
        isCancelled: true,
        isDispatched: false,
        wasDispatchedBeforeCancel: wasDispatched,
        countdownSeconds: EmergencyState.defaultCancelCountdownSeconds,
        activePriorityIndex: 0,
        allContactsExhausted: false,
        clearEventId: true,
        clearConnectedContact: true,
        clearError: true,
      ),
    );
    if (currentEventId != null) {
      await _repository.cancelEmergency(eventId: currentEventId);
    }
  }

  void _onContactsUpdated(
    _EmergencyContactsUpdated event,
    Emitter<EmergencyState> emit,
  ) {
    final filtered = _filterEmergencyContacts(event.contacts);
    final safeIndex = state.activePriorityIndex.clamp(0, filtered.length);
    emit(
      state.copyWith(
        emergencyContacts: filtered,
        activePriorityIndex: safeIndex,
      ),
    );
  }

  void _onAlertsSynced(
    _EmergencyAlertsSynced event,
    Emitter<EmergencyState> emit,
  ) {
    final activeId = state.eventId;
    if (activeId == null || !state.isDispatched) return;
    final matching = event.alerts
        .where((a) => a.alertId == activeId)
        .firstOrNull;
    if (matching != null &&
        matching.isAcknowledged &&
        matching.respondedBy != null &&
        matching.respondedBy != state.connectedContactName) {
      final idx = state.emergencyContacts.indexWhere(
        (c) =>
            matching.respondedBy!.contains(c.name.trim()) ||
            c.name.contains(matching.respondedBy!),
      );
      emit(
        state.copyWith(
          connectedContactName: matching.respondedBy,
          activePriorityIndex: idx >= 0 ? idx : state.activePriorityIndex,
          allContactsExhausted: false,
        ),
      );
    }
  }

  @override
  Future<void> close() async {
    _countdownTimer?.cancel();
    await _contactsSub?.cancel();
    await _alertsSub?.cancel();
    await _lifecycleSub?.cancel();
    if (_ownsRepository) _repository.dispose();
    if (_ownsFamilyRepository) _familyRepository.dispose();
    return super.close();
  }
}

/// Family Caregiver Alerts Cubit watching `EmergencyRepository.watchAlerts()`.
class FamilyAlertsCubit extends Cubit<List<EmergencyAlertRecord>> {
  FamilyAlertsCubit({EmergencyRepository? repository})
    : this._(
        repository ?? EmergencyRepositoryImpl(),
        ownsRepository: repository == null,
      );

  FamilyAlertsCubit._(this._repository, {required bool ownsRepository})
    : _ownsRepository = ownsRepository,
      super(_repository.currentAlerts) {
    _sub = _repository.watchAlerts().listen((alerts) {
      if (!isClosed) emit(alerts);
    });
  }

  final EmergencyRepository _repository;
  final bool _ownsRepository;
  StreamSubscription<List<EmergencyAlertRecord>>? _sub;

  void acknowledgeAlert(
    String alertId,
    String caregiverName, {
    double? responderLat,
    double? responderLng,
  }) {
    final repo = _repository;
    if (repo is EmergencyRepositoryImpl) {
      repo.acknowledgeAlertWithLocation(
        alertId: alertId,
        caregiverName: caregiverName,
        responderLat: responderLat,
        responderLng: responderLng,
      );
    } else {
      repo.acknowledgeAlert(alertId: alertId, caregiverName: caregiverName);
    }
  }

  void resolveAlert(String alertId) {
    _repository.resolveAlert(alertId: alertId);
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    if (_ownsRepository) _repository.dispose();
    return super.close();
  }
}
