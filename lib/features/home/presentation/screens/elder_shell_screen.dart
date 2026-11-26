import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/realtime/socket_cubit.dart';
import '../../../../core/realtime/socket_service.dart';
import '../../../../core/widgets/accessibility_floating_button.dart';
import '../../../../core/widgets/connection_status_banner.dart';
import '../../../../core/widgets/rafiq_elder_bottom_nav.dart';
import '../../../settings/presentation/screens/profile_screen.dart';
import '../../../voice_assistant/presentation/screens/voice_assistant_screen.dart';
import 'elder_home_screen.dart';

/// Root Elder Shell matching Figma `04_home_day.png`:
/// 3-tab bottom bar (`الرئيسية` 0 | `اسأل مساعدك 🎙` 1 | `حسابي` 2).
class ElderShellScreen extends StatefulWidget {
  const ElderShellScreen({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  State<ElderShellScreen> createState() => _ElderShellScreenState();
}

class _ElderShellScreenState extends State<ElderShellScreen> {
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, 2);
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
    final pages = <Widget>[
      ElderHomeScreen(onSwitchToAssistant: () => _switchTab(1)),
      VoiceAssistantScreen(onBackToHome: () => _switchTab(0)),
      const ProfileScreen(),
    ];

    return Scaffold(
      body: Column(
        children: [
          // Scoped rebuild: ONLY ConnectionStatusBanner reacts to SocketCubit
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
      floatingActionButton: const AccessibilityFloatingButton(),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      bottomNavigationBar: RafiqElderBottomNav(
        currentIndex: _currentIndex,
        onTap: _switchTab,
      ),
    );
  }
}
