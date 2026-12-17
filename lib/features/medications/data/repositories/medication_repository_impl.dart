import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/error/app_failure.dart';
import '../../../../core/network/rafiq_api_client.dart';
import '../../../../core/realtime/socket_event_models.dart';
import '../../../../core/realtime/socket_service.dart';
import '../../../../core/utils/arabic_digits.dart';
import '../../domain/entities/reminder_entity.dart';
import '../../domain/repositories/medication_repository.dart';

class MedicationRepositoryImpl implements MedicationRepository {
  MedicationRepositoryImpl({
    RafiqApiClient? apiClient,
    SocketService? socketService,
    SharedPreferences? preferences,
    bool? useDemoSeed,
  }) : _apiClient = apiClient ?? RafiqApiClient(),
       _prefs = preferences,
       _useDemoSeed = useDemoSeed ?? !AppConfig.isLiveBackendConfigured,
       _items = _loadInitialItems(
         preferences: preferences,
         useDemoSeed: useDemoSeed ?? !AppConfig.isLiveBackendConfigured,
       ) {
    if (socketService != null) {
      _socketSub = socketService.reminderSyncedStream.listen((evt) {
        final incoming = ReminderEntity.fromJson(evt.payload);
        if (incoming.reminderId.isEmpty) return;
        applyRemoteUpsert(incoming);
      });
      _removedSub = socketService.reminderRemovedStream.listen((evt) {
        if (evt.reminderId.isEmpty) return;
        applyRemoteDelete(evt.reminderId);
      });
    }
  }

  static const _kOfflineRemindersKey = 'rafiq_offline_reminders_v1';

  final RafiqApiClient _apiClient;
  final SharedPreferences? _prefs;
  final bool _useDemoSeed;
  List<ReminderEntity> _items;
  StreamSubscription<ReminderSyncedEvent>? _socketSub;
  StreamSubscription<ReminderRemovedEvent>? _removedSub;

  // Synchronous broadcast stream guarantees every listening Cubit updates in
  // the same microtask with ZERO manual double-emits.
  final StreamController<List<ReminderEntity>> _controller =
      StreamController<List<ReminderEntity>>.broadcast(sync: true);
  final StreamController<String> _syncErrorController =
      StreamController<String>.broadcast(sync: true);

  static List<ReminderEntity> _loadInitialItems({
    required SharedPreferences? preferences,
    required bool useDemoSeed,
  }) {
    final cached = _readCachedReminders(preferences);
    if (cached.isNotEmpty) return cached;
    if (useDemoSeed) return List<ReminderEntity>.from(initialReminders);
    return <ReminderEntity>[];
  }

  static List<ReminderEntity> _readCachedReminders(SharedPreferences? prefs) {
    if (prefs == null) return const [];
    try {
      final raw = prefs.getString(_kOfflineRemindersKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map(
              (m) => ReminderEntity.fromJson(
                m.map((k, v) => MapEntry(k.toString(), v)),
              ),
            )
            .where((r) => r.reminderId.isNotEmpty)
            .toList(growable: false);
      }
    } catch (_) {
      // Ignore corrupted offline cache and fall back cleanly.
    }
    return const [];
  }

  Future<void> _persistOfflineCache() async {
    final prefs = _prefs;
    if (prefs == null) return;
    try {
      final encoded = jsonEncode(
        _items.map((r) => r.toJson()).toList(growable: false),
      );
      await prefs.setString(_kOfflineRemindersKey, encoded);
    } catch (_) {}
  }

  static final List<ReminderEntity> initialReminders = [
    ReminderEntity(
      reminderId: 'rem_amlodipine',
      elderId: 'elder_nadia',
      elderName: 'الحجة نادية سعيد',
      type: ReminderType.medication,
      title: 'أملوديبين (حبة الصباح)',
      scheduledTime: DateTime(2026, 10, 23, 8, 0),
      timeLabelAr: '8:00 ص',
      timeLabelEn: '8:00 AM',
      repeatPattern: 'يومياً',
      status: ReminderStatus.completed,
      completedAt: DateTime(2026, 10, 23, 8, 5),
      loggedBy: DoseLoggedBy.elder,
      dosage: '5 ملغ',
      instructions: 'مع الماء بعد الإفطار',
      durationDays: 30,
      startDate: DateTime(2026, 10, 1),
      remainingPills: 22,
    ),
    ReminderEntity(
      reminderId: 'rem_physio',
      elderId: 'elder_nadia',
      elderName: 'الحجة نادية سعيد',
      type: ReminderType.activity,
      title: 'تمارين العلاج الطبيعي',
      scheduledTime: DateTime(2026, 10, 23, 11, 30),
      timeLabelAr: '11:30 ص',
      timeLabelEn: '11:30 AM',
      repeatPattern: 'يومياً',
      status: ReminderStatus.skipped,
      dosage: '20 دقيقة',
      instructions: 'اتبع ورقة التمارين',
      durationDays: 14,
      startDate: DateTime(2026, 10, 10),
    ),
    ReminderEntity(
      reminderId: 'rem_metformin_noon',
      elderId: 'elder_nadia',
      elderName: 'الحجة نادية سعيد',
      type: ReminderType.medication,
      title: 'ميتفورمين (حبة السكر)',
      scheduledTime: DateTime(2026, 10, 23, 13, 30),
      timeLabelAr: '1:30 م',
      timeLabelEn: '1:30 PM',
      repeatPattern: 'يومياً',
      status: ReminderStatus.pending,
      dosage: '500 ملغ',
      instructions: 'حبة واحدة بعد الغداء مباشرة مع كوب ماء',
      durationDays: 30,
      startDate: DateTime(2026, 10, 1),
      remainingPills: 4,
    ),
    ReminderEntity(
      reminderId: 'rem_vitamin_d',
      elderId: 'elder_nadia',
      elderName: 'الحجة نادية سعيد',
      type: ReminderType.medication,
      title: 'فيتامين د',
      scheduledTime: DateTime(2026, 10, 23, 10, 0),
      timeLabelAr: '10:00 ص',
      timeLabelEn: '10:00 AM',
      repeatPattern: 'يومياً',
      status: ReminderStatus.completed,
      completedAt: DateTime(2026, 10, 23, 10, 5),
      loggedBy: DoseLoggedBy.elder,
      dosage: '1000 وحدة',
      instructions: 'كبسولة مع كوب ماء',
      durationDays: 30,
      startDate: DateTime(2026, 10, 1),
      remainingPills: 20,
      dosageForm: 'capsule',
    ),
    ReminderEntity(
      reminderId: 'rem_metformin_evening',
      elderId: 'elder_nadia',
      elderName: 'الحجة نادية سعيد',
      type: ReminderType.otherMedication,
      title: 'ميتفورمين المساء',
      scheduledTime: DateTime(2026, 10, 23, 20, 0),
      timeLabelAr: '8:00 م',
      timeLabelEn: '8:00 PM',
      repeatPattern: 'يومياً',
      status: ReminderStatus.pending,
      dosage: '500 ملغ',
      instructions: 'مع العشاء',
      durationDays: 30,
      startDate: DateTime(2026, 10, 1),
      remainingPills: 14,
    ),
    // Second linked elder (`كمال فاروق`) shown in Family Portal
    ReminderEntity(
      reminderId: 'rem_kamal_heart',
      elderId: 'elder_kamal',
      elderName: 'كمال فاروق',
      type: ReminderType.medication,
      title: 'دواء القلب الصباحي',
      scheduledTime: DateTime(2026, 10, 23, 8, 30),
      timeLabelAr: '8:30 ص',
      timeLabelEn: '8:30 AM',
      repeatPattern: 'يومياً',
      status: ReminderStatus.completed,
      completedAt: DateTime(2026, 10, 23, 8, 32),
      loggedBy: DoseLoggedBy.elder,
      dosage: '1 قرص',
      instructions: 'بعد الفطور',
      durationDays: 30,
      startDate: DateTime(2026, 10, 1),
      remainingPills: 18,
    ),
    ReminderEntity(
      reminderId: 'rem_kamal_aspirin',
      elderId: 'elder_kamal',
      elderName: 'كمال فاروق',
      type: ReminderType.medication,
      title: 'أسبرين 81 ملغ',
      scheduledTime: DateTime(2026, 10, 23, 14, 0),
      timeLabelAr: '2:00 م',
      timeLabelEn: '2:00 PM',
      repeatPattern: 'يومياً',
      status: ReminderStatus.pending,
      dosage: '81 ملغ',
      instructions: 'مع كوب ماء بعد الغداء',
      durationDays: 30,
      startDate: DateTime(2026, 10, 1),
      remainingPills: 24,
    ),
  ];

  @override
  List<ReminderEntity> get currentReminders => List.unmodifiable(_items);

  @override
  Stream<List<ReminderEntity>> watchReminders() => _controller.stream;

  @override
  Stream<String> watchSyncErrors() => _syncErrorController.stream;

  void _publish(List<ReminderEntity> next, {bool persistCache = true}) {
    _items = List<ReminderEntity>.unmodifiable(next);
    if (!_controller.isClosed) {
      _controller.add(_items);
    }
    if (persistCache) {
      unawaited(_persistOfflineCache());
    }
  }

  void _emitSyncError(String message) {
    if (!_syncErrorController.isClosed) {
      _syncErrorController.add(message);
    }
  }

  void _reportRemoteResult(Result<bool> result) {
    result.fold(
      onSuccess: (_) {},
      onFailure: (failure) => _emitSyncError(failure.message),
    );
  }

  /// Applies a remote Socket.io / AI server update locally WITHOUT emitting any HTTP call.
  void applyRemoteUpsert(ReminderEntity incoming) {
    if (incoming.reminderId.isEmpty) return;
    final exists = _items.any((r) => r.reminderId == incoming.reminderId);
    if (exists) {
      _publish([
        for (final r in _items)
          if (r.reminderId == incoming.reminderId) incoming else r,
      ]);
    } else {
      _publish([..._items, incoming]);
    }
  }

  /// Applies a remote Socket.io delete locally WITHOUT emitting any HTTP call.
  void applyRemoteDelete(String reminderId) {
    if (reminderId.isEmpty) return;
    _publish(_items.where((r) => r.reminderId != reminderId).toList());
  }

  /// Applies a remote dose status update locally (used when Node already executed
  /// `LOG_DOSE` inside `POST /api/voice/interact`) with ZERO duplicate HTTP calls.
  void applyRemoteDoseLogged(
    String reminderId, {
    int? remainingPills,
    DoseLoggedBy actor = DoseLoggedBy.elder,
  }) {
    _publish([
      for (final rem in _items)
        if (rem.reminderId == reminderId)
          rem.copyWith(
            status: ReminderStatus.completed,
            completedAt: DateTime.now(),
            loggedBy: actor,
            remainingPills:
                remainingPills ??
                (rem.remainingPills != null &&
                        !rem.isCompleted &&
                        rem.remainingPills! > 0
                    ? rem.remainingPills! - 1
                    : rem.remainingPills),
          )
        else
          rem,
    ]);
  }

  /// Live hydration from `GET /api/reminders?elder_id=&date=`.
  Future<void> hydrate({required String elderId, String? date}) async {
    if (!_apiClient.isLiveConfigured || elderId.isEmpty) return;
    final res = await _apiClient.fetchReminders(elderId: elderId, date: date);
    res.fold(
      onSuccess: (json) {
        final rawList =
            json['reminders'] ?? json['items'] ?? json['data'] ?? const [];
        if (rawList is List) {
          final fetched = rawList
              .whereType<Map>()
              .map(
                (m) => ReminderEntity.fromJson(
                  m.map((k, v) => MapEntry(k.toString(), v)),
                ),
              )
              .where((r) => r.reminderId.isNotEmpty)
              .toList(growable: false);
          final others = _items.where((r) => r.elderId != elderId).toList();
          _publish([...others, ...fetched]);
        }
      },
      onFailure: (failure) => _emitSyncError(failure.message),
    );
  }

  /// Clears user data on logout.
  Future<void> resetForLogout() async {
    await _prefs?.remove(_kOfflineRemindersKey);
    _publish(
      _useDemoSeed ? List<ReminderEntity>.from(initialReminders) : const [],
      persistCache: false,
    );
  }

  @override
  void toggleStatus(
    String reminderId, {
    DoseLoggedBy actor = DoseLoggedBy.elder,
    String? actorName,
  }) {
    final target = _items.where((r) => r.reminderId == reminderId).firstOrNull;
    if (target == null) return;
    final nextStatus = target.isCompleted
        ? ReminderStatus.pending
        : ReminderStatus.completed;
    setStatus(reminderId, nextStatus, actor: actor, actorName: actorName);
  }

  @override
  void setStatus(
    String reminderId,
    ReminderStatus newStatus, {
    DoseLoggedBy actor = DoseLoggedBy.elder,
    String? actorName,
  }) {
    ReminderEntity? updatedItem;
    _publish([
      for (final rem in _items)
        if (rem.reminderId == reminderId)
          updatedItem = () {
            var nextStock = rem.remainingPills;
            if (nextStock != null) {
              if (!rem.isCompleted &&
                  newStatus == ReminderStatus.completed &&
                  nextStock > 0) {
                nextStock = nextStock - 1;
              } else if (rem.isCompleted &&
                  newStatus != ReminderStatus.completed) {
                nextStock = nextStock + 1;
              }
            }
            return newStatus == ReminderStatus.completed
                ? rem.copyWith(
                    status: newStatus,
                    completedAt: DateTime.now(),
                    loggedBy: actor,
                    loggedByName: actorName,
                    remainingPills: nextStock,
                  )
                : rem.copyWith(
                    status: newStatus,
                    clearCompletedAt: true,
                    clearLoggedBy: true,
                    remainingPills: nextStock,
                  );
          }()
        else
          rem,
    ]);

    if (updatedItem != null) {
      final item = updatedItem;
      unawaited(
        _apiClient
            .notifyFamilyDoseLogged(
              reminderId: item.reminderId,
              elderId: item.elderId,
              title: item.title,
              status: newStatus.name,
              loggedBy: actor.name,
              loggedByName: actorName,
            )
            .then(_reportRemoteResult),
      );
    }
  }

  @override
  String? logDoseByMedicationName(
    String? medicationQuery, {
    String elderId = 'elder_nadia',
  }) {
    final elderItems = _items.where((r) => r.elderId == elderId).toList();
    if (elderItems.isEmpty) return null;

    final normalizedQuery = ArabicDigits.normalizeArabicSearch(
      medicationQuery ?? '',
    );
    ReminderEntity? matched;

    if (normalizedQuery.isNotEmpty) {
      for (final rem in elderItems) {
        final normTitle = ArabicDigits.normalizeArabicSearch(rem.title);
        if (normTitle.contains(normalizedQuery) ||
            normalizedQuery.contains(normTitle)) {
          matched = rem;
          break;
        }
      }
      if (matched == null) {
        final tokens = normalizedQuery
            .split(RegExp(r'\s+'))
            .where((t) => t.length >= 3)
            .toList();
        for (final rem in elderItems) {
          final normTitle = ArabicDigits.normalizeArabicSearch(rem.title);
          if (tokens.isNotEmpty && tokens.every(normTitle.contains)) {
            matched = rem;
            break;
          }
        }
      }
      if (matched == null) return null;
    } else {
      matched =
          elderItems
              .where(
                (r) =>
                    r.isPending &&
                    (r.type == ReminderType.medication ||
                        r.type == ReminderType.otherMedication),
              )
              .firstOrNull ??
          elderItems.where((r) => r.isPending).firstOrNull;
    }

    if (matched == null) return null;
    setStatus(
      matched.reminderId,
      ReminderStatus.completed,
      actor: DoseLoggedBy.elder,
    );
    return matched.title;
  }

  @override
  void refillStock(String reminderId, {int addCount = 30}) {
    ReminderEntity? refilled;
    _publish([
      for (final rem in _items)
        if (rem.reminderId == reminderId)
          refilled = rem.copyWith(
            remainingPills: (rem.remainingPills ?? 0) + addCount,
          )
        else
          rem,
    ]);
    if (refilled != null && refilled.remainingPills != null) {
      final item = refilled;
      unawaited(
        _apiClient
            .refillReminderStockRemote(
              reminderId: item.reminderId,
              remainingPills: item.remainingPills!,
            )
            .then(_reportRemoteResult),
      );
    }
  }

  @override
  void snoozeReminder(String reminderId, {int minutes = 10}) {
    _publish([
      for (final rem in _items)
        if (rem.reminderId == reminderId)
          rem.copyWith(
            scheduledTime: rem.scheduledTime.add(Duration(minutes: minutes)),
            status: ReminderStatus.pending,
            clearCompletedAt: true,
          )
        else
          rem,
    ]);
  }

  @override
  void addReminder(ReminderEntity reminder) {
    final localId = reminder.reminderId;
    _publish([..._items, reminder]);
    unawaited(
      _apiClient.createReminderWithPayloadRemote(reminder.toJson()).then((res) {
        res.fold(
          onSuccess: (json) {
            final serverObj = json['reminder'] is Map
                ? (json['reminder'] as Map).map(
                    (k, v) => MapEntry(k.toString(), v),
                  )
                : json;
            final serverId = (serverObj['reminder_id'] ?? serverObj['id'])
                ?.toString();
            if (serverId != null &&
                serverId.isNotEmpty &&
                serverId != localId) {
              _publish([
                for (final r in _items)
                  if (r.reminderId == localId)
                    r.copyWith(reminderId: serverId)
                  else
                    r,
              ]);
            }
          },
          onFailure: (failure) => _emitSyncError(failure.message),
        );
      }),
    );
  }

  @override
  void updateReminder(ReminderEntity updated) {
    _publish([
      for (final rem in _items)
        if (rem.reminderId == updated.reminderId) updated else rem,
    ]);
    unawaited(
      _apiClient
          .updateReminderRemote(updated.reminderId, updated.toJson())
          .then((res) {
            res.fold(
              onSuccess: (_) {},
              onFailure: (failure) => _emitSyncError(failure.message),
            );
          }),
    );
  }

  @override
  void deleteReminder(String reminderId) {
    _publish(_items.where((rem) => rem.reminderId != reminderId).toList());
    unawaited(
      _apiClient.deleteReminderRemote(reminderId).then(_reportRemoteResult),
    );
  }

  @override
  void dispose() {
    _socketSub?.cancel();
    _removedSub?.cancel();
    _controller.close();
    _syncErrorController.close();
  }
}
