import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_logo.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import 'family_account_settings_screen.dart';

/// Top bar header shared across Family Portal v4 root tabs (`223:3584`) and sub-screens.
class FamilyPortalHeader extends StatelessWidget {
  const FamilyPortalHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.userInitials,
    this.onBack,
    this.onAvatarTap,
    this.bottomChild,
  });

  final String title;
  final String subtitle;
  final String? userInitials;
  final VoidCallback? onBack;
  final VoidCallback? onAvatarTap;
  final Widget? bottomChild;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final topPad = MediaQuery.paddingOf(context).top;
    String resolvedInitials = userInitials ?? '';
    if (resolvedInitials.isEmpty) {
      try {
        resolvedInitials = context.select<AuthCubit, String>(
          (b) => b.state.initials,
        );
      } catch (_) {
        resolvedInitials = 'ر';
      }
    }
    final effectiveAvatarTap =
        onAvatarTap ??
        () => SafeNavigator.push(context, const FamilyAccountSettingsScreen());

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(18, topPad + 10, 18, 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: c.isDark
              ? [c.skyTop, c.skyMid, c.background.withValues(alpha: 0.0)]
              : [
                  const Color(0xFFCBE4FF),
                  const Color(0xFFDCEEFF),
                  const Color(0x00DCEEFF),
                ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (onBack != null)
                SafeTap(
                  minHeight: 48,
                  minWidth: 48,
                  borderRadius: BorderRadius.circular(999),
                  semanticLabel: l10n.back,
                  onTap: onBack,
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: c.surface.withValues(alpha: 0.92),
                      shape: BoxShape.circle,
                      border: Border.all(color: c.cardBorder),
                    ),
                    child: Icon(Icons.arrow_back_rounded, color: c.primary),
                  ),
                )
              else
                const RafiqBirdBadge(size: 38),
              Column(
                children: [
                  Text(
                    l10n.brandName,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: c.isDark ? Colors.white : c.textPrimary,
                    ),
                  ),
                  Text(
                    l10n.familyBrandSub,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: c.isDark
                          ? Colors.white.withValues(alpha: 0.85)
                          : c.textSecondary,
                    ),
                  ),
                ],
              ),
              SafeTap(
                minHeight: 48,
                minWidth: 48,
                borderRadius: BorderRadius.circular(999),
                onTap: effectiveAvatarTap,
                child: CircleAvatar(
                  radius: 22,
                  backgroundColor: c.primaryContainer,
                  child: Text(
                    resolvedInitials,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: c.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w800,
              color: c.isDark ? Colors.white : c.textPrimary,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: c.isDark
                  ? Colors.white.withValues(alpha: 0.88)
                  : c.textSecondary,
            ),
          ),
          if (bottomChild != null) ...[
            const SizedBox(height: 12),
            bottomChild!,
          ],
        ],
      ),
    );
  }
}
