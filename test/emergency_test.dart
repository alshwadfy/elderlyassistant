import 'dart:async';

import 'package:elderlyassistant/core/error/app_failure.dart';
import 'package:elderlyassistant/features/emergency/data/repositories/emergency_repository_impl.dart';
import 'package:elderlyassistant/features/emergency/domain/entities/emergency_alert_record.dart';
import 'package:elderlyassistant/features/emergency/domain/repositories/emergency_repository.dart';
import 'package:elderlyassistant/features/emergency/presentation/bloc/emergency_bloc.dart';
import 'package:elderlyassistant/features/family/data/repositories/family_repository_impl.dart';
import 'package:elderlyassistant/features/family/domain/entities/emergency_contact_entity.dart';
import 'package:elderlyassistant/features/family/presentation/cubit/family_cubits.dart';
import 'package:flutter_test/flutter_test.dart';

class _DelayedFakeEmergencyRepository implements EmergencyRepository {
  final Completer<Result<String>> triggerCompleter =
      Completer<Result<String>>();
  final List<String> cancelledEventIds = [];
  final StreamController<List<EmergencyAlertRecord>> _controller =
      StreamController<List<EmergencyAlertRecord>>.broadcast(sync: true);

  @override
  List<EmergencyAlertRecord> get currentAlerts => const [];

  @override
  Stream<List<EmergencyAlertRecord>> watchAlerts() => _controller.stream;

  @override
  Future<Result<String>> triggerEmergency({
    required String elderId,
    required String elderName,
    required double lat,
    required double lng,
    required String address,
  }) => triggerCompleter.future;

  @override
  Future<Result<bool>> cancelEmergency({required String eventId}) async {
    cancelledEventIds.add(eventId);
    return const Success(true);
  }

  @override
  void acknowledgeAlert({
    required String alertId,
    required String caregiverName,
  }) {}

  @override
  void resolveAlert({required String alertId}) {}

  @override
  void dispose() => _controller.close();
}

void main() {
  group('EmergencyBloc & Family Synchronization', () {
    test(
      'starts escalation at Priority #1 (index 0) and exhausts cleanly without wrapping',
      () async {
        final familyRepo = FamilyRepositoryImpl();
        final emgRepo = EmergencyRepositoryImpl();
        final bloc = EmergencyBloc(
          repository: emgRepo,
          familyRepository: familyRepo,
        );

        bloc.add(const EmergencySessionStarted());
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.countdownSeconds, equals(15));
        expect(bloc.state.activePriorityIndex, equals(0));
        expect(bloc.state.emergencyContacts.length, equals(3));
        expect(bloc.state.emergencyContacts.first.name, equals('فاطمة'));

        bloc.add(const EmergencyDispatchedImmediately());
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(bloc.state.isDispatched, isTrue);
        // MUST start at Priority #1 (فاطمة -> calling), not skip her!
        expect(bloc.state.activePriorityIndex, equals(0));
        expect(bloc.state.statusForIndex(0), equals(ContactCallStatus.calling));

        bloc.add(const EmergencyEscalatedToNextContact());
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.activePriorityIndex, equals(1)); // طارق

        bloc.add(const EmergencyEscalatedToNextContact());
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.activePriorityIndex, equals(2)); // منى

        bloc.add(const EmergencyEscalatedToNextContact());
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.allContactsExhausted, isTrue);

        await bloc.close();
        emgRepo.dispose();
        familyRepo.dispose();
      },
    );

    test(
      'FamilyAlertsCubit acknowledgement updates Elder EmergencyBloc live',
      () async {
        final familyRepo = FamilyRepositoryImpl();
        final emgRepo = EmergencyRepositoryImpl(initialSeed: const []);
        final bloc = EmergencyBloc(
          repository: emgRepo,
          familyRepository: familyRepo,
        );
        final famAlerts = FamilyAlertsCubit(repository: emgRepo);

        bloc.add(const EmergencySessionStarted());
        bloc.add(const EmergencyDispatchedImmediately());
        await Future<void>.delayed(const Duration(milliseconds: 20));

        final liveEventId = bloc.state.eventId!;
        expect(famAlerts.state.length, equals(1));
        expect(famAlerts.state.first.alertId, equals(liveEventId));

        // Family caregiver Fatima confirms response
        famAlerts.acknowledgeAlert(liveEventId, 'فاطمة');
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.hasResponder, isTrue);
        expect(bloc.state.connectedContactName, equals('فاطمة'));
        expect(
          bloc.state.statusForIndex(0),
          equals(ContactCallStatus.responded),
        );

        await famAlerts.close();
        await bloc.close();
        emgRepo.dispose();
        familyRepo.dispose();
      },
    );

    test(
      'REGRESSION P0: cancelling while triggerEmergency HTTP is in flight cancels orphaned eventId',
      () async {
        final familyRepo = FamilyRepositoryImpl();
        final fakeRepo = _DelayedFakeEmergencyRepository();
        final bloc = EmergencyBloc(
          repository: fakeRepo,
          familyRepository: familyRepo,
        );

        bloc.add(const EmergencySessionStarted());
        bloc.add(const EmergencyDispatchedImmediately());
        await Future<void>.delayed(Duration.zero);

        // Elder cancels BEFORE HTTP responds
        bloc.add(const EmergencyCancelled());
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.isCancelled, isTrue);
        expect(fakeRepo.cancelledEventIds, isEmpty);

        // Now HTTP resolves late with orphaned server eventId
        fakeRepo.triggerCompleter.complete(const Success('srv_orphan_999'));
        await Future<void>.delayed(const Duration(milliseconds: 20));

        // Bloc MUST immediately cancel the late eventId on the repository!
        expect(fakeRepo.cancelledEventIds, equals(['srv_orphan_999']));

        await bloc.close();
        fakeRepo.dispose();
        familyRepo.dispose();
      },
    );

    test(
      'filters out non-emergency contacts and syncs caregiver request approvals',
      () async {
        final familyRepo = FamilyRepositoryImpl();
        final requestsCubit = CaregiverRequestsCubit(repository: familyRepo);
        final contactsCubit = FamilyContactsCubit(repository: familyRepo);
        final emgRepo = EmergencyRepositoryImpl(initialSeed: const []);
        final bloc = EmergencyBloc(
          repository: emgRepo,
          familyRepository: familyRepo,
        );

        // Add a non-emergency neighbor contact -> excluded from EmergencyBloc list
        contactsCubit.addContact(
          name: 'جار غير طارئ',
          relation: 'جار',
          phone: '+20 10 0000 0000',
          isEmergencyContact: false,
        );
        await Future<void>.delayed(Duration.zero);
        expect(
          bloc.state.emergencyContacts.any((c) => c.name == 'جار غير طارئ'),
          isFalse,
        );

        // Approve caregiver request (`طارق حسن`) -> adds to contacts & SSOT
        final reqId = requestsCubit.state.first.requestId;
        requestsCubit.approveRequest(reqId);
        await Future<void>.delayed(Duration.zero);

        expect(requestsCubit.state.first.isApproved, isTrue);
        expect(contactsCubit.state.any((c) => c.name == 'طارق حسن'), isTrue);

        // Protect against deleting every emergency contact when only 1 left
        for (final c in List<EmergencyContactEntity>.from(
          contactsCubit.state,
        )) {
          if (contactsCubit.state.where((x) => x.isEmergencyContact).length >
              1) {
            contactsCubit.deleteContact(c.contactId);
          }
        }
        final lastEmg = contactsCubit.state.firstWhere(
          (c) => c.isEmergencyContact,
        );
        final deletedLast = contactsCubit.deleteContact(lastEmg.contactId);
        expect(deletedLast, isFalse);

        await bloc.close();
        await contactsCubit.close();
        await requestsCubit.close();
        emgRepo.dispose();
        familyRepo.dispose();
      },
    );
  });
}
