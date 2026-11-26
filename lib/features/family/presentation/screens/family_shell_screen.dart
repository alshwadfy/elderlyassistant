import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/realtime/socket_cubit.dart';
import '../../../../core/realtime/socket_service.dart';
import '../../../../core/widgets/connection_status_banner.dart';
import '../../../../core/widgets/rafiq_family_bottom_nav.dart';
import '../../../emergency/presentation/bloc/emergency_bloc.dart';
import 'family_alerts_screen.dart';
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

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, 3);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<SocketCubit>().connect();
      }
    });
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
