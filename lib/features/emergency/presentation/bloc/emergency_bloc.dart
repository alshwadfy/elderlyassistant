import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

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
    this.elderId = 'elder_hassan',
    this.elderName = 'حسن إبراهيم',
    this.address = '14 شارع الجلاء، مصر الجديدة، القاهرة',
  });

  final String elderId;
  final String elderName;
  final String address;

  @override
  List<Object?> get props => [elderId, elderName, address];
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

class EmergencyState extends Equatable {
  const EmergencyState({
    this.countdownSeconds = 15,
    this.isDispatched = false,
    this.isCancelled = false,
    this.eventId,
    this.elderId = 'elder_hassan',
    this.elderName = 'حسن إبراهيم',
    this.sharedAddress = '14 شارع الجلاء، مصر الجديدة، القاهرة',
    this.activePriorityIndex = 0,
    this.allContactsExhausted = false,
    this.connectedContactName,
    this.emergencyContacts = const [],
    this.errorMessage,
  });

  final int countdownSeconds;
  final bool isDispatched;
  final bool isCancelled;
  final String? eventId;
  final String elderId;
  final String elderName;
  final String sharedAddress;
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
    String? eventId,
    bool clearEventId = false,
    String? elderId,
    String? elderName,
    String? sharedAddress,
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
      eventId: clearEventId ? null : (eventId ?? this.eventId),
      elderId: elderId ?? this.elderId,
      elderName: elderName ?? this.elderName,
      sharedAddress: sharedAddress ?? this.sharedAddress,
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
    eventId,
    elderId,
    elderName,
    sharedAddress,
    activePriorityIndex,
    allContactsExhausted,
    connectedContactName,
    emergencyContacts,
    errorMessage,
  ];
}

/// Race-condition-free Event-Driven SOS State Machine (`Bloc`) for Sequence Diagram 3.
///
/// Key safety guarantees:
/// 1. Starts escalation at Priority #1 (`activePriorityIndex == 0`), filtered by
///    `isEmergencyContact == true`.
/// 2. Tracks a monotonic `_sessionToken`: if Elder cancels while `triggerEmergency`
///    HTTP is in flight, the late `eventId` is immediately cancelled on the server.
/// 3. Watches `EmergencyRepository.watchAlerts()` so caregiver acknowledgement from
///    Family Portal updates Elder's "Help Is Coming" screen live.
class EmergencyBloc extends Bloc<EmergencyEvent, EmergencyState> {
  EmergencyBloc({
    EmergencyRepository? repository,
    FamilyRepository? familyRepository,
  }) : _repository = repository ?? EmergencyRepositoryImpl(),
       _ownsRepository = repository == null,
       _familyRepository = familyRepository ?? FamilyRepositoryImpl(),
       _ownsFamilyRepository = familyRepository == null,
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
    on<EmergencyContactConnected>(_onContactConnected);
    on<EmergencyCancelled>(_onCancelled);
    on<_EmergencyContactsUpdated>(_onContactsUpdated);
    on<_EmergencyAlertsSynced>(_onAlertsSynced);

    _contactsSub = _familyRepository.watchContacts().listen((contacts) {
      if (!isClosed) add(_EmergencyContactsUpdated(contacts));
    });
    _alertsSub = _repository.watchAlerts().listen((alerts) {
      if (!isClosed) add(_EmergencyAlertsSynced(alerts));
    });
  }

  final EmergencyRepository _repository;
  final bool _ownsRepository;
  final FamilyRepository _familyRepository;
  final bool _ownsFamilyRepository;
  StreamSubscription<List<EmergencyContactEntity>>? _contactsSub;
  StreamSubscription<List<EmergencyAlertRecord>>? _alertsSub;
  Timer? _countdownTimer;
  int _sessionToken = 0;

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

  void _onSessionStarted(
    EmergencySessionStarted event,
    Emitter<EmergencyState> emit,
  ) {
    _sessionToken++;
    final token = _sessionToken;
    emit(
      EmergencyState(
        countdownSeconds: 15,
        isDispatched: false,
        isCancelled: false,
        elderId: event.elderId,
        elderName: event.elderName,
        sharedAddress: event.address,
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

    final result = await _repository.triggerEmergency(
      elderId: state.elderId,
      elderName: state.elderName,
      lat: 30.0886,
      lng: 31.3219,
      address: state.sharedAddress,
    );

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

  Future<void> _onCancelled(
    EmergencyCancelled event,
    Emitter<EmergencyState> emit,
  ) async {
    _sessionToken++;
    _countdownTimer?.cancel();
    final currentEventId = state.eventId;
    emit(
      state.copyWith(
        isCancelled: true,
        isDispatched: false,
        countdownSeconds: 15,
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

  void acknowledgeAlert(String alertId, String caregiverName) {
    _repository.acknowledgeAlert(
      alertId: alertId,
      caregiverName: caregiverName,
    );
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
