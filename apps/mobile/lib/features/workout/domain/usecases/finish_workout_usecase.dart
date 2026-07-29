import 'package:mobile/core/error/result.dart';
import 'package:mobile/core/network/network_info.dart';
import 'package:mobile/features/workout/domain/entities/active_exercise.dart';
import 'package:mobile/features/workout/domain/entities/active_workout_session.dart';
import 'package:mobile/features/workout/domain/entities/workout_completion_result.dart';
import 'package:mobile/features/workout/domain/repositories/active_workout_repository.dart';
import 'package:mobile/features/workout/domain/repositories/pending_workout_repository.dart';
import 'package:mobile/features/workout/domain/repositories/workout_repository.dart';

/// Only for finishing a brand-new session (`session.serverId == null`) —
/// editing an already-synced workout is a separate, quieter save flow (see
/// `workout_providers.dart`'s `SaveWorkoutEditController`) that doesn't
/// re-trigger the celebration screen.
///
/// Never fails outright: the completion screen must appear the instant
/// "Finish" is tapped (immediate feedback), using locally-computed stats,
/// regardless of connectivity. If sync succeeds, the returned result is
/// server-enriched (PRs, volume vs. last time); if it can't sync right now,
/// the session is queued in [PendingWorkoutRepository] — nothing is lost —
/// and the result falls back to local-only counts.
class FinishWorkoutUseCase {
  const FinishWorkoutUseCase(
    this._workoutRepository,
    this._activeWorkoutRepository,
    this._pendingWorkoutRepository,
    this._networkInfo,
  );

  final WorkoutRepository _workoutRepository;
  final ActiveWorkoutRepository _activeWorkoutRepository;
  final PendingWorkoutRepository _pendingWorkoutRepository;
  final NetworkInfo _networkInfo;

  Future<WorkoutCompletionResult> call(ActiveWorkoutSession session) async {
    final finishedAt = DateTime.now();
    final loggedExercises = [
      for (final exercise in session.exercises)
        if (exercise.sets.any((s) => s.isCompleted))
          ActiveExercise(
            exerciseId: exercise.exerciseId,
            exerciseName: exercise.exerciseName,
            sets: exercise.sets.where((s) => s.isCompleted).toList(),
          ),
    ];
    final finishedSession = session.copyWith(exercises: loggedExercises);

    final localResult = WorkoutCompletionResult(
      durationSeconds: finishedAt.difference(session.startedAt).inSeconds,
      totalExercises: loggedExercises.length,
      totalSets: finishedSession.completedSetCount,
      totalVolumeKg: finishedSession.volumeKg,
      volumeDeltaVsLastKg: null,
      personalRecords: const [],
      isSynced: false,
    );

    await _activeWorkoutRepository.clear();

    if (!await _networkInfo.isConnected) {
      await _pendingWorkoutRepository.add(finishedSession);
      return localResult;
    }

    final syncResult = await _workoutRepository.create(finishedSession);
    switch (syncResult) {
      case Ok(:final value):
        final (_, summary) = value;
        return summary ?? localResult;
      case Err():
        await _pendingWorkoutRepository.add(finishedSession);
        return localResult;
    }
  }
}
