import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/workout/domain/entities/active_workout_session.dart';
import 'package:mobile/features/workout/domain/repositories/workout_repository.dart';

class StartWorkoutUseCase {
  const StartWorkoutUseCase(this._workoutRepository);

  final WorkoutRepository _workoutRepository;

  /// If [prefillFromLast] and a previous workout named [name] exists, its
  /// exercises and sets are copied in as a starting point — the spec's
  /// "select Push Day, get Bench Press / Incline Press / ... preloaded"
  /// behavior. The user only confirms or adjusts each value, never
  /// re-enters an exercise from scratch. Silently falls back to a blank
  /// session if there's no match (a genuinely new workout name) or no
  /// connection (starting a workout must never be blocked by being
  /// offline).
  Future<ActiveWorkoutSession> call({
    required String name,
    bool prefillFromLast = true,
  }) async {
    if (prefillFromLast) {
      final result = await _workoutRepository.getLatestByName(name);
      final previous = result.when(ok: (detail) => detail, err: (_) => null);
      if (previous != null) {
        return ActiveWorkoutSession.fromWorkoutDetail(
          previous,
          asNewWorkout: true,
        );
      }
    }
    return ActiveWorkoutSession.start(name);
  }
}
