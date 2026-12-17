import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/realtime/socket_cubit.dart';
import '../../../../core/realtime/socket_service.dart';
import '../../../../core/widgets/connection_status_banner.dart';
import '../../../../core/widgets/rafiq_family_bottom_nav.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../emergency/data/repositories/emergency_repository_impl.dart';
import '../../../emergency/domain/entities/emergency_alert_record.dart';
import '../../../emergency/domain/repositories/emergency_repository.dart';
import '../../../emergency/presentation/bloc/emergency_bloc.dart';
import '../../../healthcare/domain/repositories/healthcare_repository.dart';
import '../../data/repositories/family_repository_impl.dart';
import '../../domain/repositories/family_repository.dart';
import 'family_alerts_screen.dart';
import 'family_incoming_sos_screen.dart';
import 'family_overview_screen.dart';
import 'family_portal_circle_screen.dart';
import 'family_reminders_screen.dart';

/// Root 4-tab Family Mobile Shell (`05_fam_overview.png`).
class FamilyShellScreen extends StatefulWidget {
  const FamilyShellScreen({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  State<FamilyShellScreen> createState() => _FamilyShellScreenState();
}

class _FamilyShellScreenState extends State<FamilyShellScreen> {
  late int _currentIndex;
  StreamSubscription<EmergencyAlertRecord>? _incomingSosSub;
  StreamSubscription<String>? _familyErrSub;
  StreamSubscription<String>? _healthErrSub;
  String? _lastAutoOpenedAlertId;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, 3);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<SocketCubit>().connect();
      try {
        final emgRepo = context.read<EmergencyRepository>();
        if (emgRepo is EmergencyRepositoryImpl) {
          _incomingSosSub = emgRepo.watchIncomingLiveAlerts().listen((alert) {
            if (!mounted || !alert.isActive) return;
            if (_lastAutoOpenedAlertId == alert.alertId) return;
            _lastAutoOpenedAlertId = alert.alertId;
            SafeNavigator.push(
              context,
              FamilyIncomingSosScreen(alert: alert),
            );
          });
        }
      } catch (_) {}
      try {
        final famRepo = context.read<FamilyRepository>();
        if (famRepo is FamilyRepositoryImpl) {
          _familyErrSub = famRepo.watchSyncErrors().listen((err) {
            if (!mounted) return;
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(err)));
          });
        }
      } catch (_) {}
      try {
        final healthRepo = context.read<HealthcareRepository>();
        _healthErrSub = healthRepo.watchSyncErrors().listen((err) {
          if (!mounted) return;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(err)));
        });
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    _incomingSosSub?.cancel();
    _familyErrSub?.cancel();
    _healthErrSub?.cancel();
    super.dispose();
  }

  void _switchTab(int index) {
    if (_currentIndex == index) return;
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final activeAlertCount = context.select<FamilyAlertsCubit, int>(
      (cubit) => cubit.state.where((a) => a.isActive).length,
    );

    final pages = <Widget>[
      FamilyOverviewScreen(onSwitchTab: _switchTab),
      const FamilyRemindersScreen(),
      const FamilyAlertsScreen(),
      const FamilyPortalCircleScreen(),
    ];

    return Scaffold(
      body: Column(
        children: [
          BlocBuilder<SocketCubit, SocketConnectionState>(
            builder: (context, socketState) {
              return ConnectionStatusBanner(
                state: socketState,
                onRetry: () => context.read<SocketCubit>().retryConnect(),
              );
            },
          ),
          Expanded(
            child: IndexedStack(index: _currentIndex, children: pages),
          ),
        ],
      ),
      bottomNavigationBar: RafiqFamilyBottomNav(
        currentIndex: _currentIndex,
        activeAlertCount: activeAlertCount,
        onTap: _switchTab,
      ),
    );
  }
}
