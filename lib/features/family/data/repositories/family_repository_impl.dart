import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/error/app_failure.dart';
import '../../../../core/network/rafiq_api_client.dart';
import '../../../../core/realtime/socket_event_models.dart';
import '../../../../core/realtime/socket_service.dart';
import '../../domain/entities/caregiver_request_entity.dart';
import '../../domain/entities/emergency_contact_entity.dart';
import '../../domain/entities/family_portal_models.dart';
import '../../domain/entities/linked_elder_entity.dart';
import '../../domain/repositories/family_repository.dart';

class FamilyRepositoryImpl implements FamilyRepository {
  FamilyRepositoryImpl({
    SharedPreferences? preferences,
    RafiqApiClient? apiClient,
    SocketService? socketService,
    bool? useDemoSeed,
  }) : _prefs = preferences,
       _apiClient = apiClient ?? RafiqApiClient(),
       _useDemoSeed = useDemoSeed ?? !AppConfig.isLiveBackendConfigured,
       _contacts = (useDemoSeed ?? !AppConfig.isLiveBackendConfigured)
           ? List<EmergencyContactEntity>.from(initialContacts)
           : <EmergencyContactEntity>[],
       _requests = (useDemoSeed ?? !AppConfig.isLiveBackendConfigured)
           ? List<CaregiverRequestEntity>.from(initialRequests)
           : <CaregiverRequestEntity>[],
       _elders = (useDemoSeed ?? !AppConfig.isLiveBackendConfigured)
           ? List<LinkedElderEntity>.from(initialElders)
           : <LinkedElderEntity>[],
       _selectedElderId = (useDemoSeed ?? !AppConfig.isLiveBackendConfigured)
           ? 'elder_nadia'
           : '',
       _medicalProfiles = _loadCachedMedicalProfiles(
         preferences,
         useDemoSeed: useDemoSeed ?? !AppConfig.isLiveBackendConfigured,
       ),
       _safeZones = (useDemoSeed ?? !AppConfig.isLiveBackendConfigured)
           ? Map<String, SafeZoneConfig>.from(initialSafeZones)
           : <String, SafeZoneConfig>{},
       _notifications = (useDemoSeed ?? !AppConfig.isLiveBackendConfigured)
           ? List<FamilyNotificationItem>.from(initialNotifications)
           : <FamilyNotificationItem>[],
       _supportReports = (useDemoSeed ?? !AppConfig.isLiveBackendConfigured)
           ? List<SupportReportItem>.from(initialSupportReports)
           : <SupportReportItem>[],
       _broadcasts = (useDemoSeed ?? !AppConfig.isLiveBackendConfigured)
           ? List<PlatformBroadcastItem>.from(initialBroadcasts)
           : <PlatformBroadcastItem>[] {
    if (socketService != null) {
      _lowStockSub = socketService.lowStockAlertStream.listen((evt) {
        pushNotification(
          FamilyNotificationItem(
            id: 'notif_low_${evt.reminderId}_${DateTime.now().millisecondsSinceEpoch}',
            elderId: evt.elderId.isNotEmpty ? evt.elderId : _selectedElderId,
            category: FamilyNotificationCategory.meds,
            titleAr: '${evt.title} أوشك على النفاد',
            titleEn: '${evt.title} Running Low',
            subtitleAr:
                'متبقي ${evt.remainingPills} حبات فقط · يُنصح بتجديد العبوة قريباً',
            subtitleEn:
                'Only ${evt.remainingPills} pills remaining · Refill recommended soon',
            timeLabelAr: 'الآن',
            timeLabelEn: 'Just now',
            isToday: true,
            targetScreen: 'reminders',
            referenceId: evt.reminderId,
          ),
        );
      });
      _linkReqSub = socketService.linkRequestStream.listen((evt) {
        final status = CaregiverRequestStatus.values.firstWhere(
          (s) => s.name == evt.status.toLowerCase(),
          orElse: () => CaregiverRequestStatus.pending,
        );
        final exists = _requests.any((r) => r.requestId == evt.requestId);
        if (exists) {
          _publishRequests([
            for (final r in _requests)
              if (r.requestId == evt.requestId) r.copyWith(status: status) else r,
          ]);
        } else if (evt.requestId.isNotEmpty) {
          _publishRequests([
            CaregiverRequestEntity(
              requestId: evt.requestId,
              caregiverName: evt.caregiverName ?? 'فرد من العائلة',
              role: evt.role ?? 'فرد من العائلة',
              phone: evt.phone ?? '',
              requestedAt: DateTime.now(),
              status: status,
            ),
            ..._requests,
          ]);
        }
        if (status == CaregiverRequestStatus.approved &&
            _apiClient.isLiveConfigured) {
          unawaited(hydrateLinkedElders());
          if (evt.elderId != null && evt.elderId!.isNotEmpty) {
            unawaited(hydrateEmergencyContacts(evt.elderId!));
          }
        }
      });
      _elderStatusSub = socketService.elderStatusStream.listen((evt) {
        final moodLabelAr = switch (evt.mood?.toLowerCase()) {
          'happy' || 'good' => 'بخير والحمد لله',
          'okay' || 'neutral' => 'متوسط',
          'tired' || 'unwell' => 'يشعر ببعض التعب',
          _ => 'تحديث حالة جديد',
        };
        final moodLabelEn = switch (evt.mood?.toLowerCase()) {
          'happy' || 'good' => 'Feeling Good',
          'okay' || 'neutral' => 'Feeling Okay',
          'tired' || 'unwell' => 'Feeling Tired',
          _ => 'Status Updated',
        };
        if (evt.mood != null && evt.mood!.isNotEmpty) {
          pushNotification(
            FamilyNotificationItem(
              id: 'notif_checkin_${evt.elderId}_${evt.timestamp.millisecondsSinceEpoch}',
              elderId: evt.elderId,
              category: FamilyNotificationCategory.daily,
              titleAr: 'طمأنينة اليوم: $moodLabelAr',
              titleEn: 'Daily Check-In: $moodLabelEn',
              subtitleAr: evt.waterCups != null || evt.walkingMinutes != null
                  ? 'شرب ${evt.waterCups ?? 0} أكواب ماء ومشى ${evt.walkingMinutes ?? 0} دقيقة'
                  : 'تم إرسال الطمأنينة اليومية بنجاح',
              subtitleEn: evt.waterCups != null || evt.walkingMinutes != null
                  ? 'Drank ${evt.waterCups ?? 0} cups of water & walked ${evt.walkingMinutes ?? 0} min'
                  : 'Daily check-in received',
              timeLabelAr: 'الآن',
              timeLabelEn: 'Just now',
              isToday: true,
              targetScreen: 'overview',
            ),
          );
        }
        final existingZone = _safeZones[evt.elderId];
        if (existingZone != null) {
          _safeZones = Map<String, SafeZoneConfig>.unmodifiable({
            ..._safeZones,
            evt.elderId: existingZone.copyWith(
              lastSeenAr: 'آخر نشاط: الآن',
              lastSeenEn: 'Last active: Just now',
            ),
          });
          if (!_safeZoneController.isClosed) {
            _safeZoneController.add(_safeZones);
          }
        }
      });
    }
  }

  static const _kMedicalProfilesKey = 'rafiq_offline_medical_profiles_v1';

  final SharedPreferences? _prefs;
  final RafiqApiClient _apiClient;
  final bool _useDemoSeed;

  List<EmergencyContactEntity> _contacts;
  List<CaregiverRequestEntity> _requests;
  List<LinkedElderEntity> _elders;
  String _selectedElderId;
  Map<String, SeniorMedicalProfile> _medicalProfiles;
  Map<String, SafeZoneConfig> _safeZones;
  FamilySharingPermissions _permissions = const FamilySharingPermissions();
  List<FamilyNotificationItem> _notifications;
  List<SupportReportItem> _supportReports;
  List<PlatformBroadcastItem> _broadcasts;

  StreamSubscription<LowStockAlertEvent>? _lowStockSub;
  StreamSubscription<LinkRequestSocketEvent>? _linkReqSub;
  StreamSubscription<ElderStatusUpdate>? _elderStatusSub;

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
  final StreamController<List<SupportReportItem>> _supportReportsController =
      StreamController<List<SupportReportItem>>.broadcast(sync: true);
  final StreamController<List<PlatformBroadcastItem>> _broadcastsController =
      StreamController<List<PlatformBroadcastItem>>.broadcast(sync: true);
  final StreamController<String> _syncErrorController =
      StreamController<String>.broadcast(sync: true);

  Stream<String> watchSyncErrors() => _syncErrorController.stream;

  void _emitSyncError(String message) {
    if (!_syncErrorController.isClosed) {
      _syncErrorController.add(message);
    }
  }

  static Map<String, SeniorMedicalProfile> _loadCachedMedicalProfiles(
    SharedPreferences? prefs, {
    required bool useDemoSeed,
  }) {
    final base = useDemoSeed
        ? Map<String, SeniorMedicalProfile>.from(initialMedicalProfiles)
        : <String, SeniorMedicalProfile>{};
    if (prefs == null) return base;
    try {
      final raw = prefs.getString(_kMedicalProfilesKey);
      if (raw == null || raw.isEmpty) return base;
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        decoded.forEach((key, value) {
          if (value is Map) {
            final parsed = SeniorMedicalProfile.fromJson(
              value.map((k, v) => MapEntry(k.toString(), v)),
            );
            base[key.toString()] = parsed;
          }
        });
      }
    } catch (_) {
      // Fallback to canonical seeded profiles when cache is corrupted.
    }
    return base;
  }

  Future<void> _persistMedicalProfiles() async {
    final prefs = _prefs;
    if (prefs == null) return;
    final payload = <String, dynamic>{
      for (final entry in _medicalProfiles.entries)
        entry.key: entry.value.toJson(),
    };
    await prefs.setString(_kMedicalProfilesKey, jsonEncode(payload));
  }

  static const List<EmergencyContactEntity> initialContacts = [
    EmergencyContactEntity(
      contactId: 'contact_fatima',
      elderId: 'elder_nadia',
      name: 'فاطمة',
      relation: 'الابنة',
      phone: '+20 10 1234 5678',
      priorityOrder: 1,
      isEmergencyContact: true,
    ),
    EmergencyContactEntity(
      contactId: 'contact_tarek',
      elderId: 'elder_nadia',
      name: 'طارق',
      relation: 'الابن',
      phone: '+20 11 9876 5432',
      priorityOrder: 2,
      isEmergencyContact: true,
    ),
    EmergencyContactEntity(
      contactId: 'contact_mona',
      elderId: 'elder_nadia',
      name: 'منى',
      relation: 'الابنة',
      phone: '+20 12 3456 7890',
      priorityOrder: 3,
      isEmergencyContact: true,
    ),
  ];

  static final List<CaregiverRequestEntity> initialRequests = [
    CaregiverRequestEntity(
      requestId: 'req_tarek_nadia',
      caregiverName: 'طارق حسن',
      role: 'الابن',
      phone: '+20 11 5544 3322',
      requestedAt: DateTime(2026, 10, 23, 9, 15),
      status: CaregiverRequestStatus.pending,
    ),
  ];

  static const List<LinkedElderEntity> initialElders = [
    LinkedElderEntity(
      elderId: 'elder_nadia',
      name: 'الحجة نادية سعيد',
      age: 69,
      relationAr: 'الأم',
      relationEn: 'Mother',
      conditionsAr: 'ارتفاع ضغط الدم · السكري',
      conditionsEn: 'Hypertension · Diabetes',
      initials: 'ن.س',
      homeAddress: 'العجمي (البيطاش)، الإسكندرية',
      phone: '0100 123 4567',
      pairingCode: '482916',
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
      homeAddress: 'سموحة، الإسكندرية',
      phone: '0100 998 8776',
      pairingCode: '710425',
    ),
    LinkedElderEntity(
      elderId: 'elder_soad',
      name: 'سعاد محمود',
      age: 78,
      relationAr: 'الجدة',
      relationEn: 'Grandmother',
      conditionsAr: 'ضعف الإبصار · الضغط',
      conditionsEn: 'Low Vision · Hypertension',
      initials: 'س.م',
      homeAddress: 'محطة الرمل، الإسكندرية',
      phone: '0100 554 3321',
      pairingCode: '339081',
    ),
  ];

  static const Map<String, SeniorMedicalProfile> initialMedicalProfiles = {
    'elder_nadia': SeniorMedicalProfile(
      elderId: 'elder_nadia',
      bloodType: 'O+',
      allergies: ['البنسلين (Penicillin)'],
      allergyItems: [
        AllergyItem(
          name: 'البنسلين (Penicillin)',
          severity: AllergySeverity.high,
          noteAr: 'يُمنع إعطاء أي مضاد يحتوي على البنسلين',
          noteEn: 'Avoid all penicillin-based antibiotics',
        ),
      ],
      chronicConditions: ['السكري (النوع 2)', 'ارتفاع ضغط الدم'],
      doctorName: 'د. كريم منصور',
      doctorSpecialty: 'استشاري قلب وباطنة · مستشفى العجمي النموذجي',
      doctorPhone: '0100-456-7890',
      doctors: [
        TreatingDoctorItem(
          doctorId: 'doc_karim',
          name: 'د. كريم منصور',
          specialty: 'استشاري قلب وباطنة · مستشفى العجمي النموذجي',
          phone: '0100-456-7890',
          isPrimary: true,
        ),
      ],
      careProfile: AccessibilityCareProfile.largeTextVoice,
      birthDateAr: 'مواليد 14 مايو 1957',
      birthDateEn: 'Born May 14, 1957',
      emergencyNotes:
          'تحمل جهاز قياس سكر منزلي. عند الهبوط يُعطى عصير محلى قبل النقل.',
      updatedAtAr: 'آخر تحديث: اليوم · بواسطة فاطمة حسن',
      updatedAtEn: 'Last updated: Today · by Fatima Hassan',
    ),
    'elder_kamal': SeniorMedicalProfile(
      elderId: 'elder_kamal',
      bloodType: 'A+',
      allergies: ['السلفا (Sulfa)'],
      allergyItems: [
        AllergyItem(
          name: 'السلفا (Sulfa)',
          severity: AllergySeverity.moderate,
          noteAr: 'حساسية متوسطة من مركبات السلفا',
          noteEn: 'Moderate reaction to sulfa drugs',
        ),
      ],
      chronicConditions: ['قصور الشريان التاجي'],
      doctorName: 'د. سلمى عبد العزيز',
      doctorSpecialty: 'استشاري أمراض القلب · مستشفى الأمل التخصصي',
      doctorPhone: '+20 102 334 5566',
      doctors: [
        TreatingDoctorItem(
          doctorId: 'doc_salma',
          name: 'د. سلمى عبد العزيز',
          specialty: 'استشاري أمراض القلب · مستشفى الأمل التخصصي',
          phone: '+20 102 334 5566',
          isPrimary: true,
        ),
      ],
      careProfile: AccessibilityCareProfile.hearingImpairment,
      birthDateAr: 'مواليد 8 مارس 1955',
      birthDateEn: 'Born Mar 8, 1955',
      emergencyNotes: 'يتناول أسبرين يومياً 81 ملغ · تنبيهات اهتزاز قوية.',
      updatedAtAr: 'آخر تحديث: منذ يومين · بواسطة طارق حسن',
      updatedAtEn: 'Last updated: 2 days ago · by Tarek Hassan',
    ),
    'elder_soad': SeniorMedicalProfile(
      elderId: 'elder_soad',
      bloodType: 'B+',
      allergies: ['الأسبرين (Aspirin)'],
      allergyItems: [
        AllergyItem(
          name: 'الأسبرين (Aspirin)',
          severity: AllergySeverity.high,
          noteAr: 'يسبب حساسية معدية شديدة',
          noteEn: 'Severe gastric sensitivity',
        ),
      ],
      chronicConditions: ['ارتفاع ضغط الدم', 'خشونة المفاصل'],
      doctorName: 'د. هالة الشريف',
      doctorSpecialty: 'استشاري باطنة · مركز النور الطبي',
      doctorPhone: '+20 101 889 7700',
      doctors: [
        TreatingDoctorItem(
          doctorId: 'doc_hala',
          name: 'د. هالة الشريف',
          specialty: 'استشاري باطنة · مركز النور الطبي',
          phone: '+20 101 889 7700',
          isPrimary: true,
        ),
      ],
      careProfile: AccessibilityCareProfile.lowVision,
      birthDateAr: 'مواليد 20 أغسطس 1948',
      birthDateEn: 'Born Aug 20, 1948',
      emergencyNotes: 'يفضل تفعيل وضع التباين العالي وقارئ الشاشة.',
      updatedAtAr: 'آخر تحديث: أمس · بواسطة منى حسن',
      updatedAtEn: 'Last updated: Yesterday · by Mona Hassan',
    ),
  };

  static const Map<String, SafeZoneConfig> initialSafeZones = {
    'elder_nadia': SafeZoneConfig(
      elderId: 'elder_nadia',
      homeAddress: 'العجمي (البيطاش)، الإسكندرية',
      centerLat: 31.0950,
      centerLng: 29.7610,
      lastSeenAr: 'آخر نشاط: قبل 12 دقيقة',
      lastSeenEn: 'Last active: 12 min ago',
    ),
    'elder_kamal': SafeZoneConfig(
      elderId: 'elder_kamal',
      homeAddress: 'سموحة، الإسكندرية',
      centerLat: 31.2156,
      centerLng: 29.9553,
      lastSeenAr: 'آخر نشاط: قبل 25 دقيقة',
      lastSeenEn: 'Last active: 25 min ago',
    ),
    'elder_soad': SafeZoneConfig(
      elderId: 'elder_soad',
      homeAddress: 'محطة الرمل، الإسكندرية',
      centerLat: 31.2001,
      centerLng: 29.9187,
      lastSeenAr: 'آخر نشاط: قبل ساعة',
      lastSeenEn: 'Last active: 1 hr ago',
    ),
  };

  static const List<FamilyNotificationItem> initialNotifications = [
    FamilyNotificationItem(
      id: 'notif_sos_nadia',
      elderId: 'elder_nadia',
      category: FamilyNotificationCategory.sos,
      titleAr: 'تنبيه طوارئ نشط · الحجة نادية سعيد',
      titleEn: 'Active SOS Alert · Nadia Saeed',
      subtitleAr: 'ضغطت الوالدة على زر المساعدة من المنزل (العجمي، البيطاش)',
      subtitleEn: 'Help button pressed from home (Al-Agami, Al-Bitash)',
      timeLabelAr: '09:45 ص',
      timeLabelEn: '09:45 AM',
      isToday: true,
      isCritical: true,
      targetScreen: 'sos',
      referenceId: 'alert_nadia_0945',
    ),
    FamilyNotificationItem(
      id: 'notif_low_stock_metformin',
      elderId: 'elder_nadia',
      category: FamilyNotificationCategory.meds,
      titleAr: 'ميتفورمين أوشك على النفاد',
      titleEn: 'Metformin Running Low',
      subtitleAr: 'متبقي 4 حبات فقط · يُنصح بتجديد العبوة قبل الغد',
      subtitleEn: 'Only 4 pills remaining · Refill recommended soon',
      timeLabelAr: '09:10 ص',
      timeLabelEn: '09:10 AM',
      isToday: true,
      targetScreen: 'reminders',
      referenceId: 'rem_metformin_noon',
    ),
    FamilyNotificationItem(
      id: 'notif_morning_med_done',
      elderId: 'elder_nadia',
      category: FamilyNotificationCategory.meds,
      titleAr: 'تم تناول أملوديبين (حبة الصباح)',
      titleEn: 'Amlodipine (Morning Pill) Taken',
      subtitleAr: 'سجّلت الحجة نادية سعيد الجرعة في الموعد المحدد ✓',
      subtitleEn: 'Logged on time by Nadia Saeed ✓',
      timeLabelAr: '08:05 ص',
      timeLabelEn: '08:05 AM',
      isToday: true,
      isRead: true,
      targetScreen: 'reminders',
      referenceId: 'rem_amlodipine',
    ),
    FamilyNotificationItem(
      id: 'notif_checkin_good',
      elderId: 'elder_nadia',
      category: FamilyNotificationCategory.daily,
      titleAr: 'طمأنينة الصباح: بخير والحمد لله',
      titleEn: 'Morning Check-In: Feeling Good',
      subtitleAr: 'شربت 6 أكواب ماء وتمرّنت لمدة 15 دقيقة اليوم',
      subtitleEn: 'Drank 6 cups of water and walked 15 minutes today',
      timeLabelAr: 'أمس · 08:30 م',
      timeLabelEn: 'Yesterday · 08:30 PM',
      isToday: false,
      isRead: true,
      targetScreen: 'weekly_report',
    ),
  ];

  static final List<SupportReportItem> initialSupportReports = [
    SupportReportItem(
      reportId: 'RPT-201',
      category: SupportReportCategory.linking,
      description: 'ربط الحساب (كود الدعوة) لم يظهر فوراً في أول محاولة.',
      status: SupportReportStatus.resolved,
      createdAt: DateTime(2026, 10, 20, 14, 0),
    ),
  ];

  static const List<PlatformBroadcastItem> initialBroadcasts = [
    PlatformBroadcastItem(
      broadcastId: 'brd_welcome_v5',
      titleAr: 'تحديث منصة رفيق',
      titleEn: 'Rafiq Platform Update',
      messageAr:
          'البطاقة الطبية أصبحت تعمل الآن بدون إنترنت بالكامل مع القراءة الصوتية المباشرة.',
      messageEn:
          'Your Medical Card now works 100% offline with instant voice read-aloud.',
      targetAudience: BroadcastAudience.all,
      severity: BroadcastSeverity.info,
    ),
  ];

  // =========================================================================
  // Live Hydration & Logout Reset
  // =========================================================================

  Future<void> hydrateLinkedElders() async {
    if (!_apiClient.isLiveConfigured) return;
    final res = await _apiClient.fetchLinkedElders();
    res.fold(
      onSuccess: (json) {
        final raw =
            json['elders'] ?? json['items'] ?? json['data'] ?? const [];
        if (raw is List) {
          final parsed = raw
              .whereType<Map>()
              .map(
                (m) => LinkedElderEntity.fromJson(
                  m.map((k, v) => MapEntry(k.toString(), v)),
                ),
              )
              .where((e) => e.elderId.isNotEmpty)
              .toList(growable: false);
          _elders = List<LinkedElderEntity>.unmodifiable(parsed);
          if (!_eldersController.isClosed) {
            _eldersController.add(_elders);
          }
          if (_elders.isNotEmpty &&
              !_elders.any((e) => e.elderId == _selectedElderId)) {
            _selectedElderId = _elders.first.elderId;
            if (!_selectedElderController.isClosed) {
              _selectedElderController.add(_selectedElderId);
            }
          }
        }
      },
      onFailure: (f) => _emitSyncError(f.message),
    );
  }

  Future<void> hydrateEmergencyContacts(String elderId) async {
    if (!_apiClient.isLiveConfigured || elderId.isEmpty) return;
    final res = await _apiClient.fetchEmergencyContacts(elderId);
    res.fold(
      onSuccess: (json) {
        final raw =
            json['contacts'] ??
            json['emergency_contacts'] ??
            json['items'] ??
            json['data'] ??
            const [];
        if (raw is List) {
          final parsed = raw
              .whereType<Map>()
              .map(
                (m) => EmergencyContactEntity.fromJson(
                  m.map((k, v) => MapEntry(k.toString(), v)),
                ).copyWith(elderId: elderId),
              )
              .where((c) => c.contactId.isNotEmpty)
              .toList();
          parsed.sort((a, b) => a.priorityOrder.compareTo(b.priorityOrder));
          _publishContacts(parsed);
        }
      },
      onFailure: (f) => _emitSyncError(f.message),
    );
  }

  Future<void> hydrateMedicalCard(String elderId) async {
    if (!_apiClient.isLiveConfigured || elderId.isEmpty) return;
    final res = await _apiClient.fetchMedicalCard(elderId);
    res.fold(
      onSuccess: (json) {
        final obj = json['medical_card'] is Map
            ? (json['medical_card'] as Map).map(
                (k, v) => MapEntry(k.toString(), v),
              )
            : json;
        if (obj.isEmpty) return;
        final parsed = SeniorMedicalProfile.fromJson({
          ...obj,
          'elder_id': elderId,
        });
        _medicalProfiles = Map<String, SeniorMedicalProfile>.unmodifiable({
          ..._medicalProfiles,
          elderId: parsed,
        });
        if (!_medicalController.isClosed) {
          _medicalController.add(_medicalProfiles);
        }
        unawaited(_persistMedicalProfiles());
      },
      onFailure: (_) {},
    );
  }

  Future<void> hydrateHomeAddress(String elderId) async {
    if (!_apiClient.isLiveConfigured || elderId.isEmpty) return;
    final res = await _apiClient.fetchHomeAddress(elderId);
    res.fold(
      onSuccess: (json) {
        if (json.isEmpty) return;
        final zone = SafeZoneConfig.fromJson({...json, 'elder_id': elderId});
        if (zone.homeAddress.isEmpty) return;
        _safeZones = Map<String, SafeZoneConfig>.unmodifiable({
          ..._safeZones,
          elderId: zone,
        });
        if (!_safeZoneController.isClosed) {
          _safeZoneController.add(_safeZones);
        }
      },
      onFailure: (_) {},
    );
  }

  Future<void> hydratePermissions({String? elderId}) async {
    if (!_apiClient.isLiveConfigured) return;
    final res = await _apiClient.fetchFamilyPermissions(elderId: elderId);
    res.fold(
      onSuccess: (json) {
        if (json.isEmpty) return;
        final obj = json['permissions'] is Map
            ? (json['permissions'] as Map).map(
                (k, v) => MapEntry(k.toString(), v),
              )
            : json;
        _permissions = FamilySharingPermissions.fromJson(obj);
        if (!_permissionsController.isClosed) {
          _permissionsController.add(_permissions);
        }
      },
      onFailure: (_) {},
    );
  }

  Future<void> hydrateNotifications(
    String elderId, {
    String category = 'all',
  }) async {
    if (!_apiClient.isLiveConfigured || elderId.isEmpty) return;
    final res = await _apiClient.fetchNotifications(
      elderId: elderId,
      category: category,
    );
    res.fold(
      onSuccess: (json) {
        final raw =
            json['notifications'] ?? json['items'] ?? json['data'] ?? const [];
        if (raw is List) {
          final parsed = raw
              .whereType<Map>()
              .map(
                (m) => FamilyNotificationItem.fromJson(
                  m.map((k, v) => MapEntry(k.toString(), v)),
                ),
              )
              .where((n) => n.id.isNotEmpty)
              .toList(growable: false);
          _notifications = List<FamilyNotificationItem>.unmodifiable(parsed);
          if (!_notificationsController.isClosed) {
            _notificationsController.add(_notifications);
          }
        }
      },
      onFailure: (_) {},
    );
  }

  Future<void> hydrateBroadcasts() async {
    if (!_apiClient.isLiveConfigured) return;
    final res = await _apiClient.fetchActiveBroadcasts();
    res.fold(
      onSuccess: (json) {
        final raw =
            json['broadcasts'] ?? json['items'] ?? json['data'] ?? const [];
        if (raw is List) {
          final parsed = raw
              .whereType<Map>()
              .map(
                (m) => PlatformBroadcastItem.fromJson(
                  m.map((k, v) => MapEntry(k.toString(), v)),
                ),
              )
              .where((b) => b.broadcastId.isNotEmpty)
              .toList(growable: false);
          _broadcasts = List<PlatformBroadcastItem>.unmodifiable(parsed);
          if (!_broadcastsController.isClosed) {
            _broadcastsController.add(_broadcasts);
          }
        }
      },
      onFailure: (_) {},
    );
  }

  Future<void> hydrateAllForElder(String elderId) async {
    if (!_apiClient.isLiveConfigured || elderId.isEmpty) return;
    await Future.wait([
      hydrateEmergencyContacts(elderId),
      hydrateMedicalCard(elderId),
      hydrateHomeAddress(elderId),
      hydratePermissions(elderId: elderId),
      hydrateNotifications(elderId),
      hydrateBroadcasts(),
    ]);
  }

  Future<void> resetForLogout() async {
    await _prefs?.remove(_kMedicalProfilesKey);
    _contacts = _useDemoSeed
        ? List<EmergencyContactEntity>.from(initialContacts)
        : const [];
    _requests = _useDemoSeed
        ? List<CaregiverRequestEntity>.from(initialRequests)
        : const [];
    _elders = _useDemoSeed
        ? List<LinkedElderEntity>.from(initialElders)
        : const [];
    _selectedElderId = _useDemoSeed ? 'elder_nadia' : '';
    _medicalProfiles = _useDemoSeed
        ? Map<String, SeniorMedicalProfile>.from(initialMedicalProfiles)
        : const {};
    _safeZones = _useDemoSeed
        ? Map<String, SafeZoneConfig>.from(initialSafeZones)
        : const {};
    _permissions = const FamilySharingPermissions();
    _notifications = _useDemoSeed
        ? List<FamilyNotificationItem>.from(initialNotifications)
        : const [];
    _supportReports = _useDemoSeed
        ? List<SupportReportItem>.from(initialSupportReports)
        : const [];
    _broadcasts = _useDemoSeed
        ? List<PlatformBroadcastItem>.from(initialBroadcasts)
        : const [];

    if (!_contactsController.isClosed) _contactsController.add(_contacts);
    if (!_requestsController.isClosed) _requestsController.add(_requests);
    if (!_eldersController.isClosed) _eldersController.add(_elders);
    if (!_selectedElderController.isClosed) {
      _selectedElderController.add(_selectedElderId);
    }
    if (!_medicalController.isClosed) _medicalController.add(_medicalProfiles);
    if (!_safeZoneController.isClosed) _safeZoneController.add(_safeZones);
    if (!_permissionsController.isClosed) {
      _permissionsController.add(_permissions);
    }
    if (!_notificationsController.isClosed) {
      _notificationsController.add(_notifications);
    }
    if (!_supportReportsController.isClosed) {
      _supportReportsController.add(_supportReports);
    }
    if (!_broadcastsController.isClosed) _broadcastsController.add(_broadcasts);
  }

  // =========================================================================
  // Core FamilyRepository Contract
  // =========================================================================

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
    if (_apiClient.isLiveConfigured) {
      unawaited(hydrateAllForElder(elderId));
    }
  }

  String get _effectiveElderId =>
      _selectedElderId.isNotEmpty
          ? _selectedElderId
          : (_elders.isNotEmpty ? _elders.first.elderId : 'elder_nadia');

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
    final existingZone = _safeZones[elderId] ?? getSafeZone(elderId);
    updateSafeZone(existingZone.copyWith(homeAddress: trimmed));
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
    final elderId = _effectiveElderId;
    final localId = 'contact_${DateTime.now().microsecondsSinceEpoch}';
    final contact = EmergencyContactEntity(
      contactId: localId,
      elderId: elderId,
      name: trimmedName,
      relation: relation.trim(),
      phone: phone.trim(),
      priorityOrder: _contacts.length + 1,
      isEmergencyContact: isEmergencyContact,
    );
    _publishContacts([..._contacts, contact]);
    if (_apiClient.isLiveConfigured) {
      unawaited(
        _apiClient
            .createEmergencyContactRemote(
              elderId: elderId,
              payload: contact.toJson(),
            )
            .then((res) {
              res.fold(
                onSuccess: (json) {
                  final obj = json['contact'] is Map
                      ? (json['contact'] as Map).map(
                          (k, v) => MapEntry(k.toString(), v),
                        )
                      : json;
                  final serverId = (obj['contact_id'] ?? obj['id'])?.toString();
                  if (serverId != null &&
                      serverId.isNotEmpty &&
                      serverId != localId) {
                    _publishContacts([
                      for (final c in _contacts)
                        if (c.contactId == localId)
                          c.copyWith(contactId: serverId)
                        else
                          c,
                    ]);
                  }
                },
                onFailure: (f) => _emitSyncError(f.message),
              );
            }),
      );
    }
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
    if (_apiClient.isLiveConfigured) {
      final elderId = _effectiveElderId;
      final orderPayload = _contacts
          .map(
            (c) => {
              'contact_id': c.contactId,
              'priority_order': c.priorityOrder,
            },
          )
          .toList(growable: false);
      unawaited(
        _apiClient
            .reorderEmergencyContactsRemote(
              elderId: elderId,
              order: orderPayload,
            )
            .then((res) {
              res.fold(
                onSuccess: (_) {},
                onFailure: (f) => _emitSyncError(f.message),
              );
            }),
      );
    }
  }

  @override
  bool deleteContact(String contactId, {bool allowEmpty = false}) {
    final previous = List<EmergencyContactEntity>.from(_contacts);
    final remaining = _contacts.where((c) => c.contactId != contactId).toList();
    if (!allowEmpty && remaining.where((c) => c.isEmergencyContact).isEmpty) {
      _emitSyncError('لا يمكن حذف آخر جهة اتصال للطوارئ');
      return false;
    }
    _publishContacts(remaining);
    if (_apiClient.isLiveConfigured) {
      final target = previous
          .where((c) => c.contactId == contactId)
          .firstOrNull;
      final elderId = target?.elderId ?? _effectiveElderId;
      unawaited(
        _apiClient
            .deleteEmergencyContactRemote(
              elderId: elderId,
              contactId: contactId,
            )
            .then((res) {
              res.fold(
                onSuccess: (_) {},
                onFailure: (failure) {
                  // Revert optimistic deletion on 409 LAST_EMERGENCY_CONTACT /
                  // 409 CONTACT_HAS_SOS_HISTORY and surface bilingual message.
                  if (failure is ServerFailure && failure.statusCode == 409) {
                    _publishContacts(previous);
                  }
                  _emitSyncError(failure.message);
                },
              );
            }),
      );
    }
    return true;
  }

  @override
  bool revokeCaregiverAccess(String contactId) {
    return deleteContact(contactId, allowEmpty: false);
  }

  @override
  CaregiverRequestEntity submitLinkRequest({
    required String elderCodeOrPhone,
    required String caregiverName,
    required String role,
    required String phone,
  }) {
    final localId = 'req_${DateTime.now().microsecondsSinceEpoch}';
    final request = CaregiverRequestEntity(
      requestId: localId,
      caregiverName: caregiverName.trim().isEmpty
          ? 'فاطمة حسن'
          : caregiverName.trim(),
      role: role.trim().isEmpty ? 'الابنة' : role.trim(),
      phone: phone.trim().isEmpty ? '+20 100 234 5678' : phone.trim(),
      requestedAt: DateTime.now(),
      status: CaregiverRequestStatus.pending,
    );
    _publishRequests([request, ..._requests]);
    if (_apiClient.isLiveConfigured) {
      unawaited(
        _apiClient
            .createLinkRequestRemote(
              elderCodeOrPhone: elderCodeOrPhone,
              relation: request.role,
            )
            .then((res) {
              res.fold(
                onSuccess: (json) {
                  final serverId =
                      (json['request_id'] ?? json['link_id'] ?? json['id'])
                          ?.toString();
                  if (serverId != null &&
                      serverId.isNotEmpty &&
                      serverId != localId) {
                    _publishRequests([
                      for (final r in _requests)
                        if (r.requestId == localId)
                          CaregiverRequestEntity(
                            requestId: serverId,
                            caregiverName: r.caregiverName,
                            role: r.role,
                            phone: r.phone,
                            requestedAt: r.requestedAt,
                            status: r.status,
                          )
                        else
                          r,
                    ]);
                  }
                },
                onFailure: (f) => _emitSyncError(f.message),
              );
            }),
      );
    }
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
      if (!alreadyExists && !_apiClient.isLiveConfigured) {
        addContact(
          name: approved.caregiverName,
          relation: approved.role,
          phone: approved.phone,
          isEmergencyContact: true,
        );
      } else if (!alreadyExists && _apiClient.isLiveConfigured) {
        // Optimistically add locally; backend PATCH /api/family/link-request
        // atomically inserts the caregiver into emergency_contact.
        _publishContacts([
          ..._contacts,
          EmergencyContactEntity(
            contactId: 'contact_${DateTime.now().microsecondsSinceEpoch}',
            elderId: _effectiveElderId,
            name: approved.caregiverName,
            relation: approved.role,
            phone: approved.phone,
            priorityOrder: _contacts.length + 1,
            isEmergencyContact: true,
          ),
        ]);
      }
    }

    if (_apiClient.isLiveConfigured) {
      unawaited(
        _apiClient
            .respondLinkRequestRemote(requestId: requestId, status: 'approved')
            .then((res) {
              res.fold(
                onSuccess: (_) =>
                    unawaited(hydrateEmergencyContacts(_effectiveElderId)),
                onFailure: (f) => _emitSyncError(f.message),
              );
            }),
      );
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
    if (_apiClient.isLiveConfigured) {
      unawaited(
        _apiClient
            .respondLinkRequestRemote(requestId: requestId, status: 'declined')
            .then((res) {
              res.fold(
                onSuccess: (_) {},
                onFailure: (f) => _emitSyncError(f.message),
              );
            }),
      );
    }
  }

  @override
  Map<String, SeniorMedicalProfile> get currentMedicalProfiles =>
      Map.unmodifiable(_medicalProfiles);

  @override
  SeniorMedicalProfile getMedicalProfile(String elderId) {
    final resolvedId = elderId.isNotEmpty ? elderId : 'elder_nadia';
    return _medicalProfiles[resolvedId] ??
        (_medicalProfiles.isNotEmpty
            ? _medicalProfiles.values.first
            : SeniorMedicalProfile(
                elderId: resolvedId,
                bloodType: 'O+',
                chronicConditions: const [],
                emergencyNotes: '',
                updatedAtAr: '',
                updatedAtEn: '',
              ));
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
    unawaited(_persistMedicalProfiles());
    if (_apiClient.isLiveConfigured) {
      unawaited(
        _apiClient
            .updateMedicalCardRemote(
              elderId: profile.elderId,
              payload: profile.toJson(),
            )
            .then((res) {
              res.fold(
                onSuccess: (_) {},
                onFailure: (failure) {
                  // PR #5 currently returns 503 stub for PUT medical-card; keep
                  // local offline cache intact and emit non-fatal sync message.
                  if (failure is ServerFailure && failure.statusCode == 503) {
                    _emitSyncError(
                      'تم حفظ البطاقة الطبية محلياً (تحديث الخادم قيد التفعيل)',
                    );
                  } else {
                    _emitSyncError(failure.message);
                  }
                },
              );
            }),
      );
    }
  }

  @override
  Map<String, SafeZoneConfig> get currentSafeZones =>
      Map.unmodifiable(_safeZones);

  @override
  SafeZoneConfig getSafeZone(String elderId) {
    final resolvedId = elderId.isNotEmpty ? elderId : 'elder_nadia';
    return _safeZones[resolvedId] ??
        (_safeZones.isNotEmpty
            ? _safeZones.values.first
            : SafeZoneConfig(
                elderId: resolvedId,
                homeAddress: 'العجمي (البيطاش)، الإسكندرية',
                centerLat: 31.0950,
                centerLng: 29.7610,
              ));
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
    unawaited(
      _apiClient
          .updateHomeAddressRemote(
            elderId: config.elderId,
            homeAddress: config.homeAddress,
            lat: config.centerLat,
            lng: config.centerLng,
          )
          .then((res) {
            res.fold(
              onSuccess: (_) {},
              onFailure: (f) => _emitSyncError(f.message),
            );
          }),
    );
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
    if (_apiClient.isLiveConfigured) {
      unawaited(
        _apiClient
            .updateFamilyPermissionsRemote(
              elderId: _effectiveElderId,
              payload: next.toJson(),
            )
            .then((res) {
              res.fold(
                onSuccess: (_) {},
                onFailure: (f) => _emitSyncError(f.message),
              );
            }),
      );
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
    if (_apiClient.isLiveConfigured) {
      unawaited(
        _apiClient.markAllNotificationsReadRemote(elderId: _effectiveElderId),
      );
    }
  }

  @override
  List<SupportReportItem> get currentSupportReports =>
      List.unmodifiable(_supportReports);

  @override
  Stream<List<SupportReportItem>> watchSupportReports() =>
      _supportReportsController.stream;

  @override
  Future<SupportReportItem> submitSupportReport({
    required SupportReportCategory category,
    required String description,
  }) async {
    final trimmed = description.trim();
    final res = await _apiClient.submitSupportReport(
      category: category.name,
      description: trimmed,
    );
    var id = 'RPT-${202 + _supportReports.length}';
    AppFailure? remoteFailure;
    res.fold(
      onSuccess: (json) {
        final remoteId = (json['report_id'] ?? json['id'])?.toString();
        if (remoteId != null && remoteId.isNotEmpty) {
          id = remoteId;
        }
      },
      onFailure: (failure) {
        remoteFailure = failure;
      },
    );
    if (remoteFailure != null && _apiClient.isLiveConfigured) {
      throw remoteFailure!;
    }
    final item = SupportReportItem(
      reportId: id,
      category: category,
      description: trimmed,
      status: SupportReportStatus.pending,
      createdAt: DateTime.now(),
    );
    _supportReports = List<SupportReportItem>.unmodifiable([
      item,
      ..._supportReports,
    ]);
    if (!_supportReportsController.isClosed) {
      _supportReportsController.add(_supportReports);
    }
    return item;
  }

  @override
  List<PlatformBroadcastItem> get currentBroadcasts =>
      List.unmodifiable(_broadcasts);

  @override
  Stream<List<PlatformBroadcastItem>> watchBroadcasts() =>
      _broadcastsController.stream;

  @override
  void dismissBroadcast(String broadcastId) {
    _broadcasts = List<PlatformBroadcastItem>.unmodifiable([
      for (final b in _broadcasts)
        if (b.broadcastId == broadcastId) b.copyWith(isDismissed: true) else b,
    ]);
    if (!_broadcastsController.isClosed) {
      _broadcastsController.add(_broadcasts);
    }
  }

  @override
  void dispose() {
    _lowStockSub?.cancel();
    _linkReqSub?.cancel();
    _elderStatusSub?.cancel();
    _contactsController.close();
    _requestsController.close();
    _eldersController.close();
    _selectedElderController.close();
    _medicalController.close();
    _safeZoneController.close();
    _permissionsController.close();
    _notificationsController.close();
    _supportReportsController.close();
    _broadcastsController.close();
    _syncErrorController.close();
  }
}
