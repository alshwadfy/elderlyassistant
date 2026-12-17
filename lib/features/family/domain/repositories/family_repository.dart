import '../entities/caregiver_request_entity.dart';
import '../entities/emergency_contact_entity.dart';
import '../entities/family_portal_models.dart';
import '../entities/linked_elder_entity.dart';

/// Shared Single-Source-of-Truth contract for priority contacts, caregiver consent
/// requests, linked elders, medical cards, home address, support reports,
/// platform broadcasts, and notifications across Elder App and Family Portal.
abstract interface class FamilyRepository {
  List<EmergencyContactEntity> get currentContacts;
  Stream<List<EmergencyContactEntity>> watchContacts();

  List<CaregiverRequestEntity> get currentRequests;
  Stream<List<CaregiverRequestEntity>> watchRequests();

  List<LinkedElderEntity> get linkedElders;
  Stream<List<LinkedElderEntity>> watchLinkedElders();

  String get selectedElderId;
  Stream<String> watchSelectedElderId();
  void selectElder(String elderId);

  void updateElderHomeAddress(String elderId, String newAddress);

  void addContact({
    required String name,
    required String relation,
    required String phone,
    bool isEmergencyContact = true,
  });

  void updateContact(EmergencyContactEntity updated);

  void reorderContacts(int oldIndex, int newIndex);

  /// Deletes a contact and re-indexes priority order. Refuses if only 1
  /// emergency contact remains unless `allowEmpty` is true.
  bool deleteContact(String contactId, {bool allowEmpty = false});

  /// Revokes a linked caregiver's access (`1411:8576`).
  bool revokeCaregiverAccess(String contactId);

  /// Submits a new caregiver link request from the Family App (`ربط حساب الوالد`).
  CaregiverRequestEntity submitLinkRequest({
    required String elderCodeOrPhone,
    required String caregiverName,
    required String role,
    required String phone,
  });

  /// Approves a pending caregiver link request and automatically syncs them
  /// into Priority Family Contacts if not already listed.
  void approveRequest(String requestId);

  void declineRequest(String requestId);

  SeniorMedicalProfile getMedicalProfile(String elderId);
  Map<String, SeniorMedicalProfile> get currentMedicalProfiles;
  Stream<Map<String, SeniorMedicalProfile>> watchMedicalProfiles();
  void updateMedicalProfile(SeniorMedicalProfile profile);

  SafeZoneConfig getSafeZone(String elderId);
  Map<String, SafeZoneConfig> get currentSafeZones;
  Stream<Map<String, SafeZoneConfig>> watchSafeZones();
  void updateSafeZone(SafeZoneConfig config);

  FamilySharingPermissions get permissions;
  Stream<FamilySharingPermissions> watchPermissions();
  void updatePermissions(FamilySharingPermissions next);

  List<FamilyNotificationItem> get currentNotifications;
  Stream<List<FamilyNotificationItem>> watchNotifications();
  void pushNotification(FamilyNotificationItem item);
  void markAllNotificationsRead();

  List<SupportReportItem> get currentSupportReports;
  Stream<List<SupportReportItem>> watchSupportReports();
  Future<SupportReportItem> submitSupportReport({
    required SupportReportCategory category,
    required String description,
  });

  List<PlatformBroadcastItem> get currentBroadcasts;
  Stream<List<PlatformBroadcastItem>> watchBroadcasts();
  void dismissBroadcast(String broadcastId);

  void dispose();
}
