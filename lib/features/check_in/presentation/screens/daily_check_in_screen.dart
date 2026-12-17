import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_emergency_bar.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/rafiq_sky_header.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../emergency/presentation/screens/emergency_screen.dart';
import '../../../wellness/presentation/cubit/wellness_cubit.dart';
import '../cubit/daily_check_in_cubit.dart';

/// Daily Check-in (`طمنّا عليك`) properly handling failure states and localized copy.
class DailyCheckInScreen extends StatelessWidget {
  const DailyCheckInScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final checkIn = context.watch<DailyCheckInCubit>().state;
    final cubit = context.read<DailyCheckInCubit>();
    final userId = context.select<AuthCubit, String>((b) => b.state.userId);

    return RafiqMeshScaffold(
      body: Column(
        children: [
          RafiqSkyHeader(
            title: l10n.checkInTitle,
            subtitle: l10n.checkInSub,
            onBack: () => Navigator.of(context).maybePop(),
            backLabel: l10n.homeTab,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: c.cardBorder,
                        width: c.borderWidth,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.howFeelToday,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _MoodOptionTile(
                                label: l10n.isArabic ? 'سعيد' : 'Happy',
                                icon: Icons.sentiment_very_satisfied_rounded,
                                isSelected: checkIn.mood == 'happy',
                                onTap: () => cubit.selectMood('happy'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _MoodOptionTile(
                                label: l10n.isArabic ? 'بخير' : 'Fine',
                                icon: Icons.sentiment_satisfied_alt_rounded,
                                isSelected: checkIn.mood == 'fine',
                                onTap: () => cubit.selectMood('fine'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _MoodOptionTile(
                                label: l10n.isArabic ? 'متعب' : 'Tired',
                                icon: Icons.sentiment_dissatisfied_rounded,
                                isSelected: checkIn.mood == 'tired',
                                onTap: () => cubit.selectMood('tired'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: c.cardBorder,
                        width: c.borderWidth,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.howDaySoFar,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _DailyEssentialRow(
                          title: l10n.myMedsBtn,
                          subtitle: checkIn.tookMedicines
                              ? (l10n.isArabic
                                    ? 'أخذت أدويتي ✓'
                                    : 'Took medicines ✓')
                              : (l10n.isArabic
                                    ? 'لم آخذ أدويتي بعد'
                                    : 'Not yet'),
                          icon: Icons.medication_rounded,
                          isChecked: checkIn.tookMedicines,
                          onTap: cubit.toggleMedicines,
                        ),
                        const SizedBox(height: 10),
                        _DailyEssentialRow(
                          title: l10n.isArabic ? 'الماء' : 'Water',
                          subtitle: checkIn.drankWater
                              ? (l10n.isArabic
                                    ? 'شربت الماء ✓'
                                    : 'Drank water ✓')
                              : (l10n.isArabic
                                    ? 'لم أشرب الماء بعد'
                                    : 'Not yet'),
                          icon: Icons.water_drop_rounded,
                          isChecked: checkIn.drankWater,
                          onTap: cubit.toggleWater,
                        ),
                        const SizedBox(height: 10),
                        _DailyEssentialRow(
                          title: l10n.isArabic ? 'الحركة' : 'Movement',
                          subtitle: checkIn.movedToday
                              ? (l10n.isArabic
                                    ? 'تحركت ومشيت اليوم ✓'
                                    : 'Moved today ✓')
                              : (l10n.isArabic ? 'لم أتحرك بعد' : 'Not yet'),
                          icon: Icons.directions_walk_rounded,
                          isChecked: checkIn.movedToday,
                          onTap: cubit.toggleMovement,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  RafiqGradientButton(
                    label: l10n.submitCheckInBtn,
                    icon: Icons.check_circle_outline_rounded,
                    isLoading: checkIn.isSubmitting,
                    onPressed: checkIn.isSubmitting
                        ? null
                        : () async {
                            final habits = context
                                .read<WellnessCubit>()
                                .habitsFor(userId);
                            final ok = await cubit.submitCheckIn(
                              userId: userId,
                              waterCups: habits.waterCups,
                              walkingMinutes: habits.walkingMinutes,
                            );
                            if (!context.mounted) return;
                            if (ok) {
                              VibrationService.of(context).confirm();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(l10n.checkInSavedSnack)),
                              );
                              Navigator.of(context).maybePop();
                            } else {
                              VibrationService.of(context).warning();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(l10n.checkInErrorSnack)),
                              );
                            }
                          },
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 54,
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      style: OutlinedButton.styleFrom(
                        shape: const StadiumBorder(),
                      ),
                      child: Text(l10n.skipForNow),
                    ),
                  ),
                  const SizedBox(height: 14),
                  RafiqEmergencyButton(
                    onPressed: () =>
                        SafeNavigator.push(context, const EmergencyScreen()),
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

class _MoodOptionTile extends StatelessWidget {
  const _MoodOptionTile({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 102),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(
            color: isSelected ? c.primaryContainer : c.surfaceVariant,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isSelected ? c.primary : c.cardBorder,
              width: isSelected ? 2 : 1.3,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 34,
                color: isSelected ? c.primary : c.textPrimary,
              ),
              const SizedBox(height: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: isSelected ? c.primary : c.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DailyEssentialRow extends StatelessWidget {
  const _DailyEssentialRow({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.isChecked,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool isChecked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: isChecked ? c.successSurface : c.surfaceVariant,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isChecked ? c.successBorder : c.cardBorder,
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isChecked ? c.success : c.surface,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: isChecked ? Colors.white : c.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                isChecked
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: isChecked ? c.success : c.textSecondary,
                size: 28,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
