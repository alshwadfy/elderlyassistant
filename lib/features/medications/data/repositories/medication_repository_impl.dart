import 'dart:async';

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
  }) : _apiClient = apiClient ?? RafiqApiClient(),
       _items = List<ReminderEntity>.from(initialReminders) {
    if (socketService != null) {
      _socketSub = socketService.reminderSyncedStream.listen((evt) {
        final incoming = ReminderEntity.fromJson(evt.payload);
        if (incoming.reminderId.isEmpty) return;
        final exists = _items.any((r) => r.reminderId == incoming.reminderId);
        if (exists) {
          updateReminder(incoming);
        } else {
          _publish([..._items, incoming]);
        }
      });
    }
  }

  final RafiqApiClient _apiClient;
  List<ReminderEntity> _items;
  StreamSubscription<ReminderSyncedEvent>? _socketSub;

  // Synchronous broadcast stream guarantees every listening Cubit updates in
  // the same microtask with ZERO manual double-emits.
  final StreamController<List<ReminderEntity>> _controller =
      StreamController<List<ReminderEntity>>.broadcast(sync: true);
  final StreamController<String> _syncErrorController =
      StreamController<String>.broadcast(sync: true);

  static final List<ReminderEntity> initialReminders = [
    ReminderEntity(
      reminderId: 'rem_amlodipine',
      elderId: 'elder_hassan',
      elderName: 'حسن إبراهيم',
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
      elderId: 'elder_hassan',
      elderName: 'حسن إبراهيم',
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
      elderId: 'elder_hassan',
      elderName: 'حسن إبراهيم',
      type: ReminderType.medication,
      title: 'ميتفورمين (حبة السكر)',
      scheduledTime: DateTime(2026, 10, 23, 13, 0),
      timeLabelAr: '1:00 م',
      timeLabelEn: '1:00 PM',
      repeatPattern: 'يومياً',
      status: ReminderStatus.pending,
      dosage: '500 ملغ',
      instructions: 'مع الغداء',
      durationDays: 30,
      startDate: DateTime(2026, 10, 1),
      remainingPills: 4,
    ),
    ReminderEntity(
      reminderId: 'rem_water',
      elderId: 'elder_hassan',
      elderName: 'حسن إبراهيم',
      type: ReminderType.routine,
      title: 'اشرب الماء',
      scheduledTime: DateTime(2026, 10, 23, 16, 0),
      timeLabelAr: '4:00 م',
      timeLabelEn: '4:00 PM',
      repeatPattern: 'يومياً',
      status: ReminderStatus.pending,
      dosage: 'كوب واحد من الماء',
      instructions: 'تذكير يومي للترطيب',
      durationDays: 30,
      startDate: DateTime(2026, 10, 1),
    ),
    ReminderEntity(
      reminderId: 'rem_metformin_evening',
      elderId: 'elder_hassan',
      elderName: 'حسن إبراهيم',
      type: ReminderType.otherMedication,
      title: 'ميتفورمين المساء',
      scheduledTime: DateTime(2026, 10, 23, 19, 0),
      timeLabelAr: '7:00 م',
      timeLabelEn: '7:00 PM',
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

  void _publish(List<ReminderEntity> next) {
    _items = List<ReminderEntity>.unmodifiable(next);
    if (!_controller.isClosed) {
      _controller.add(_items);
    }
  }

  void _reportRemoteResult(Result<bool> result) {
    result.fold(
      onSuccess: (_) {},
      onFailure: (failure) {
        if (!_syncErrorController.isClosed) {
          _syncErrorController.add(failure.message);
        }
      },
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
            )
            .then(_reportRemoteResult),
      );
    }
  }

  @override
  String? logDoseByMedicationName(
    String? medicationQuery, {
    String elderId = 'elder_hassan',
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
  void addReminder(ReminderEntity reminder) {
    _publish([..._items, reminder]);
    unawaited(
      _apiClient
          .createReminderRemote(reminder.toJson())
          .then(_reportRemoteResult),
    );
  }

  @override
  void updateReminder(ReminderEntity updated) {
    _publish([
      for (final rem in _items)
        if (rem.reminderId == updated.reminderId) updated else rem,
    ]);
  }

  @override
  void deleteReminder(String reminderId) {
    _publish(_items.where((rem) => rem.reminderId != reminderId).toList());
  }

  @override
  void dispose() {
    _socketSub?.cancel();
    _controller.close();
    _syncErrorController.close();
  }
}
