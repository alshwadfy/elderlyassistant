import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../features/family/domain/entities/family_portal_models.dart';
import '../../features/family/presentation/cubit/family_cubits.dart';
import '../l10n/app_localizations.dart';
import '../services/vibration_service.dart';
import '../theme/rafiq_colors.dart';

/// Active Admin Platform Broadcast Banner (`PlatformBroadcast` #21).
class PlatformBroadcastBanner extends StatelessWidget {
  const PlatformBroadcastBanner({super.key, required this.isFamilyRole});

  final bool isFamilyRole;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final broadcasts = context.watch<PlatformBroadcastsCubit>().state;
    final visible = broadcasts
        .where((b) => b.appliesToRole(isFamilyRole: isFamilyRole))
        .firstOrNull;
    if (visible == null) return const SizedBox.shrink();

    final isWarn = visible.severity != BroadcastSeverity.info;
    final bg = isWarn ? c.warningSurface : c.primaryContainer;
    final border = isWarn ? c.warning : c.primary.withValues(alpha: 0.35);
    final accent = isWarn ? c.warning : c.primary;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        key: Key('platform_broadcast_${visible.broadcastId}'),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: c.isHighContrast ? c.surface : bg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: c.isHighContrast ? c.cardBorder : border,
            width: c.isHighContrast ? 2.0 : 1.2,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              isWarn
                  ? Icons.campaign_rounded
                  : Icons.notifications_active_outlined,
              color: accent,
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    visible.title(isArabic: l10n.isArabic),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    visible.message(isArabic: l10n.isArabic),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: c.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              key: const Key('dismiss_broadcast_btn'),
              tooltip: l10n.cancel,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: () {
                VibrationService.of(context).tap();
                context.read<PlatformBroadcastsCubit>().dismiss(
                  visible.broadcastId,
                );
              },
              icon: Icon(Icons.close_rounded, color: c.textSecondary, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}
