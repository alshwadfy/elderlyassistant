import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../theme/rafiq_colors.dart';
import 'accessible_button.dart';

class ErrorView extends StatelessWidget {
  const ErrorView({
    super.key,
    required this.message,
    required this.onRetry,
    this.title,
  });

  final String message;
  final VoidCallback onRetry;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Container(
          padding: const EdgeInsets.all(24.0),
          decoration: BoxDecoration(
            color: c.emergencySurface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: c.emergency, width: 2),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 60, color: c.emergency),
              const SizedBox(height: 16),
              Text(
                title ?? l10n.errorGenericTitle,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: c.emergency,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Text(
                message,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: c.textPrimary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              AccessibleButton(
                label: l10n.retryBtn,
                icon: Icons.refresh_rounded,
                backgroundColor: c.emergency,
                foregroundColor: Colors.white,
                semanticLabel: l10n.retryBtn,
                onPressed: onRetry,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
