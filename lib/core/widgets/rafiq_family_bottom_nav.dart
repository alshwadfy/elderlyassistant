import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../theme/rafiq_colors.dart';
import 'safe_tap.dart';

/// Family Portal 4-Tab Frosted Bottom Navigation Bar matching Figma v4 (`223:2`):
/// `الرئيسية` (0) | `الأدوية` (1) | `التنبيهات [badge]` (2) | `العائلة` (3)
class RafiqFamilyBottomNav extends StatelessWidget {
  const RafiqFamilyBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.activeAlertCount = 0,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final int activeAlertCount;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;

    final tabs = [
      (
        icon: Icons.home_outlined,
        selectedIcon: Icons.home_rounded,
        label: l10n.homeTab,
        badge: 0,
      ),
      (
        icon: Icons.medication_outlined,
        selectedIcon: Icons.medication_rounded,
        label: l10n.familyMedsTab,
        badge: 0,
      ),
      (
        icon: Icons.notifications_none_rounded,
        selectedIcon: Icons.notifications_rounded,
        label: l10n.familyAlertsTab,
        badge: activeAlertCount,
      ),
      (
        icon: Icons.groups_outlined,
        selectedIcon: Icons.groups_rounded,
        label: l10n.familyCircleTab,
        badge: 0,
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: c.isHighContrast
            ? c.navSurface
            : (c.isDark
                  ? const Color(0xEB182442)
                  : Colors.white.withValues(alpha: 0.84)),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(28),
          topRight: Radius.circular(28),
        ),
        border: Border(
          top: BorderSide(
            color: c.isDark ? c.cardBorder : Colors.white,
            width: 1.2,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: c.isDark ? 0.35 : 0.07),
            blurRadius: 18,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: List.generate(tabs.length, (idx) {
              final tab = tabs[idx];
              final isSelected = idx == currentIndex;
              final fg = isSelected ? c.primary : c.navInactive;
              return Expanded(
                child: SafeTap(
                  minHeight: 56,
                  cooldown: const Duration(milliseconds: 200),
                  borderRadius: BorderRadius.circular(18),
                  semanticLabel: tab.label,
                  onTap: () => onTap(idx),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 56,
                        height: 32,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? c.primary.withValues(alpha: 0.14)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Icon(
                              isSelected ? tab.selectedIcon : tab.icon,
                              size: 24,
                              color: fg,
                            ),
                            if (tab.badge > 0)
                              Positioned(
                                top: -6,
                                right: -10,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: c.emergency,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: c.navSurface,
                                      width: 1.5,
                                    ),
                                  ),
                                  constraints: const BoxConstraints(
                                    minWidth: 18,
                                    minHeight: 18,
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    l10n.digits(tab.badge),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        tab.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: isSelected
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: fg,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
