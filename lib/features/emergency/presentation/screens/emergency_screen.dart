import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/maps/rafiq_map_view.dart';
import '../../../../core/services/external_launcher_service.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/rafiq_sky_header.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../auth/domain/entities/auth_session.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../family/domain/entities/emergency_contact_entity.dart';
import '../../../settings/presentation/cubit/app_settings_cubit.dart';
import '../../../settings/presentation/screens/elder_medical_card_screen.dart';
import '../bloc/emergency_bloc.dart';
import 'sos_cancelled_screen.dart';
import 'sos_exhausted_view.dart';

/// Emergency Help & Help Is Coming (`مساعدة الطوارئ` & `المساعدة في الطريق إليك`)
/// matching Figma v4 `223:832` & `223:774`:
/// - Hardware vibrations (`sosTick` per countdown second, `sosCriticalAlert` on dispatch,
///   `confirm` when responder connects, `cancel` on dismissal).
/// - Live Google Maps (`RafiqMapView`) GPS location-sharing preview.
/// - Priority numbered escalation `1 -> 2 -> 3` (`فاطمة`, `طارق`, `منى`).
class EmergencyScreen extends StatefulWidget {
  const EmergencyScreen({
    super.key,
    this.source = 'button',
    this.aiEvent,
  });

  final String source;
  final Map<String, dynamic>? aiEvent;

  @override
  State<EmergencyScreen> createState() => _EmergencyScreenState();
}

class _EmergencyScreenState extends State<EmergencyScreen> {
  final TapThrottle _throttle = TapThrottle();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      VibrationService.of(context).sosTick();
      final auth = context.read<AuthCubit>().state;
      final settings = context.read<AppSettingsCubit>().state;
      final elderId = (auth.role == UserRole.elder && auth.userId.isNotEmpty)
          ? auth.userId
          : 'elder_nadia';
      final elderName = (auth.role == UserRole.elder && auth.userName.isNotEmpty)
          ? auth.userName
          : 'الحجة نادية سعيد';
      context.read<EmergencyBloc>().add(
        EmergencySessionStarted(
          elderId: elderId,
          elderName: elderName,
          address: auth.homeAddress,
          source: widget.source,
          aiEvent: widget.aiEvent,
          locationConsentEnabled: settings.locationWhileUsingEnabled,
        ),
      );
    });
  }

  void _cancelAndExit(BuildContext context, EmergencyBloc bloc) {
    _throttle.run(() {
      final l10n = context.l10n;
      final primary = bloc.state.primaryContact;
      final wasAlreadyDispatched = bloc.state.isDispatched;
      VibrationService.of(context).cancel();
      bloc.add(const EmergencyCancelled());
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.alertCancelledSnack)));
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => SosCancelledScreen(
            primaryFamilyName: primary?.name,
            primaryFamilyPhone: primary?.phone,
            wasAlreadyDispatched: wasAlreadyDispatched,
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final emg = context.watch<EmergencyBloc>().state;
    final bloc = context.read<EmergencyBloc>();

    final String headerTitle;
    final String headerSubtitle;
    if (!emg.isDispatched) {
      headerTitle = l10n.emergencyHelpTitle;
      headerSubtitle = l10n.emergencyHelpSub;
    } else if (emg.hasResponder) {
      headerTitle = l10n.helpComingTitle;
      headerSubtitle = l10n.helpComingAckSub(emg.connectedContactName!);
    } else if (emg.allContactsExhausted) {
      headerTitle = l10n.isArabic
          ? 'لم يُجب أحد من العائلة'
          : 'No Family Answer';
      headerSubtitle = l10n.emsFallbackWarning;
    } else {
      headerTitle = l10n.helpComingTitle;
      headerSubtitle = l10n.helpComingCallingSub;
    }

    return BlocListener<EmergencyBloc, EmergencyState>(
      listenWhen: (prev, next) =>
          prev.countdownSeconds != next.countdownSeconds ||
          prev.isDispatched != next.isDispatched ||
          prev.hasResponder != next.hasResponder,
      listener: (context, state) {
        final vib = VibrationService.of(context);
        if (state.isCancelled) {
          vib.cancel();
        } else if (state.hasResponder) {
          vib.confirm();
        } else if (state.isDispatched && state.countdownSeconds == 0) {
          vib.sosCriticalAlert();
        } else if (!state.isDispatched &&
            state.countdownSeconds <
                EmergencyState.defaultCancelCountdownSeconds) {
          vib.sosTick();
        }
      },
      child: PopScope(
        canPop: true,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop && !bloc.state.isCancelled) {
            VibrationService.of(context).cancel();
            bloc.add(const EmergencyCancelled());
          }
        },
        child: RafiqMeshScaffold(
          body: Column(
            children: [
              RafiqSkyHeader(
                isEmergency: true,
                title: headerTitle,
                subtitle: headerSubtitle,
                onBack: () => _cancelAndExit(context, bloc),
                backLabel: l10n.back,
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
                  child: !emg.isDispatched
                      ? _CountdownView(
                          emg: emg,
                          onDispatch: () => _throttle.run(
                            () => bloc.add(
                              const EmergencyDispatchedImmediately(),
                            ),
                          ),
                          onCancel: () => _cancelAndExit(context, bloc),
                        )
                      : (emg.allContactsExhausted && !emg.hasResponder)
                      ? SosExhaustedView(
                          emg: emg,
                          onRetryFamily: () => _throttle.run(
                            () => bloc.add(const EmergencyEscalationRestarted()),
                          ),
                          onCancel: () => _cancelAndExit(context, bloc),
                        )
                      : _HelpIsComingView(
                          emg: emg,
                          onNextContact: () {
                            VibrationService.of(context).warning();
                            bloc.add(const EmergencyEscalatedToNextContact());
                          },
                          onSelectResponder: (contact, idx) => bloc.add(
                            EmergencyContactConnected(
                              contactName: contact.name,
                              index: idx,
                            ),
                          ),
                          onCancel: () => _cancelAndExit(context, bloc),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CountdownView extends StatelessWidget {
  const _CountdownView({
    required this.emg,
    required this.onDispatch,
    required this.onCancel,
  });

  final EmergencyState emg;
  final VoidCallback onDispatch;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final primaryFamily = emg.primaryContact;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: c.emergencySurface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: c.emergency, width: 2),
          ),
          child: Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: c.emergency,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  l10n.isArabic
                      ? '${l10n.digits(emg.countdownSeconds)}ث'
                      : '${emg.countdownSeconds}s',
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.callingInSeconds(emg.countdownSeconds),
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.autoEscalationHint,
                      style: TextStyle(
                        fontSize: 14.5,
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
        RafiqFrostedCard(
          padding: const EdgeInsets.all(14),
          borderRadius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: c.primaryContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(Icons.location_on_rounded, color: c.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.locationSharedTitle,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: c.primary,
                          ),
                        ),
                        Text(
                          l10n.digits(emg.sharedAddress),
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              RafiqMapView(
                center: GeoPoint.agamiHome,
                zoom: 16.2,
                height: 148,
                markers: [
                  RafiqMapMarker(
                    id: 'sos_gps',
                    point: GeoPoint.agamiHome,
                    title: emg.elderName,
                    subtitle: emg.sharedAddress,
                    color: c.emergency,
                    isElder: true,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 58,
          child: ElevatedButton.icon(
            onPressed: () {
              onDispatch();
              ExternalLauncherService.of(context).dialPhone('123');
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(l10n.callingMsg('123 EMS', '123'))),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: c.emergency,
              foregroundColor: Colors.white,
              shape: const StadiumBorder(),
            ),
            icon: const Icon(Icons.emergency_rounded),
            label: Text(l10n.callEmsBtn),
          ),
        ),
        const SizedBox(height: 12),
        RafiqGradientButton(
          label: primaryFamily != null
              ? l10n.callPrimaryFamilyBtn(
                  primaryFamily.name,
                  primaryFamily.relation,
                )
              : l10n.callPrimaryFamilyBtn('فاطمة', 'الابنة'),
          icon: Icons.phone_in_talk_rounded,
          onPressed: onDispatch,
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 50,
          child: OutlinedButton.icon(
            onPressed: () =>
                SafeNavigator.push(context, const ElderMedicalCardScreen()),
            style: OutlinedButton.styleFrom(
              backgroundColor: c.surface,
              shape: const StadiumBorder(),
            ),
            icon: Icon(Icons.medical_information_outlined, color: c.primary),
            label: Text(
              l10n.isArabic ? 'ملفي الطبي للطوارئ' : 'Emergency Medical Card',
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 56,
          child: OutlinedButton(
            onPressed: onCancel,
            style: OutlinedButton.styleFrom(
              backgroundColor: c.surface,
              shape: const StadiumBorder(),
            ),
            child: Text(l10n.imOkayCancelCountdown),
          ),
        ),
      ],
    );
  }
}

class _HelpIsComingView extends StatelessWidget {
  const _HelpIsComingView({
    required this.emg,
    required this.onNextContact,
    required this.onSelectResponder,
    required this.onCancel,
  });

  final EmergencyState emg;
  final VoidCallback onNextContact;
  final void Function(EmergencyContactEntity contact, int index)
  onSelectResponder;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final contacts = emg.emergencyContacts;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (emg.errorMessage != null) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.warningSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.warning),
            ),
            child: Text(
              emg.errorMessage!,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: c.warning,
              ),
            ),
          ),
        ],
        RafiqMapView(
          center: GeoPoint.agamiHome,
          zoom: 15.2,
          height: 158,
          markers: [
            RafiqMapMarker(
              id: 'sos_elder',
              point: GeoPoint.agamiHome,
              title: emg.elderName,
              color: c.emergency,
              isElder: true,
            ),
            if (emg.hasResponder)
              RafiqMapMarker(
                id: 'sos_responder',
                point: GeoPoint.caregiverApproachStart,
                title: emg.connectedContactName!,
                color: c.success,
              ),
          ],
          routes: [
            if (emg.hasResponder)
              RafiqMapRoute(
                id: 'responder_eta',
                points: const [
                  GeoPoint.caregiverApproachStart,
                  GeoPoint.agamiHome,
                ],
                color: c.success,
              ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                l10n.escalationHeader,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: c.textPrimary,
                ),
              ),
            ),
            if (!AppConfig.isLiveBackendConfigured &&
                !emg.hasResponder &&
                !emg.allContactsExhausted)
              TextButton.icon(
                onPressed: onNextContact,
                icon: const Icon(Icons.skip_next_rounded, size: 18),
                label: Text(l10n.nextContactTestBtn),
              ),
          ],
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < contacts.length; i++) ...[
          _EscalationTimelineRow(
            numberLabel: l10n.digits(i + 1),
            contact: contacts[i],
            status: emg.statusForIndex(i),
            onTap: () {
              if (AppConfig.isLiveBackendConfigured) {
                ExternalLauncherService.of(context).dialPhone(contacts[i].phone);
              } else {
                onSelectResponder(contacts[i], i);
              }
            },
          ),
          if (i < contacts.length - 1) const SizedBox(height: 10),
        ],
        const SizedBox(height: 16),
        if (emg.hasResponder)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: c.successSurface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.successBorder, width: 1.5),
            ),
            child: Text(
              l10n.helpRespondedBanner(emg.connectedContactName!),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: c.success,
              ),
            ),
          )
        else if (emg.allContactsExhausted)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: c.emergencySurface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.emergencyBorder, width: 1.5),
            ),
            child: Text(
              l10n.emsFallbackWarning,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: c.emergency,
              ),
            ),
          ),
        const SizedBox(height: 12),
        SizedBox(
          height: 50,
          child: OutlinedButton.icon(
            onPressed: () =>
                SafeNavigator.push(context, const ElderMedicalCardScreen()),
            style: OutlinedButton.styleFrom(
              backgroundColor: c.surface,
              shape: const StadiumBorder(),
            ),
            icon: Icon(Icons.medical_information_outlined, color: c.primary),
            label: Text(
              l10n.isArabic ? 'ملفي الطبي للطوارئ' : 'Emergency Medical Card',
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 58,
          child: OutlinedButton(
            onPressed: onCancel,
            style: OutlinedButton.styleFrom(
              backgroundColor: c.surface,
              shape: const StadiumBorder(),
            ),
            child: Text(l10n.imOkayCancelActive),
          ),
        ),
      ],
    );
  }
}

class _EscalationTimelineRow extends StatelessWidget {
  const _EscalationTimelineRow({
    required this.numberLabel,
    required this.contact,
    required this.status,
    required this.onTap,
  });

  final String numberLabel;
  final EmergencyContactEntity contact;
  final ContactCallStatus status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;

    final (
      Color cardBorder,
      Color circleFill,
      Color circleText,
      Color badgeBg,
      Color badgeFg,
      String badgeText,
    ) = switch (status) {
      ContactCallStatus.responded => (
        c.success,
        c.successSurface,
        c.success,
        c.successSurface,
        c.success,
        l10n.contactStatusResponded,
      ),
      ContactCallStatus.calling => (
        c.primary,
        c.primaryContainer,
        c.primary,
        c.primaryContainer,
        c.primary,
        l10n.contactStatusCalling,
      ),
      ContactCallStatus.noAnswer => (
        c.emergencyBorder,
        c.emergencySurface,
        c.emergency,
        c.emergencySurface,
        c.emergency,
        l10n.contactStatusNoAnswer,
      ),
      ContactCallStatus.notCalledYet => (
        c.cardBorder,
        c.surface,
        c.textSecondary,
        c.surfaceVariant,
        c.textSecondary,
        l10n.contactStatusWaiting,
      ),
    };

    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: circleFill,
            shape: BoxShape.circle,
            border: Border.all(color: cardBorder, width: 1.6),
          ),
          alignment: Alignment.center,
          child: Text(
            numberLabel,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: circleText,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: SafeTap(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: RafiqFrostedCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              borderRadius: 18,
              borderColor: cardBorder,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          contact.name,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        Text(
                          contact.relation,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: c.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: cardBorder.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      badgeText,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: badgeFg,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
