import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/rafiq_sky_header.dart';
import '../cubit/way_home_cubit.dart';

/// Way Home Arrived Safely Screen (Figma Final `1411:7646` `الحمد لله على السلامة!`).
///
/// Reassures the elder upon reaching home, confirms that live location sharing
/// stopped automatically, and resets the walking route cleanly back to Home.
class WayHomeArrivedScreen extends StatelessWidget {
  const WayHomeArrivedScreen({super.key, required this.homeAddress});

  final String homeAddress;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;

    return RafiqMeshScaffold(
      body: Column(
        children: [
          RafiqSkyHeader(
            title: l10n.isArabic
                ? 'الحمد لله على السلامة!'
                : 'Welcome Home Safely!',
            subtitle: l10n.isArabic ? 'في المنزل الآن' : 'Home Now',
            onBack: () => Navigator.of(context).maybePop(),
            backLabel: l10n.back,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 30),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 108,
                      height: 108,
                      decoration: BoxDecoration(
                        color: c.successSurface,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.success, width: 2.5),
                      ),
                      child: Icon(
                        Icons.home_rounded,
                        size: 54,
                        color: c.success,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: c.successSurface,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: c.successBorder),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.check_circle_rounded,
                            size: 18,
                            color: c.success,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            l10n.isArabic ? 'في المنزل الآن' : 'Home Now',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: c.success,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  RafiqFrostedCard(
                    padding: const EdgeInsets.all(20),
                    borderRadius: 24,
                    borderColor: c.successBorder,
                    child: Column(
                      children: [
                        Text(
                          l10n.isArabic
                              ? 'الحمد لله على السلامة!'
                              : 'Welcome Home Safely!',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.digits(homeAddress),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: c.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  RafiqFrostedCard(
                    padding: const EdgeInsets.all(16),
                    borderRadius: 20,
                    backgroundColor: c.successSurface,
                    borderColor: c.successBorder,
                    child: Row(
                      children: [
                        Icon(Icons.shield_outlined, color: c.success, size: 26),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            l10n.isArabic
                                ? 'تم إيقاف مشاركة الموقع تلقائياً عند وصولك'
                                : 'Location sharing stopped automatically upon arrival.',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  RafiqGradientButton(
                    label: l10n.isArabic
                        ? 'العودة إلى الرئيسية'
                        : 'Back to Home',
                    icon: Icons.home_rounded,
                    height: 58,
                    onPressed: () {
                      VibrationService.of(context).confirm();
                      context.read<WayHomeCubit>().resetRoute();
                      Navigator.of(context).popUntil((r) => r.isFirst);
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
