import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../services/vibration_service.dart';
import '../theme/app_colors.dart';
import 'safe_tap.dart';

class AccessibleButton extends StatefulWidget {
  const AccessibleButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.semanticLabel,
    this.icon,
    this.backgroundColor = AppColors.primary,
    this.foregroundColor = AppColors.textLight,
    this.height = 64.0,
    this.width,
  });

  final String label;
  final VoidCallback? onPressed;
  final String semanticLabel;
  final IconData? icon;
  final Color backgroundColor;
  final Color foregroundColor;
  final double height;
  final double? width;

  @override
  State<AccessibleButton> createState() => _AccessibleButtonState();
}

class _AccessibleButtonState extends State<AccessibleButton> {
  final TapThrottle _throttle = TapThrottle();

  void _handlePress() {
    if (widget.onPressed == null) return;
    if (!_throttle.tryAcquire()) return;
    try {
      unawaited(context.read<VibrationService>().tap());
    } catch (_) {}
    widget.onPressed!();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.semanticLabel,
      button: true,
      enabled: widget.onPressed != null,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: 48.0,
          minHeight: 48.0,
          maxHeight: widget.height < 48.0 ? 48.0 : widget.height,
        ),
        child: SizedBox(
          width: widget.width,
          height: widget.height,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: widget.backgroundColor,
              foregroundColor: widget.foregroundColor,
              elevation: 2,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            onPressed: widget.onPressed != null ? _handlePress : null,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.icon != null) ...[
                  Icon(widget.icon, size: 24, color: widget.foregroundColor),
                  const SizedBox(width: 10),
                ],
                Flexible(
                  child: Text(
                    widget.label,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: widget.foregroundColor,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
