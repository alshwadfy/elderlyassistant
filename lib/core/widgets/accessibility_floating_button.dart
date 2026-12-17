import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../features/settings/presentation/cubit/app_settings_cubit.dart';
import '../l10n/app_localizations.dart';
import '../services/tts_service.dart';
import '../theme/rafiq_colors.dart';

/// Floating Action Button triggering the quick Accessibility sheet.
class AccessibilityFloatingButton extends StatelessWidget {
  const AccessibilityFloatingButton({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;

    return Semantics(
      button: true,
      label: l10n.a11yTooltip,
      child: Tooltip(
        message: l10n.a11yTooltip,
        child: FloatingActionButton(
          heroTag: 'accessibility_fab',
          onPressed: () {
            HapticFeedback.selectionClick();
            showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => const AccessibilityMenuSheet(),
            );
          },
          backgroundColor: c.primary,
          foregroundColor: Colors.white,
          elevation: 4,
          shape: const CircleBorder(),
          child: const Icon(
            Icons.accessibility_new_rounded,
            size: 28,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

/// Interactive Accessibility Quick Actions bottom sheet (`Cubit` state).
class AccessibilityMenuSheet extends StatelessWidget {
  const AccessibilityMenuSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final settings = context.watch<AppSettingsCubit>().state;
    final cubit = context.read<AppSettingsCubit>();

    final fontPercent = '${l10n.digits((settings.fontScale * 100).round())}%';
    final spacingText = settings.letterSpacing == 0.0
        ? l10n.normalLabel
        : '+${l10n.digits(settings.letterSpacing.toStringAsFixed(1))}';
    final contrastText = settings.contrastLevel <= 1.0
        ? l10n.normalLabel
        : settings.contrastLevel <= 1.25
        ? l10n.largeLabel
        : l10n.extraLargeLabel;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: c.cardBorder, width: c.borderWidth),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 28,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: c.cardBorder,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: c.primaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.accessibility_new_rounded,
                    color: c.primary,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.a11yMenuTitle,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: c.textPrimary,
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(
                    Icons.close_rounded,
                    size: 28,
                    color: c.textPrimary,
                  ),
                  tooltip: l10n.cancel,
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 18),
            _A11yControlCard(
              title: l10n.fontSize,
              valueLabel: fontPercent,
              icon: Icons.format_size_rounded,
              onDecrease: cubit.decreaseFontSize,
              onIncrease: cubit.increaseFontSize,
              decreaseLabelText: 'A-',
              increaseLabelText: 'A+',
            ),
            const SizedBox(height: 12),
            _A11yControlCard(
              title: l10n.textSpacing,
              valueLabel: spacingText,
              icon: Icons.format_line_spacing_rounded,
              onDecrease: cubit.decreaseTextSpacing,
              onIncrease: cubit.increaseTextSpacing,
            ),
            const SizedBox(height: 12),
            _A11yControlCard(
              title: l10n.contrastLabel,
              valueLabel: contrastText,
              icon: Icons.tonality_rounded,
              onDecrease: cubit.decreaseContrast,
              onIncrease: cubit.increaseContrast,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: c.surfaceVariant,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: c.cardBorder, width: c.borderWidth),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: c.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.contrast_rounded,
                      color: c.primary,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.highContrastMode,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        Text(
                          settings.highContrast ? l10n.onLabel : l10n.offLabel,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: c.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: settings.highContrast,
                    activeThumbColor: Colors.white,
                    activeTrackColor: c.primary,
                    onChanged: (val) => cubit.setHighContrast(val),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: () {
                final willEnable = !settings.isReadingAloud;
                cubit.toggleReadAloud();
                final tts = TtsService.of(context);
                if (willEnable) {
                  unawaited(
                    tts.speak(
                      l10n.isArabic
                          ? 'تم تفعيل القراءة الصوتية للشاشة في تطبيق رفيق.'
                          : 'Screen read aloud is now active in Rafiq.',
                      isArabic: l10n.isArabic,
                      speechRate: settings.numericSpeechRate,
                    ),
                  );
                } else {
                  unawaited(tts.stop());
                }
                final messenger = ScaffoldMessenger.of(context);
                Navigator.pop(context);
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                      willEnable
                          ? '🔊 ${l10n.readAloudActive}'
                          : '${l10n.readAloud}: ${l10n.offLabel}',
                    ),
                  ),
                );
              },
              icon: Icon(
                settings.isReadingAloud
                    ? Icons.volume_up_rounded
                    : Icons.record_voice_over_rounded,
                size: 24,
              ),
              label: Text(
                settings.isReadingAloud ? l10n.readAloudActive : l10n.readAloud,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () {
                cubit.resetAccessibility();
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(l10n.resetDefaults)));
              },
              icon: const Icon(Icons.restore_rounded, size: 20),
              label: Text(l10n.resetDefaults),
            ),
          ],
        ),
      ),
    );
  }
}

class _A11yControlCard extends StatelessWidget {
  const _A11yControlCard({
    required this.title,
    required this.valueLabel,
    required this.icon,
    required this.onDecrease,
    required this.onIncrease,
    this.decreaseLabelText,
    this.increaseLabelText,
  });

  final String title;
  final String valueLabel;
  final IconData icon;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;
  final String? decreaseLabelText;
  final String? increaseLabelText;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: c.surfaceVariant,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.cardBorder, width: c.borderWidth),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: c.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: c.primary, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: c.primaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    valueLabel,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: c.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          InkWell(
            onTap: onDecrease,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.primaryContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: decreaseLabelText != null
                  ? Text(
                      decreaseLabelText!,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: c.primary,
                      ),
                    )
                  : Icon(Icons.remove_rounded, color: c.primary, size: 24),
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: onIncrease,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.primary,
                borderRadius: BorderRadius.circular(14),
              ),
              child: increaseLabelText != null
                  ? Text(
                      increaseLabelText!,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(
                      Icons.add_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
