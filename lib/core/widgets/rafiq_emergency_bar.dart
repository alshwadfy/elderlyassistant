import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/vibration_service.dart';
import 'rafiq_frosted_widgets.dart';

/// Full-width red emergency pill CTA (`أحتاج مساعدة`) with double-tap guard & SOS haptic.
class RafiqEmergencyButton extends StatelessWidget {
  const RafiqEmergencyButton({super.key, required this.onPressed, this.label});

  final VoidCallback onPressed;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return RafiqGradientButton(
      label: label ?? l10n.emergencyButton,
      icon: Icons.error_outline_rounded,
      tone: RafiqGradientTone.emergency,
      height: 56,
      borderRadius: 24,
      haptic: HapticPattern.sosTick,
      onPressed: onPressed,
    );
  }
}
