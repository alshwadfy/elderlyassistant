import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/maps/rafiq_map_view.dart';
import '../../../../core/services/external_launcher_service.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/rafiq_sky_header.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../emergency/domain/entities/emergency_alert_record.dart';
import '../../../emergency/presentation/bloc/emergency_bloc.dart';
import '../cubit/family_cubits.dart';
import 'family_active_sos_screen.dart';

/// Family Incoming SOS Alert (`223:3876` `تنبيه طوارئ وارد`):
/// - Red SOS header + `sosCriticalAlert` vibration
/// - Live Google Maps (`RafiqMapView`) GPS pin of the elder
/// - 12s auto-escalation countdown ring (cleanly disposed)
/// - `72dp` green `استجبت — أنا في الطريق` primary button -> transitions to `FamilyActiveSosScreen`
class FamilyIncomingSosScreen extends StatefulWidget {
  const FamilyIncomingSosScreen({super.key, required this.alert});

  final EmergencyAlertRecord alert;

  @override
  State<FamilyIncomingSosScreen> createState() =>
      _FamilyIncomingSosScreenState();
}

class _FamilyIncomingSosScreenState extends State<FamilyIncomingSosScreen> {
  final TapThrottle _throttle = TapThrottle();
  Timer? _escalationTimer;
  int _secondsLeft = 12;
  GeoPoint _responderPosition = GeoPoint.caregiverApproachStart;
  bool _didAckLocally = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      VibrationService.of(context).sosCriticalAlert();
      unawaited(
        LocationService.of(context)
            .getCurrentOrFallback(fallback: GeoPoint.caregiverApproachStart)
            .then((pos) {
              if (mounted) {
                _responderPosition = pos;
              }
            }),
      );
    });
    _escalationTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsLeft > 0) {
        setState(() => _secondsLeft--);
        VibrationService.of(context).sosTick();
      } else {
        timer.cancel();
      }
    });
  }

  @override
  void dispose() {
    _escalationTimer?.cancel();
    super.dispose();
  }

  void _acknowledgeAndProceed(BuildContext context) {
    _throttle.run(() {
      _didAckLocally = true;
      _escalationTimer?.cancel();
      VibrationService.of(context).confirm();
      final caregiverName = context.read<AuthCubit>().state.firstName;
      context.read<FamilyAlertsCubit>().acknowledgeAlert(
        widget.alert.alertId,
        caregiverName,
        responderLat: _responderPosition.latitude,
        responderLng: _responderPosition.longitude,
      );
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => FamilyActiveSosScreen(alertId: widget.alert.alertId),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final linkedElder = context
        .watch<LinkedEldersCubit>()
        .state
        .where((e) => e.elderId == widget.alert.elderId)
        .firstOrNull;
    final elderZone = context.watch<SafeZoneCubit>().zoneFor(
      widget.alert.elderId,
    );
    final sosPoint =
        (widget.alert.lat != null && widget.alert.lng != null)
        ? GeoPoint(widget.alert.lat!, widget.alert.lng!)
        : GeoPoint(elderZone.centerLat, elderZone.centerLng);
    final elderPhone = (linkedElder?.phone.isNotEmpty ?? false)
        ? linkedElder!.phone
        : '0100 123 4567';

    return BlocListener<FamilyAlertsCubit, List<EmergencyAlertRecord>>(
      listener: (context, alerts) {
        if (_didAckLocally) return;
        final current = alerts
            .where((a) => a.alertId == widget.alert.alertId)
            .firstOrNull;
        if (current == null) return;
        if (current.status == AlertEscalationStatus.cancelled ||
            current.status == AlertEscalationStatus.resolved) {
          _escalationTimer?.cancel();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                l10n.isArabic
                    ? 'تم إلغاء تنبيه الطوارئ — ${widget.alert.elderName} بخير'
                    : 'Emergency cancelled — ${widget.alert.elderName} is safe',
              ),
            ),
          );
          Navigator.of(context).maybePop();
        } else if (current.status == AlertEscalationStatus.acknowledged) {
          _escalationTimer?.cancel();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                l10n.helpRespondedBanner(current.respondedBy ?? 'فرد من العائلة'),
              ),
            ),
          );
          Navigator.of(context).maybePop();
        }
      },
      child: RafiqMeshScaffold(
      body: Column(
        children: [
          RafiqSkyHeader(
            isEmergency: true,
            title: l10n.famIncomingSosTitle,
            subtitle:
                '${widget.alert.elderName} · ${l10n.digits(widget.alert.sourceLabel(isArabic: l10n.isArabic))}',
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RafiqFrostedCard(
                    borderColor: c.emergency,
                    child: Row(
                      children: [
                        RafiqCircularRing(
                          progress: _secondsLeft / 12.0,
                          size: 68,
                          strokeWidth: 7,
                          color: c.emergency,
                          center: Text(
                            l10n.isArabic
                                ? '${l10n.digits(_secondsLeft)}ث'
                                : '${_secondsLeft}s',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: c.emergency,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.isArabic
                                    ? 'أنت جهة الاتصال رقم ١ في الأولوية'
                                    : 'You are Priority #1 Responder',
                                style: TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w800,
                                  color: c.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                l10n.isArabic
                                    ? 'ينتقل التنبيه تلقائياً لـ طارق بعد انتهاء العداد.'
                                    : 'Escalates automatically to Tarek if unanswered.',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: c.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  RafiqMapView(
                    center: sosPoint,
                    zoom: 16.0,
                    height: 200,
                    markers: [
                      RafiqMapMarker(
                        id: 'sos_incoming_pin',
                        point: sosPoint,
                        title: widget.alert.elderName,
                        subtitle: widget.alert.address,
                        color: c.emergency,
                        isElder: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  RafiqFrostedCard(
                    padding: const EdgeInsets.all(14),
                    borderRadius: 18,
                    child: Row(
                      children: [
                        Icon(Icons.location_on_rounded, color: c.emergency),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            l10n.digits(widget.alert.address),
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // 72dp Green Primary Acknowledge Button per Figma 223:3876
                  SizedBox(
                    height: 72,
                    child: ElevatedButton.icon(
                      onPressed: () => _acknowledgeAndProceed(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: c.success,
                        foregroundColor: Colors.white,
                        shape: const StadiumBorder(),
                        elevation: 4,
                      ),
                      icon: const Icon(Icons.directions_car_rounded, size: 26),
                      label: Text(
                        l10n.famAckOnMyWayBtn,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 52,
                          child: OutlinedButton.icon(
                            onPressed: () {
                              ExternalLauncherService.of(
                                context,
                              ).dialPhone(elderPhone);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    l10n.callingMsg(
                                      widget.alert.elderName,
                                      elderPhone,
                                    ),
                                  ),
                                ),
                              );
                            },
                            style: OutlinedButton.styleFrom(
                              backgroundColor: c.surface,
                              shape: const StadiumBorder(),
                            ),
                            icon: Icon(
                              Icons.phone_in_talk_rounded,
                              color: c.primary,
                            ),
                            label: Text(
                              l10n.isArabic ? 'اتصال بالوالد' : 'Call Elder',
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SizedBox(
                          height: 52,
                          child: ElevatedButton.icon(
                            onPressed: () {
                              ExternalLauncherService.of(
                                context,
                              ).dialPhone('123');
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    l10n.callingMsg('123 EMS', '123'),
                                  ),
                                ),
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: c.emergency,
                              foregroundColor: Colors.white,
                              shape: const StadiumBorder(),
                            ),
                            icon: const Icon(Icons.emergency_rounded),
                            label: Text(l10n.isArabic ? 'الإسعاف 123' : '123'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
    );
  }
}
