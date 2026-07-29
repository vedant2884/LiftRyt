import 'package:mobile/features/workout/domain/entities/active_workout_session.dart';

/// Purely local (Hive) — the in-progress session. Never touches the
/// network; that's `WorkoutRepository`'s job, and only at the very end.
abstract interface class ActiveWorkoutRepository {
  ActiveWorkoutSession? load();

  Future<void> save(ActiveWorkoutSession session);

  Future<void> clear();
}
