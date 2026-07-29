import 'package:mobile/core/error/result.dart';
import 'package:mobile/core/network/network_info.dart';
import 'package:mobile/features/workout/domain/entities/active_workout_session.dart';
import 'package:mobile/features/workout/domain/repositories/pending_workout_repository.dart';
import 'package:mobile/features/workout/domain/repositories/workout_repository.dart';

/// Attempts to upload any workouts finished while offline. Run opportunely
/// (see `workout_providers.dart`) rather than on a background timer or a
/// connectivity-change listener — simpler, and sufficient: the moment the
/// user opens the Log tab again, anything queued gets a chance to sync.
class SyncPendingWorkoutsUseCase {
  const SyncPendingWorkoutsUseCase(
    this._pendingWorkoutRepository,
    this._workoutRepository,
    this._networkInfo,
  );

  final PendingWorkoutRepository _pendingWorkoutRepository;
  final WorkoutRepository _workoutRepository;
  final NetworkInfo _networkInfo;

  /// Returns the number of workouts successfully synced.
  Future<int> call() async {
    final pending = _pendingWorkoutRepository.getAll();
    if (pending.isEmpty || !await _networkInfo.isConnected) {
      return 0;
    }

    final stillPending = <ActiveWorkoutSession>[];
    var syncedCount = 0;
    for (final session in pending) {
      final result = await _workoutRepository.create(session);
      switch (result) {
        case Ok():
          syncedCount++;
        case Err():
          stillPending.add(session);
      }
    }

    await _pendingWorkoutRepository.replaceAll(stillPending);
    return syncedCount;
  }
}
