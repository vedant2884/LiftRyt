import 'package:flutter/foundation.dart';
import 'package:mobile/features/workout/domain/entities/active_exercise.dart';
import 'package:mobile/features/workout/domain/entities/active_set.dart';
import 'package:mobile/features/workout/domain/entities/workout_detail.dart';

/// The single in-progress workout, held entirely in memory and mirrored to
/// Hive on every change — this *is* "Auto Save": instant, offline-proof,
/// survives an app kill. `serverId` is non-null only when this session began
/// as an edit of an already-synced workout; finishing then `PATCH`es
/// instead of creating a new one.
@immutable
class ActiveWorkoutSession {
  const ActiveWorkoutSession({
    required this.serverId,
    required this.name,
    required this.startedAt,
    required this.exercises,
    this.notes,
  });

  factory ActiveWorkoutSession.start(String name) {
    return ActiveWorkoutSession(
      serverId: null,
      name: name,
      startedAt: DateTime.now(),
      exercises: const [],
    );
  }

  /// Seeds a new session from a previously-synced workout — used for
  /// "copy last workout" prefill, editing, and duplicating. Prefilled sets
  /// start uncompleted (even if [asNewWorkout] copies exact past values) so
  /// the user still confirms each one; that single tap is also their chance
  /// to adjust today's numbers instead of blindly repeating last time's.
  factory ActiveWorkoutSession.fromWorkoutDetail(
    WorkoutDetail detail, {
    required bool asNewWorkout,
  }) {
    return ActiveWorkoutSession(
      serverId: asNewWorkout ? null : detail.id,
      name: detail.name,
      startedAt: asNewWorkout ? DateTime.now() : detail.startedAt,
      notes: detail.notes,
      exercises: [
        for (final exercise in detail.exercises)
          ActiveExercise(
            exerciseId: exercise.exerciseId,
            exerciseName: exercise.exerciseName,
            sets: [
              for (final set in exercise.sets)
                ActiveSet(
                  weightKg: set.weightKg,
                  reps: set.reps,
                  isCompleted: !asNewWorkout,
                ),
            ],
          ),
      ],
    );
  }

  final int? serverId;
  final String name;
  final DateTime startedAt;
  final List<ActiveExercise> exercises;
  final String? notes;

  int get exerciseCount => exercises.length;

  int get completedSetCount =>
      exercises.expand((e) => e.sets).where((s) => s.isCompleted).length;

  double get volumeKg => exercises
      .expand((e) => e.sets)
      .where((s) => s.isCompleted)
      .fold(0, (sum, s) => sum + s.weightKg * s.reps);

  ActiveWorkoutSession copyWith({
    List<ActiveExercise>? exercises,
    String? notes,
  }) {
    return ActiveWorkoutSession(
      serverId: serverId,
      name: name,
      startedAt: startedAt,
      exercises: exercises ?? this.exercises,
      notes: notes ?? this.notes,
    );
  }
}
