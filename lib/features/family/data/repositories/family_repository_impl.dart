import 'dart:async';

import '../../domain/entities/caregiver_request_entity.dart';
import '../../domain/entities/emergency_contact_entity.dart';
import '../../domain/entities/family_portal_models.dart';
import '../../domain/entities/linked_elder_entity.dart';
import '../../domain/repositories/family_repository.dart';

class FamilyRepositoryImpl implements FamilyRepository {
  FamilyRepositoryImpl()
    : _contacts = List<EmergencyContactEntity>.from(initialContacts),
      _requests = List<CaregiverRequestEntity>.from(initialRequests),
      _elders = List<LinkedElderEntity>.from(initialElders),
      _medicalProfiles = Map<String, SeniorMedicalProfile>.from(
        initialMedicalProfiles,
      ),
      _safeZones = Map<String, SafeZoneConfig>.from(initialSafeZones),
      _notifications = List<FamilyNotificationItem>.from(initialNotifications);

  List<EmergencyContactEntity> _contacts;
  List<CaregiverRequestEntity> _requests;
  List<LinkedElderEntity> _elders;
  String _selectedElderId = 'elder_hassan';
  Map<String, SeniorMedicalProfile> _medicalProfiles;
  Map<String, SafeZoneConfig> _safeZones;
  FamilySharingPermissions _permissions = const FamilySharingPermissions();
  List<FamilyNotificationItem> _notifications;

  final StreamController<List<EmergencyContactEntity>> _contactsController =
      StreamController<List<EmergencyContactEntity>>.broadcast(sync: true);
  final StreamController<List<CaregiverRequestEntity>> _requestsController =
      StreamController<List<CaregiverRequestEntity>>.broadcast(sync: true);
  final StreamController<List<LinkedElderEntity>> _eldersController =
      StreamController<List<LinkedElderEntity>>.broadcast(sync: true);
  final StreamController<String> _selectedElderController =
      StreamController<String>.broadcast(sync: true);
  final StreamController<Map<String, SeniorMedicalProfile>> _medicalController =
      StreamController<Map<String, SeniorMedicalProfile>>.broadcast(sync: true);
  final StreamController<Map<String, SafeZoneConfig>> _safeZoneController =
      StreamController<Map<String, SafeZoneConfig>>.broadcast(sync: true);
  final StreamController<FamilySharingPermissions> _permissionsController =
      StreamController<FamilySharingPermissions>.broadcast(sync: true);
  final StreamController<List<FamilyNotificationItem>>
  _notificationsController =
      StreamController<List<FamilyNotificationItem>>.broadcast(sync: true);

  static const List<EmergencyContactEntity> initialContacts = [
    EmergencyContactEntity(
      contactId: 'contact_fatima',
      name: 'فاطمة',
      relation: 'الابنة',
      phone: '+20 10 1234 5678',
      priorityOrder: 1,
      isEmergencyContact: true,
    ),
    EmergencyContactEntity(
      contactId: 'contact_tarek',
      name: 'طارق',
      relation: 'الابن',
      phone: '+20 11 9876 5432',
      priorityOrder: 2,
      isEmergencyContact: true,
    ),
    EmergencyContactEntity(
      contactId: 'contact_mona',
      name: 'منى',
      relation: 'الابنة',
      phone: '+20 12 3456 7890',
      priorityOrder: 3,
      isEmergencyContact: true,
    ),
  ];

  static final List<CaregiverRequestEntity> initialRequests = [
    CaregiverRequestEntity(
      requestId: 'req_tarek_hassan',
      caregiverName: 'طارق حسن',
      role: 'الابن',
      phone: '+20 11 5544 3322',
      requestedAt: DateTime(2026, 10, 23, 9, 15),
      status: CaregiverRequestStatus.pending,
    ),
  ];

  static const List<LinkedElderEntity> initialElders = [
    LinkedElderEntity(
      elderId: 'elder_hassan',
      name: 'حسن إبراهيم',
      age: 78,
      relationAr: 'الأب',
      relationEn: 'Father',
      conditionsAr: 'ارتفاع ضغط الدم · السكري',
      conditionsEn: 'Hypertension · Diabetes',
      initials: 'ح.إ',
      homeAddress: '14 شارع الجلاء، مصر الجديدة، القاهرة',
      phone: '0100 123 4567',
      pairingCode: 'RFQ-4829',
    ),
    LinkedElderEntity(
      elderId: 'elder_kamal',
      name: 'كمال فاروق',
      age: 71,
      relationAr: 'العم',
      relationEn: 'Uncle',
      conditionsAr: 'متابعة صحة القلب',
      conditionsEn: 'Cardiac Care',
      initials: 'ك.ف',
      homeAddress: '22 شارع الميرغني، مصر الجديدة، القاهرة',
      phone: '0100 998 8776',
      pairingCode: 'RFQ-7104',
    ),
  ];

  static const Map<String, SeniorMedicalProfile> initialMedicalProfiles = {
    'elder_hassan': SeniorMedicalProfile(
      elderId: 'elder_hassan',
      bloodType: 'O+',
      allergies: ['البنسلين (Penicillin)'],
      chronicConditions: ['السكري من النوع الثاني', 'ارتفاع ضغط الدم'],
      doctorName: 'د. كريم منصور',
      doctorSpecialty: 'استشاري الباطنة والقلب · مستشفى الأمل',
      doctorPhone: '+20 100 456 7890',
      emergencyNotes:
          'يحمل جهاز قياس سكر منزلي. عند الهبوط يُعطى عصير محلى قبل النقل.',
      updatedAtAr: 'آخر تحديث: اليوم · بواسطة فاطمة أحمد',
      updatedAtEn: 'Last updated: Today · by Fatima Ahmed',
    ),
    'elder_kamal': SeniorMedicalProfile(
      elderId: 'elder_kamal',
      bloodType: 'A+',
      allergies: ['السلفا (Sulfa)'],
      chronicConditions: ['قصور الشريان التاجي'],
      doctorName: 'د. سلمى عبد العزيز',
      doctorSpecialty: 'استشاري أمراض القلب · مستشفى الرعاية',
      doctorPhone: '+20 102 334 5566',
      emergencyNotes: 'يتناول أسبرين يومياً 81 ملغ.',
      updatedAtAr: 'آخر تحديث: منذ يومين · بواسطة طارق حسن',
      updatedAtEn: 'Last updated: 2 days ago · by Tarek Hassan',
    ),
  };

  static const Map<String, SafeZoneConfig> initialSafeZones = {
    'elder_hassan': SafeZoneConfig(
      elderId: 'elder_hassan',
      homeAddress: '14 شارع الجلاء، مصر الجديدة، القاهرة',
      centerLat: 30.0886,
      centerLng: 31.3219,
      radiusMeters: 150,
      isInsideSafeZone: true,
      lastSeenAr: 'في المنزل · منذ 10 دقائق',
      lastSeenEn: 'At home · 10 min ago',
    ),
    'elder_kamal': SafeZoneConfig(
      elderId: 'elder_kamal',
      homeAddress: '22 شارع الميرغني، مصر الجديدة، القاهرة',
      centerLat: 30.0858,
      centerLng: 31.3292,
      radiusMeters: 200,
      isInsideSafeZone: true,
      lastSeenAr: 'في المنزل · منذ 25 دقيقة',
      lastSeenEn: 'At home · 25 min ago',
    ),
  };

  static const List<FamilyNotificationItem> initialNotifications = [
    FamilyNotificationItem(
      id: 'notif_sos_hassan',
      elderId: 'elder_hassan',
      category: FamilyNotificationCategory.sos,
      titleAr: 'تنبيه طوارئ نشط · حسن إبراهيم',
      titleEn: 'Active SOS Alert · Hassan Ibrahim',
      subtitleAr: 'ضغط الوالد على زر المساعدة من المنزل (14 شارع الجلاء)',
      subtitleEn: 'Help button pressed from home (14 Al-Galaa St)',
      timeLabelAr: '09:45 ص',
      timeLabelEn: '09:45 AM',
      isToday: true,
      isCritical: true,
    ),
    FamilyNotificationItem(
      id: 'notif_low_stock_metformin',
      elderId: 'elder_hassan',
      category: FamilyNotificationCategory.meds,
      titleAr: 'ميتفورمين أوشك على النفاد',
      titleEn: 'Metformin Running Low',
      subtitleAr: 'متبقي 4 حبات فقط · يُنصح بتجديد العبوة قبل الغد',
      subtitleEn: 'Only 4 pills remaining · Refill recommended soon',
      timeLabelAr: '09:10 ص',
      timeLabelEn: '09:10 AM',
      isToday: true,
    ),
    FamilyNotificationItem(
      id: 'notif_morning_med_done',
      elderId: 'elder_hassan',
      category: FamilyNotificationCategory.meds,
      titleAr: 'تم تناول أملوديبين (حبة الصباح)',
      titleEn: 'Amlodipine (Morning Pill) Taken',
      subtitleAr: 'سجّل حسن إبراهيم الجرعة في الموعد المحدد ✓',
      subtitleEn: 'Logged on time by Hassan Ibrahim ✓',
      timeLabelAr: '08:05 ص',
      timeLabelEn: '08:05 AM',
      isToday: true,
      isRead: true,
    ),
    FamilyNotificationItem(
      id: 'notif_checkin_good',
      elderId: 'elder_hassan',
      category: FamilyNotificationCategory.daily,
      titleAr: 'طمأنينة الصباح: بخير والحمد لله',
      titleEn: 'Morning Check-In: Feeling Good',
      subtitleAr: 'شرب الماء وتحرّك لمدة 15 دقيقة في المنزل',
      subtitleEn: 'Hydrated and walked 15 minutes indoors',
      timeLabelAr: 'أمس · 08:30 م',
      timeLabelEn: 'Yesterday · 08:30 PM',
      isToday: false,
      isRead: true,
    ),
    FamilyNotificationItem(
      id: 'notif_safe_zone_ok',
      elderId: 'elder_hassan',
      category: FamilyNotificationCategory.daily,
      titleAr: 'عودة آمنة إلى نطاق المنزل',
      titleEn: 'Safe Return to Home Zone',
      subtitleAr: 'عاد الوالد من جولة المساء داخل نطاق 150 متر',
      subtitleEn: 'Returned from evening walk within 150 m safe zone',
      timeLabelAr: 'أمس · 06:15 م',
      timeLabelEn: 'Yesterday · 06:15 PM',
      isToday: false,
      isRead: true,
    ),
  ];

  @override
  List<EmergencyContactEntity> get currentContacts =>
      List.unmodifiable(_contacts);

  @override
  Stream<List<EmergencyContactEntity>> watchContacts() =>
      _contactsController.stream;

  @override
  List<CaregiverRequestEntity> get currentRequests =>
      List.unmodifiable(_requests);

  @override
  Stream<List<CaregiverRequestEntity>> watchRequests() =>
      _requestsController.stream;

  @override
  List<LinkedElderEntity> get linkedElders => List.unmodifiable(_elders);

  @override
  Stream<List<LinkedElderEntity>> watchLinkedElders() =>
      _eldersController.stream;

  @override
  String get selectedElderId => _selectedElderId;

  @override
  Stream<String> watchSelectedElderId() => _selectedElderController.stream;

  @override
  void selectElder(String elderId) {
    if (!_elders.any((e) => e.elderId == elderId)) return;
    _selectedElderId = elderId;
    if (!_selectedElderController.isClosed) {
      _selectedElderController.add(_selectedElderId);
    }
  }

  @override
  void updateElderHomeAddress(String elderId, String newAddress) {
    final trimmed = newAddress.trim();
    if (trimmed.isEmpty) return;
    _elders = List<LinkedElderEntity>.unmodifiable([
      for (final elder in _elders)
        if (elder.elderId == elderId)
          elder.copyWith(homeAddress: trimmed)
        else
          elder,
    ]);
    if (!_eldersController.isClosed) {
      _eldersController.add(_elders);
    }
    final existingZone = _safeZones[elderId];
    if (existingZone != null) {
      updateSafeZone(existingZone.copyWith(homeAddress: trimmed));
    }
  }

  void _publishContacts(List<EmergencyContactEntity> next) {
    final reindexed = [
      for (var i = 0; i < next.length; i++)
        next[i].copyWith(priorityOrder: i + 1),
    ];
    _contacts = List<EmergencyContactEntity>.unmodifiable(reindexed);
    if (!_contactsController.isClosed) {
      _contactsController.add(_contacts);
    }
  }

  void _publishRequests(List<CaregiverRequestEntity> next) {
    _requests = List<CaregiverRequestEntity>.unmodifiable(next);
    if (!_requestsController.isClosed) {
      _requestsController.add(_requests);
    }
  }

  @override
  void addContact({
    required String name,
    required String relation,
    required String phone,
    bool isEmergencyContact = true,
  }) {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) return;
    final contact = EmergencyContactEntity(
      contactId: 'contact_${DateTime.now().microsecondsSinceEpoch}',
      name: trimmedName,
      relation: relation.trim(),
      phone: phone.trim(),
      priorityOrder: _contacts.length + 1,
      isEmergencyContact: isEmergencyContact,
    );
    _publishContacts([..._contacts, contact]);
  }

  @override
  void updateContact(EmergencyContactEntity updated) {
    _publishContacts([
      for (final c in _contacts)
        if (c.contactId == updated.contactId) updated else c,
    ]);
  }

  @override
  void reorderContacts(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _contacts.length) return;
    var adjustedNew = newIndex;
    if (adjustedNew > _contacts.length) adjustedNew = _contacts.length;
    if (oldIndex < adjustedNew) {
      adjustedNew -= 1;
    }
    if (adjustedNew < 0 || adjustedNew >= _contacts.length) return;
    if (oldIndex == adjustedNew) return;
    final mutable = List<EmergencyContactEntity>.from(_contacts);
    final moved = mutable.removeAt(oldIndex);
    mutable.insert(adjustedNew, moved);
    _publishContacts(mutable);
  }

  @override
  bool deleteContact(String contactId, {bool allowEmpty = false}) {
    final remaining = _contacts.where((c) => c.contactId != contactId).toList();
    if (!allowEmpty && remaining.where((c) => c.isEmergencyContact).isEmpty) {
      return false;
    }
    _publishContacts(remaining);
    return true;
  }

  @override
  CaregiverRequestEntity submitLinkRequest({
    required String elderCodeOrPhone,
    required String caregiverName,
    required String role,
    required String phone,
  }) {
    final request = CaregiverRequestEntity(
      requestId: 'req_${DateTime.now().microsecondsSinceEpoch}',
      caregiverName: caregiverName.trim().isEmpty
          ? 'فاطمة أحمد'
          : caregiverName.trim(),
      role: role.trim().isEmpty ? 'الابنة' : role.trim(),
      phone: phone.trim().isEmpty ? '+20 100 234 5678' : phone.trim(),
      requestedAt: DateTime.now(),
      status: CaregiverRequestStatus.pending,
    );
    _publishRequests([request, ..._requests]);
    return request;
  }

  @override
  void approveRequest(String requestId) {
    CaregiverRequestEntity? approved;
    _publishRequests([
      for (final req in _requests)
        if (req.requestId == requestId)
          approved = req.copyWith(status: CaregiverRequestStatus.approved)
        else
          req,
    ]);

    if (approved != null) {
      final alreadyExists = _contacts.any(
        (c) =>
            c.phone.replaceAll(' ', '') ==
                approved!.phone.replaceAll(' ', '') ||
            c.name.trim() == approved.caregiverName.trim(),
      );
      if (!alreadyExists) {
        addContact(
          name: approved.caregiverName,
          relation: approved.role,
          phone: approved.phone,
          isEmergencyContact: true,
        );
      }
    }
  }

  @override
  void declineRequest(String requestId) {
    _publishRequests([
      for (final req in _requests)
        if (req.requestId == requestId)
          req.copyWith(status: CaregiverRequestStatus.declined)
        else
          req,
    ]);
  }

  @override
  Map<String, SeniorMedicalProfile> get currentMedicalProfiles =>
      Map.unmodifiable(_medicalProfiles);

  @override
  SeniorMedicalProfile getMedicalProfile(String elderId) {
    return _medicalProfiles[elderId] ?? _medicalProfiles.values.first;
  }

  @override
  Stream<Map<String, SeniorMedicalProfile>> watchMedicalProfiles() =>
      _medicalController.stream;

  @override
  void updateMedicalProfile(SeniorMedicalProfile profile) {
    _medicalProfiles = Map<String, SeniorMedicalProfile>.unmodifiable({
      ..._medicalProfiles,
      profile.elderId: profile,
    });
    if (!_medicalController.isClosed) {
      _medicalController.add(_medicalProfiles);
    }
  }

  @override
  Map<String, SafeZoneConfig> get currentSafeZones =>
      Map.unmodifiable(_safeZones);

  @override
  SafeZoneConfig getSafeZone(String elderId) {
    return _safeZones[elderId] ?? _safeZones.values.first;
  }

  @override
  Stream<Map<String, SafeZoneConfig>> watchSafeZones() =>
      _safeZoneController.stream;

  @override
  void updateSafeZone(SafeZoneConfig config) {
    _safeZones = Map<String, SafeZoneConfig>.unmodifiable({
      ..._safeZones,
      config.elderId: config,
    });
    if (!_safeZoneController.isClosed) {
      _safeZoneController.add(_safeZones);
    }
    _elders = List<LinkedElderEntity>.unmodifiable([
      for (final elder in _elders)
        if (elder.elderId == config.elderId &&
            elder.homeAddress != config.homeAddress)
          elder.copyWith(homeAddress: config.homeAddress)
        else
          elder,
    ]);
    if (!_eldersController.isClosed) {
      _eldersController.add(_elders);
    }
  }

  @override
  FamilySharingPermissions get permissions => _permissions;

  @override
  Stream<FamilySharingPermissions> watchPermissions() =>
      _permissionsController.stream;

  @override
  void updatePermissions(FamilySharingPermissions next) {
    _permissions = next;
    if (!_permissionsController.isClosed) {
      _permissionsController.add(_permissions);
    }
  }

  @override
  List<FamilyNotificationItem> get currentNotifications =>
      List.unmodifiable(_notifications);

  @override
  Stream<List<FamilyNotificationItem>> watchNotifications() =>
      _notificationsController.stream;

  @override
  void pushNotification(FamilyNotificationItem item) {
    _notifications = List<FamilyNotificationItem>.unmodifiable([
      item,
      ..._notifications.where((n) => n.id != item.id),
    ]);
    if (!_notificationsController.isClosed) {
      _notificationsController.add(_notifications);
    }
  }

  @override
  void markAllNotificationsRead() {
    _notifications = List<FamilyNotificationItem>.unmodifiable([
      for (final n in _notifications) n.copyWith(isRead: true),
    ]);
    if (!_notificationsController.isClosed) {
      _notificationsController.add(_notifications);
    }
  }

  @override
  void dispose() {
    _contactsController.close();
    _requestsController.close();
    _eldersController.close();
    _selectedElderController.close();
    _medicalController.close();
    _safeZoneController.close();
    _permissionsController.close();
    _notificationsController.close();
  }
}
