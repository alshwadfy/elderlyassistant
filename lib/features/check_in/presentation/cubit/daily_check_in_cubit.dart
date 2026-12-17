import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/error/app_failure.dart';
import '../../../../core/network/rafiq_api_client.dart';

class DailyCheckInState extends Equatable {
  const DailyCheckInState({
    this.mood = 'happy',
    this.tookMedicines = true,
    this.drankWater = true,
    this.movedToday = false,
    this.isSubmitting = false,
    this.lastSubmittedAt,
    this.errorMessage,
  });

  final String mood;
  final bool tookMedicines;
  final bool drankWater;
  final bool movedToday;
  final bool isSubmitting;
  final DateTime? lastSubmittedAt;
  final String? errorMessage;

  DailyCheckInState copyWith({
    String? mood,
    bool? tookMedicines,
    bool? drankWater,
    bool? movedToday,
    bool? isSubmitting,
    DateTime? lastSubmittedAt,
    String? errorMessage,
    bool clearError = false,
  }) {
    return DailyCheckInState(
      mood: mood ?? this.mood,
      tookMedicines: tookMedicines ?? this.tookMedicines,
      drankWater: drankWater ?? this.drankWater,
      movedToday: movedToday ?? this.movedToday,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      lastSubmittedAt: lastSubmittedAt ?? this.lastSubmittedAt,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
    mood,
    tookMedicines,
    drankWater,
    movedToday,
    isSubmitting,
    lastSubmittedAt,
    errorMessage,
  ];
}

class DailyCheckInCubit extends Cubit<DailyCheckInState> {
  DailyCheckInCubit({RafiqApiClient? apiClient})
    : _apiClient = apiClient ?? RafiqApiClient(),
      super(const DailyCheckInState());

  final RafiqApiClient _apiClient;

  void selectMood(String mood) =>
      emit(state.copyWith(mood: mood, clearError: true));
  void toggleMedicines() =>
      emit(state.copyWith(tookMedicines: !state.tookMedicines));
  void toggleWater() => emit(state.copyWith(drankWater: !state.drankWater));
  void toggleMovement() => emit(state.copyWith(movedToday: !state.movedToday));

  Future<bool> submitCheckIn({
    String userId = 'elder_nadia',
    int? waterCups,
    int? walkingMinutes,
  }) async {
    if (state.isSubmitting) return false;
    emit(state.copyWith(isSubmitting: true, clearError: true));

    final Result<bool> result;
    try {
      result = await _apiClient.submitDailyCheckIn(
        userId: userId,
        mood: state.mood,
        tookMedicines: state.tookMedicines,
        drankWater: state.drankWater,
        movedToday: state.movedToday,
        waterCups: waterCups,
        walkingMinutes: walkingMinutes,
      );
    } catch (e) {
      if (!isClosed) {
        emit(state.copyWith(isSubmitting: false, errorMessage: e.toString()));
      }
      return false;
    }

    if (isClosed) return false;
    return result.fold(
      onSuccess: (ok) {
        if (ok) {
          emit(
            state.copyWith(
              isSubmitting: false,
              lastSubmittedAt: DateTime.now(),
              clearError: true,
            ),
          );
          return true;
        }
        emit(
          state.copyWith(
            isSubmitting: false,
            errorMessage: 'Failed to submit check-in',
          ),
        );
        return false;
      },
      onFailure: (failure) {
        emit(
          state.copyWith(isSubmitting: false, errorMessage: failure.message),
        );
        return false;
      },
    );
  }
}
