import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../realtime/socket_service.dart';
import '../theme/rafiq_colors.dart';

/// Surfaces localized Socket.io connection status cleanly in both Day and Night modes.
class ConnectionStatusBanner extends StatelessWidget {
  const ConnectionStatusBanner({super.key, required this.state, this.onRetry});

  final SocketConnectionState state;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final config = _configFor(state, c, l10n);
    if (config == null) return const SizedBox.shrink();

    return Material(
      color: config.background,
      child: SafeArea(
        top: false,
        bottom: false,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Icon(config.icon, color: config.foreground),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    config.message,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: config.foreground,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (config.showRetry && onRetry != null)
                  TextButton(
                    onPressed: onRetry,
                    child: Text(
                      l10n.retryBtn,
                      style: TextStyle(
                        color: config.foreground,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  _BannerConfig? _configFor(
    SocketConnectionState state,
    RafiqColors c,
    AppLocalizations l10n,
  ) {
    return switch (state) {
      SocketConnectionState.reconnecting => _BannerConfig(
        message: l10n.socketReconnecting,
        background: c.warningSurface,
        foreground: c.warning,
        icon: Icons.wifi_protected_setup_rounded,
      ),
      SocketConnectionState.error => _BannerConfig(
        message: l10n.socketError,
        background: c.emergencySurface,
        foreground: c.emergency,
        icon: Icons.wifi_off_rounded,
        showRetry: true,
      ),
      SocketConnectionState.idle ||
      SocketConnectionState.disconnected ||
      SocketConnectionState.connecting ||
      SocketConnectionState.connected => null,
    };
  }
}

class _BannerConfig {
  const _BannerConfig({
    required this.message,
    required this.background,
    required this.foreground,
    required this.icon,
    this.showRetry = false,
  });

  final String message;
  final Color background;
  final Color foreground;
  final IconData icon;
  final bool showRetry;
}
