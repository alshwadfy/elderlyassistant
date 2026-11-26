import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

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
    this.destinationPoint = GeoPoint.heliopolisHome,
  });

  final int currentStepIndex;
  final bool isVoiceGuidanceActive;
  final String? destinationName;
  final String? destinationAddress;
  final GeoPoint destinationPoint;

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
      instructionAr: 'انعطف يميناً نحو حديقة الحي',
      instructionEn: 'Turn right toward the neighborhood park',
      subInstructionAr: 'استمر 200 متر بمحاذاة الحديقة',
      subInstructionEn: 'Continue 200 m alongside the park',
      distanceMeters: 420,
      minutesRemaining: 5,
      progress: 0.36,
    ),
    WayHomeStep(
      instructionAr: 'استمر للأمام في شارع الجلاء',
      instructionEn: 'Continue straight on Al-Galaa St',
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

  WayHomeStep get currentStep => routeSteps[currentStepIndex];
  bool get hasArrived => currentStepIndex >= routeSteps.length - 1;

  List<GeoPoint> get routePolyline {
    const start = GeoPoint.heliopolisWalkStart;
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
          ? GeoPoint.heliopolisHome
          : (destinationPoint ?? this.destinationPoint),
    );
  }

  @override
  List<Object?> get props => [
    currentStepIndex,
    isVoiceGuidanceActive,
    destinationName,
    destinationAddress,
    destinationPoint,
  ];
}

class WayHomeCubit extends Cubit<WayHomeState> {
  WayHomeCubit() : super(const WayHomeState());

  void setDestination({String? name, String? address, GeoPoint? point}) {
    emit(
      WayHomeState(
        currentStepIndex: 0,
        isVoiceGuidanceActive: false,
        destinationName: name,
        destinationAddress: address,
        destinationPoint: point ?? GeoPoint.heliopolisHome,
      ),
    );
  }

  void toggleVoiceGuidance() {
    emit(state.copyWith(isVoiceGuidanceActive: !state.isVoiceGuidanceActive));
  }

  void advanceStep() {
    if (state.currentStepIndex < WayHomeState.routeSteps.length - 1) {
      emit(state.copyWith(currentStepIndex: state.currentStepIndex + 1));
    } else {
      emit(state.copyWith(currentStepIndex: 0));
    }
  }

  void resetRoute() {
    emit(state.copyWith(currentStepIndex: 0, isVoiceGuidanceActive: false));
  }
}
