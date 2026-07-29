import 'package:mobile/features/workout/domain/entities/active_workout_session.dart';

/// A local-only queue of *finished* sessions that couldn't sync yet (no
/// connection, or a transient server error) — this is what makes "Offline
/// Logging" actually safe: finishing a workout offline never loses it, it
/// just waits here until `SyncPendingWorkoutsUseCase` gets a connection.
abstract interface class PendingWorkoutRepository {
  List<ActiveWorkoutSession> getAll();

  Future<void> add(ActiveWorkoutSession session);

  Future<void> replaceAll(List<ActiveWorkoutSession> sessions);
}
