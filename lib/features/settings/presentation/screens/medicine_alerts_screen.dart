import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_emergency_bar.dart';
import '../../../../core/widgets/rafiq_sky_header.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../emergency/presentation/screens/emergency_screen.dart';
import '../../../medications/presentation/cubit/medications_cubit.dart';
import '../../../medications/presentation/screens/incoming_med_alarm_screen.dart';
import '../../domain/entities/app_settings.dart';
import '../cubit/app_settings_cubit.dart';

class MedicineAlertsScreen extends StatelessWidget {
  const MedicineAlertsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final settings = context.watch<AppSettingsCubit>().state;
    final cubit = context.read<AppSettingsCubit>();

    return Scaffold(
      backgroundColor: c.background,
      body: Column(
        children: [
          RafiqSkyHeader(
            title: l10n.medAlertsTitle,
            subtitle: l10n.isArabic
                ? 'تحكّم في صوت التنبيه والاهتزاز والنطق الصوتي'
                : 'Control alert volume, vibration, and spoken announcements',
            onBack: () => Navigator.of(context).maybePop(),
            backLabel: l10n.back,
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
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: c.cardBorder,
                        width: c.borderWidth,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.isArabic ? 'مستوى صوت التنبيه' : 'Alert Volume',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _VolumePill(
                                label: l10n.isArabic ? 'عالٍ' : 'High',
                                isSelected:
                                    settings.pillAlertVolume ==
                                    AlertVolume.high,
                                onTap: () =>
                                    cubit.setPillAlertVolume(AlertVolume.high),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _VolumePill(
                                label: l10n.isArabic ? 'متوسط' : 'Medium',
                                isSelected:
                                    settings.pillAlertVolume ==
                                    AlertVolume.medium,
                                onTap: () => cubit.setPillAlertVolume(
                                  AlertVolume.medium,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _VolumePill(
                                label: l10n.isArabic ? 'منخفض' : 'Low',
                                isSelected:
                                    settings.pillAlertVolume == AlertVolume.low,
                                onTap: () =>
                                    cubit.setPillAlertVolume(AlertVolume.low),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Material(
                          type: MaterialType.transparency,
                          child: SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            value: settings.pillVibration,
                            activeThumbColor: Colors.white,
                            activeTrackColor: c.primary,
                            onChanged: cubit.setPillVibration,
                            title: Text(
                              l10n.isArabic
                                  ? 'الاهتزاز عند التنبيه'
                                  : 'Vibrate on alert',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: c.textPrimary,
                              ),
                            ),
                          ),
                        ),
                        Divider(color: c.cardBorder),
                        Material(
                          type: MaterialType.transparency,
                          child: SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            value: settings.pillSpokenReminder,
                            activeThumbColor: Colors.white,
                            activeTrackColor: c.primary,
                            onChanged: cubit.setPillSpokenReminder,
                            title: Text(
                              l10n.isArabic
                                  ? 'التذكير المنطوق باسم الدواء'
                                  : 'Spoken medicine reminder',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: c.textPrimary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: ElevatedButton.icon(
                            onPressed: () {
                              VibrationService.of(context).medicineReminder();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    l10n.isArabic
                                        ? '🔔 اختبار التنبيه: حان الآن موعد ميتفورمين (1:00 م)'
                                        : '🔔 Test Alert: Time for Metformin (1:00 PM)',
                                  ),
                                ),
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              shape: const StadiumBorder(),
                            ),
                            icon: const Icon(
                              Icons.notifications_active_rounded,
                            ),
                            label: Text(
                              l10n.isArabic ? 'اختبار التنبيه' : 'Test Alert',
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: OutlinedButton.icon(
                            key: const Key('preview_incoming_med_alarm_btn'),
                            onPressed: () {
                              VibrationService.of(context).medicineReminder();
                              final meds = context
                                  .read<MedicationsCubit>()
                                  .state;
                              final med = meds
                                  .where((r) => r.isPending && r.isMedication)
                                  .firstOrNull ??
                                  meds.where((r) => r.isMedication).firstOrNull;
                              SafeNavigator.push(
                                context,
                                IncomingMedAlarmScreen(reminder: med),
                              );
                            },
                            style: OutlinedButton.styleFrom(
                              shape: const StadiumBorder(),
                            ),
                            icon: Icon(
                              Icons.alarm_rounded,
                              color: c.primary,
                            ),
                            label: Text(
                              l10n.isArabic
                                  ? 'تجربة شاشة منبه الدواء'
                                  : 'Preview Full-Screen Alarm',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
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

class _VolumePill extends StatelessWidget {
  const _VolumePill({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? c.primary : c.surfaceVariant,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: isSelected ? c.primary : c.cardBorder),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: isSelected ? Colors.white : c.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
