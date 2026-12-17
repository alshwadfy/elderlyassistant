import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/repositories/family_repository_impl.dart';
import '../../domain/entities/caregiver_request_entity.dart';
import '../../domain/entities/emergency_contact_entity.dart';
import '../../domain/entities/family_portal_models.dart';
import '../../domain/entities/linked_elder_entity.dart';
import '../../domain/repositories/family_repository.dart';

/// Priority Family Contacts Cubit (SSOT wired to `FamilyRepository`).
class FamilyContactsCubit extends Cubit<List<EmergencyContactEntity>> {
  FamilyContactsCubit({FamilyRepository? repository})
    : this._(
        repository ?? FamilyRepositoryImpl(),
        ownsRepository: repository == null,
      );

  FamilyContactsCubit._(this._repository, {required bool ownsRepository})
    : _ownsRepository = ownsRepository,
      super(_repository.currentContacts) {
    _sub = _repository.watchContacts().listen((items) {
      if (!isClosed) emit(items);
    });
  }

  final FamilyRepository _repository;
  final bool _ownsRepository;
  StreamSubscription<List<EmergencyContactEntity>>? _sub;

  void addContact({
    required String name,
    required String relation,
    required String phone,
    bool isEmergencyContact = true,
  }) {
    _repository.addContact(
      name: name,
      relation: relation,
      phone: phone,
      isEmergencyContact: isEmergencyContact,
    );
  }

  void updateContact(EmergencyContactEntity updated) {
    _repository.updateContact(updated);
  }

  void reorderContacts(int oldIndex, int newIndex) {
    _repository.reorderContacts(oldIndex, newIndex);
  }

  bool deleteContact(String contactId, {bool allowEmpty = false}) {
    return _repository.deleteContact(contactId, allowEmpty: allowEmpty);
  }

  bool revokeCaregiverAccess(String contactId) {
    return _repository.revokeCaregiverAccess(contactId);
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    if (_ownsRepository) _repository.dispose();
    return super.close();
  }
}

/// Caregiver Consent Requests Cubit (approving syncs into Priority Contacts!).
class CaregiverRequestsCubit extends Cubit<List<CaregiverRequestEntity>> {
  CaregiverRequestsCubit({FamilyRepository? repository})
    : this._(
        repository ?? FamilyRepositoryImpl(),
        ownsRepository: repository == null,
      );

  CaregiverRequestsCubit._(this._repository, {required bool ownsRepository})
    : _ownsRepository = ownsRepository,
      super(_repository.currentRequests) {
    _sub = _repository.watchRequests().listen((items) {
      if (!isClosed) emit(items);
    });
  }

  final FamilyRepository _repository;
  final bool _ownsRepository;
  StreamSubscription<List<CaregiverRequestEntity>>? _sub;

  CaregiverRequestEntity submitLinkRequest({
    required String elderCodeOrPhone,
    required String caregiverName,
    required String role,
    required String phone,
  }) {
    return _repository.submitLinkRequest(
      elderCodeOrPhone: elderCodeOrPhone,
      caregiverName: caregiverName,
      role: role,
      phone: phone,
    );
  }

  void approveRequest(String requestId) =>
      _repository.approveRequest(requestId);
  void declineRequest(String requestId) =>
      _repository.declineRequest(requestId);

  @override
  Future<void> close() async {
    await _sub?.cancel();
    if (_ownsRepository) _repository.dispose();
    return super.close();
  }
}

class LinkedEldersState extends Equatable {
  const LinkedEldersState({
    required this.elders,
    required this.selectedElderId,
  });

  final List<LinkedElderEntity> elders;
  final String selectedElderId;

  static const LinkedElderEntity _emptyPlaceholder = LinkedElderEntity(
    elderId: '',
    name: '',
    age: 0,
    relationAr: '',
    relationEn: '',
    conditionsAr: '',
    conditionsEn: '',
    initials: 'ر',
    homeAddress: '',
    phone: '',
    pairingCode: '',
  );

  bool get hasElders => elders.isNotEmpty;

  LinkedElderEntity? get activeElderOrNull {
    if (elders.isEmpty) return null;
    return elders.where((e) => e.elderId == selectedElderId).firstOrNull ??
        elders.first;
  }

  /// Safe non-throwing accessor (returns empty placeholder if no elder is linked yet).
  LinkedElderEntity get activeElder => activeElderOrNull ?? _emptyPlaceholder;

  @override
  List<Object?> get props => [elders, selectedElderId];
}

/// Linked Elders list exposed for Family Portal views (backwards-compatible list cubit).
class LinkedEldersCubit extends Cubit<List<LinkedElderEntity>> {
  LinkedEldersCubit({FamilyRepository? repository})
    : this._(
        repository ?? FamilyRepositoryImpl(),
        ownsRepository: repository == null,
      );

  LinkedEldersCubit._(this._repository, {required bool ownsRepository})
    : _ownsRepository = ownsRepository,
      super(_repository.linkedElders) {
    _sub = _repository.watchLinkedElders().listen((items) {
      if (!isClosed) emit(items);
    });
  }

  final FamilyRepository _repository;
  final bool _ownsRepository;
  StreamSubscription<List<LinkedElderEntity>>? _sub;

  void updateHomeAddress(String elderId, String newAddress) {
    _repository.updateElderHomeAddress(elderId, newAddress);
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    if (_ownsRepository) _repository.dispose();
    return super.close();
  }
}

/// Active selected senior switcher Cubit (`الحجة نادية سعيد` / `كمال فاروق`) across Family Portal.
class SelectedElderCubit extends Cubit<LinkedEldersState> {
  SelectedElderCubit({FamilyRepository? repository})
    : this._(
        repository ?? FamilyRepositoryImpl(),
        ownsRepository: repository == null,
      );

  SelectedElderCubit._(this._repository, {required bool ownsRepository})
    : _ownsRepository = ownsRepository,
      super(
        LinkedEldersState(
          elders: _repository.linkedElders,
          selectedElderId: _repository.selectedElderId,
        ),
      ) {
    _eldersSub = _repository.watchLinkedElders().listen((elders) {
      if (!isClosed) {
        emit(
          LinkedEldersState(
            elders: elders,
            selectedElderId: _repository.selectedElderId,
          ),
        );
      }
    });
    _selectedSub = _repository.watchSelectedElderId().listen((id) {
      if (!isClosed) {
        emit(
          LinkedEldersState(
            elders: _repository.linkedElders,
            selectedElderId: id,
          ),
        );
      }
    });
  }

  final FamilyRepository _repository;
  final bool _ownsRepository;
  StreamSubscription<List<LinkedElderEntity>>? _eldersSub;
  StreamSubscription<String>? _selectedSub;

  void selectElder(String elderId) => _repository.selectElder(elderId);

  @override
  Future<void> close() async {
    await _eldersSub?.cancel();
    await _selectedSub?.cancel();
    if (_ownsRepository) _repository.dispose();
    return super.close();
  }
}

/// Senior Medical Card Cubit (`البطاقة الطبية للوالد`).
class SeniorMedicalCardCubit extends Cubit<Map<String, SeniorMedicalProfile>> {
  SeniorMedicalCardCubit({FamilyRepository? repository})
    : this._(
        repository ?? FamilyRepositoryImpl(),
        ownsRepository: repository == null,
      );

  SeniorMedicalCardCubit._(this._repository, {required bool ownsRepository})
    : _ownsRepository = ownsRepository,
      super(_repository.currentMedicalProfiles) {
    _sub = _repository.watchMedicalProfiles().listen((profiles) {
      if (!isClosed) emit(profiles);
    });
  }

  final FamilyRepository _repository;
  final bool _ownsRepository;
  StreamSubscription<Map<String, SeniorMedicalProfile>>? _sub;

  SeniorMedicalProfile profileFor(String elderId) =>
      state[elderId] ?? _repository.getMedicalProfile(elderId);

  void updateProfile(SeniorMedicalProfile updated) =>
      _repository.updateMedicalProfile(updated);

  @override
  Future<void> close() async {
    await _sub?.cancel();
    if (_ownsRepository) _repository.dispose();
    return super.close();
  }
}

/// Safe Zone Geofence Cubit (`الموقع الآمن للوالد`).
class SafeZoneCubit extends Cubit<Map<String, SafeZoneConfig>> {
  SafeZoneCubit({FamilyRepository? repository})
    : this._(
        repository ?? FamilyRepositoryImpl(),
        ownsRepository: repository == null,
      );

  SafeZoneCubit._(this._repository, {required bool ownsRepository})
    : _ownsRepository = ownsRepository,
      super(_repository.currentSafeZones) {
    _sub = _repository.watchSafeZones().listen((zones) {
      if (!isClosed) emit(zones);
    });
  }

  final FamilyRepository _repository;
  final bool _ownsRepository;
  StreamSubscription<Map<String, SafeZoneConfig>>? _sub;

  SafeZoneConfig zoneFor(String elderId) =>
      state[elderId] ?? _repository.getSafeZone(elderId);

  void updateSafeZone(SafeZoneConfig updated) =>
      _repository.updateSafeZone(updated);

  @override
  Future<void> close() async {
    await _sub?.cancel();
    if (_ownsRepository) _repository.dispose();
    return super.close();
  }
}

/// Family Sharing & Caregiver Notification Preferences Cubit (`223:3924` & `223:4636`).
class FamilyPermissionsCubit extends Cubit<FamilySharingPermissions> {
  FamilyPermissionsCubit({FamilyRepository? repository})
    : this._(
        repository ?? FamilyRepositoryImpl(),
        ownsRepository: repository == null,
      );

  FamilyPermissionsCubit._(this._repository, {required bool ownsRepository})
    : _ownsRepository = ownsRepository,
      super(_repository.permissions) {
    _sub = _repository.watchPermissions().listen((next) {
      if (!isClosed) emit(next);
    });
  }

  final FamilyRepository _repository;
  final bool _ownsRepository;
  StreamSubscription<FamilySharingPermissions>? _sub;

  void update(FamilySharingPermissions next) =>
      _repository.updatePermissions(next);

  @override
  Future<void> close() async {
    await _sub?.cancel();
    if (_ownsRepository) _repository.dispose();
    return super.close();
  }
}

/// Categorized Family Notification Feed Cubit (`223:4237`).
class FamilyNotificationsCubit extends Cubit<List<FamilyNotificationItem>> {
  FamilyNotificationsCubit({FamilyRepository? repository})
    : this._(
        repository ?? FamilyRepositoryImpl(),
        ownsRepository: repository == null,
      );

  FamilyNotificationsCubit._(this._repository, {required bool ownsRepository})
    : _ownsRepository = ownsRepository,
      super(_repository.currentNotifications) {
    _sub = _repository.watchNotifications().listen((items) {
      if (!isClosed) emit(items);
    });
  }

  final FamilyRepository _repository;
  final bool _ownsRepository;
  StreamSubscription<List<FamilyNotificationItem>>? _sub;

  void push(FamilyNotificationItem item) => _repository.pushNotification(item);

  void markAllRead() => _repository.markAllNotificationsRead();

  @override
  Future<void> close() async {
    await _sub?.cancel();
    if (_ownsRepository) _repository.dispose();
    return super.close();
  }
}

/// Caregiver Technical Support Reports Cubit (`SupportReport` #20).
class SupportReportsCubit extends Cubit<List<SupportReportItem>> {
  SupportReportsCubit({FamilyRepository? repository})
    : this._(
        repository ?? FamilyRepositoryImpl(),
        ownsRepository: repository == null,
      );

  SupportReportsCubit._(this._repository, {required bool ownsRepository})
    : _ownsRepository = ownsRepository,
      super(_repository.currentSupportReports) {
    _sub = _repository.watchSupportReports().listen((items) {
      if (!isClosed) emit(items);
    });
  }

  final FamilyRepository _repository;
  final bool _ownsRepository;
  StreamSubscription<List<SupportReportItem>>? _sub;

  Future<SupportReportItem> submitReport({
    required SupportReportCategory category,
    required String description,
  }) {
    return _repository.submitSupportReport(
      category: category,
      description: description,
    );
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    if (_ownsRepository) _repository.dispose();
    return super.close();
  }
}

/// Platform Broadcasts Cubit (`PlatformBroadcast` #21).
class PlatformBroadcastsCubit extends Cubit<List<PlatformBroadcastItem>> {
  PlatformBroadcastsCubit({FamilyRepository? repository})
    : this._(
        repository ?? FamilyRepositoryImpl(),
        ownsRepository: repository == null,
      );

  PlatformBroadcastsCubit._(this._repository, {required bool ownsRepository})
    : _ownsRepository = ownsRepository,
      super(_repository.currentBroadcasts) {
    _sub = _repository.watchBroadcasts().listen((items) {
      if (!isClosed) emit(items);
    });
  }

  final FamilyRepository _repository;
  final bool _ownsRepository;
  StreamSubscription<List<PlatformBroadcastItem>>? _sub;

  void dismiss(String broadcastId) => _repository.dismissBroadcast(broadcastId);

  @override
  Future<void> close() async {
    await _sub?.cancel();
    if (_ownsRepository) _repository.dispose();
    return super.close();
  }
}
