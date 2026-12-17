import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/network/rafiq_api_client.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/utils/arabic_digits.dart';

class WayHomeStep extends Equatable {
  const WayHomeStep({
    required this.instructionAr,
    required this.instructionEn,
    required this.subInstructionAr,
    required this.subInstructionEn,
    required this.distanceMeters,
    required this.minutesRemaining,
    required this.progress,
  });

  final String instructionAr;
  final String instructionEn;
  final String subInstructionAr;
  final String subInstructionEn;
  final int distanceMeters;
  final int minutesRemaining;
  final double progress;

  String instruction({required bool isArabic}) =>
      isArabic ? instructionAr : instructionEn;
  String subInstruction({required bool isArabic}) =>
      isArabic ? subInstructionAr : subInstructionEn;

  @override
  List<Object?> get props => [
    instructionAr,
    instructionEn,
    subInstructionAr,
    subInstructionEn,
    distanceMeters,
    minutesRemaining,
    progress,
  ];
}

class WayHomeState extends Equatable {
  const WayHomeState({
    this.currentStepIndex = 0,
    this.isVoiceGuidanceActive = false,
    this.destinationName,
    this.destinationAddress,
    this.destinationPoint = GeoPoint.agamiHome,
    this.originPoint = GeoPoint.agamiWalkStart,
    this.customSteps,
    this.customPolyline,
    this.isLoadingRoute = false,
  });

  final int currentStepIndex;
  final bool isVoiceGuidanceActive;
  final String? destinationName;
  final String? destinationAddress;
  final GeoPoint destinationPoint;
  final GeoPoint originPoint;
  final List<WayHomeStep>? customSteps;
  final List<GeoPoint>? customPolyline;
  final bool isLoadingRoute;

  static const List<WayHomeStep> routeSteps = [
    WayHomeStep(
      instructionAr: 'امشِ للأمام 100 متر',
      instructionEn: 'Walk straight ahead 100 m',
      subInstructionAr: 'ثم انعطف يميناً · خطوة بخطوة',
      subInstructionEn: 'Then turn right · Step by step',
      distanceMeters: 600,
      minutesRemaining: 8,
      progress: 0.0,
    ),
    WayHomeStep(
      instructionAr: 'انعطف يميناً نحو طريق البيطاش الرئيسي',
      instructionEn: 'Turn right toward Al-Bitash Main Rd',
      subInstructionAr: 'استمر 200 متر بمحاذاة الصيدلية',
      subInstructionEn: 'Continue 200 m alongside the pharmacy',
      distanceMeters: 420,
      minutesRemaining: 5,
      progress: 0.36,
    ),
    WayHomeStep(
      instructionAr: 'استمر للأمام نحو منزلك بالعجمي',
      instructionEn: 'Continue straight toward your Al-Agami home',
      subInstructionAr: 'وجهتك قريبة جداً بعد المبنى القادم',
      subInstructionEn: 'Destination is right past the next building',
      distanceMeters: 180,
      minutesRemaining: 2,
      progress: 0.72,
    ),
    WayHomeStep(
      instructionAr: 'وصلت إلى وجهتك بسلام ✓',
      instructionEn: 'You arrived safely ✓',
      subInstructionAr: 'الحمد لله على السلامة',
      subInstructionEn: 'Safe arrival confirmed',
      distanceMeters: 0,
      minutesRemaining: 0,
      progress: 1.0,
    ),
  ];

  List<WayHomeStep> get activeSteps =>
      (customSteps != null && customSteps!.isNotEmpty)
      ? customSteps!
      : routeSteps;

  WayHomeStep get currentStep {
    final steps = activeSteps;
    final idx = currentStepIndex.clamp(0, steps.length - 1);
    return steps[idx];
  }

  bool get hasArrived => currentStepIndex >= activeSteps.length - 1;

  List<GeoPoint> get routePolyline {
    if (customPolyline != null && customPolyline!.length >= 2) {
      return customPolyline!;
    }
    final start = originPoint;
    final end = destinationPoint;
    return <GeoPoint>[
      start,
      GeoPoint(
        start.latitude + (end.latitude - start.latitude) * 0.35,
        start.longitude + (end.longitude - start.longitude) * 0.18,
      ),
      GeoPoint(
        start.latitude + (end.latitude - start.latitude) * 0.72,
        start.longitude + (end.longitude - start.longitude) * 0.68,
      ),
      end,
    ];
  }

  GeoPoint get currentPosition {
    final pts = routePolyline;
    final safeIdx = currentStepIndex.clamp(0, pts.length - 1);
    return pts[safeIdx];
  }

  String distanceSummary({required bool isArabic}) {
    final d = ArabicDigits.format(
      currentStep.distanceMeters,
      useArabic: isArabic,
    );
    final m = ArabicDigits.format(
      currentStep.minutesRemaining,
      useArabic: isArabic,
    );
    if (hasArrived) {
      return isArabic ? 'وصلت الآن · ٠ متر' : 'Arrived · 0 m';
    }
    return isArabic ? '$m دقائق · $d متر' : '$m min · $d m';
  }

  WayHomeState copyWith({
    int? currentStepIndex,
    bool? isVoiceGuidanceActive,
    String? destinationName,
    String? destinationAddress,
    GeoPoint? destinationPoint,
    GeoPoint? originPoint,
    List<WayHomeStep>? customSteps,
    bool clearCustomSteps = false,
    List<GeoPoint>? customPolyline,
    bool clearCustomPolyline = false,
    bool? isLoadingRoute,
    bool clearDestination = false,
  }) {
    return WayHomeState(
      currentStepIndex: currentStepIndex ?? this.currentStepIndex,
      isVoiceGuidanceActive:
          isVoiceGuidanceActive ?? this.isVoiceGuidanceActive,
      destinationName: clearDestination
          ? null
          : (destinationName ?? this.destinationName),
      destinationAddress: clearDestination
          ? null
          : (destinationAddress ?? this.destinationAddress),
      destinationPoint: clearDestination
          ? GeoPoint.agamiHome
          : (destinationPoint ?? this.destinationPoint),
      originPoint: originPoint ?? this.originPoint,
      customSteps: clearCustomSteps ? null : (customSteps ?? this.customSteps),
      customPolyline: clearCustomPolyline
          ? null
          : (customPolyline ?? this.customPolyline),
      isLoadingRoute: isLoadingRoute ?? this.isLoadingRoute,
    );
  }

  @override
  List<Object?> get props => [
    currentStepIndex,
    isVoiceGuidanceActive,
    destinationName,
    destinationAddress,
    destinationPoint,
    originPoint,
    customSteps,
    customPolyline,
    isLoadingRoute,
  ];
}

class WayHomeCubit extends Cubit<WayHomeState> {
  WayHomeCubit({
    RafiqApiClient? apiClient,
    LocationService? locationService,
  }) : _apiClient = apiClient,
       _locationService = locationService,
       super(const WayHomeState());

  final RafiqApiClient? _apiClient;
  final LocationService? _locationService;

  void setDestination({String? name, String? address, GeoPoint? point}) {
    emit(
      WayHomeState(
        currentStepIndex: 0,
        isVoiceGuidanceActive: false,
        destinationName: name,
        destinationAddress: address,
        destinationPoint: point ?? GeoPoint.agamiHome,
      ),
    );
  }

  /// Resets Way Home back to the elder's saved Home destination (used by Voice
  /// `OPEN_WAY_HOME` so it never stays stuck on a previous hospital).
  void resetToHome({String? homeAddress, GeoPoint? homePoint}) {
    emit(
      WayHomeState(
        currentStepIndex: 0,
        isVoiceGuidanceActive: false,
        destinationName: null,
        destinationAddress: homeAddress,
        destinationPoint: homePoint ?? GeoPoint.agamiHome,
      ),
    );
  }

  /// Fetches live turn-by-turn directions via `GET /api/way-home/route` and logs
  /// foreground GPS via `POST /api/locations/log` (`purpose: 'way_home'`).
  Future<void> loadLiveRoute({
    required String elderId,
    GeoPoint? destination,
    String? destinationName,
    String? destinationAddress,
    String mode = 'walking',
    bool locationConsentEnabled = true,
  }) async {
    final dest = destination ?? state.destinationPoint;
    emit(
      state.copyWith(
        destinationName: destinationName ?? state.destinationName,
        destinationAddress: destinationAddress ?? state.destinationAddress,
        destinationPoint: dest,
        isLoadingRoute: true,
      ),
    );

    final origin = _locationService != null
        ? await _locationService.getCurrentOrFallback(
            fallback: GeoPoint.agamiWalkStart,
            locationConsentEnabled: locationConsentEnabled,
          )
        : GeoPoint.agamiWalkStart;

    if (isClosed) return;
    final api = _apiClient;
    if (api == null || !api.isLiveConfigured) {
      emit(state.copyWith(originPoint: origin, isLoadingRoute: false));
      return;
    }

    unawaited(
      api.logForegroundLocation(
        elderId: elderId,
        lat: origin.latitude,
        lng: origin.longitude,
        purpose: 'way_home',
        address: destinationAddress ?? state.destinationAddress,
      ),
    );

    final res = await api.fetchWayHomeRoute(
      originLat: origin.latitude,
      originLng: origin.longitude,
      destLat: dest.latitude,
      destLng: dest.longitude,
      mode: mode,
    );
    if (isClosed) return;

    res.fold(
      onSuccess: (json) {
        final parsedSteps = _parseSteps(json);
        final parsedPoly = _parsePolyline(json);
        emit(
          state.copyWith(
            originPoint: origin,
            customSteps: parsedSteps.isNotEmpty ? parsedSteps : null,
            customPolyline: parsedPoly.length >= 2 ? parsedPoly : null,
            currentStepIndex: 0,
            isLoadingRoute: false,
          ),
        );
      },
      onFailure: (_) {
        emit(state.copyWith(originPoint: origin, isLoadingRoute: false));
      },
    );
  }

  List<WayHomeStep> _parseSteps(Map<String, dynamic> json) {
    final rawSteps = json['steps'];
    if (rawSteps is! List || rawSteps.isEmpty) return const [];
    final total = rawSteps.length;
    final out = <WayHomeStep>[];
    for (var i = 0; i < total; i++) {
      final item = rawSteps[i];
      if (item is! Map) continue;
      final map = item.map((k, v) => MapEntry(k.toString(), v));
      final instr = (map['instruction_ar'] ?? map['instruction'] ?? '')
          .toString()
          .trim();
      if (instr.isEmpty) continue;
      final instrEn = (map['instruction_en'] ?? instr).toString();
      final dist = map['distance_meters'] is num
          ? (map['distance_meters'] as num).round()
          : (int.tryParse(map['distance_meters']?.toString() ?? '') ?? 100);
      final mins = map['duration_minutes'] is num
          ? (map['duration_minutes'] as num).round()
          : (int.tryParse(map['duration_minutes']?.toString() ?? '') ??
                (dist / 75).ceil().clamp(1, 60));
      out.add(
        WayHomeStep(
          instructionAr: instr,
          instructionEn: instrEn,
          subInstructionAr: (map['sub_instruction_ar'] ?? 'خطوة بخطوة')
              .toString(),
          subInstructionEn: (map['sub_instruction_en'] ?? 'Step by step')
              .toString(),
          distanceMeters: dist,
          minutesRemaining: mins,
          progress: total > 1 ? i / total : 0.5,
        ),
      );
    }
    if (out.isNotEmpty) {
      out.add(WayHomeState.routeSteps.last);
    }
    return out;
  }

  List<GeoPoint> _parsePolyline(Map<String, dynamic> json) {
    final rawPoints = json['polyline_points'] ?? json['points'];
    if (rawPoints is! List) return const [];
    final out = <GeoPoint>[];
    for (final p in rawPoints) {
      if (p is Map) {
        final lat = p['lat'] ?? p['latitude'];
        final lng = p['lng'] ?? p['longitude'];
        if (lat is num && lng is num) {
          out.add(GeoPoint(lat.toDouble(), lng.toDouble()));
        }
      }
    }
    return out;
  }

  void toggleVoiceGuidance() {
    emit(state.copyWith(isVoiceGuidanceActive: !state.isVoiceGuidanceActive));
  }

  void advanceStep() {
    final steps = state.activeSteps;
    if (state.currentStepIndex < steps.length - 1) {
      emit(state.copyWith(currentStepIndex: state.currentStepIndex + 1));
    } else {
      emit(state.copyWith(currentStepIndex: 0));
    }
  }

  void resetRoute() {
    emit(state.copyWith(currentStepIndex: 0, isVoiceGuidanceActive: false));
  }
}
