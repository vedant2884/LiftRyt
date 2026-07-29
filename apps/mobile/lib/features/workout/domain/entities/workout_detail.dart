import 'package:flutter/foundation.dart';

@immutable
class WorkoutSetDetail {
  const WorkoutSetDetail({
    required this.setNumber,
    required this.weightKg,
    required this.reps,
  });

  final int setNumber;
  final double weightKg;
  final int reps;
}

@immutable
class WorkoutExerciseDetail {
  const WorkoutExerciseDetail({
    required this.exerciseId,
    required this.exerciseName,
    required this.sets,
  });

  final int exerciseId;
  final String exerciseName;
  final List<WorkoutSetDetail> sets;
}

/// The full read model for one synced workout — fetched to view history, or
/// to seed a new `ActiveWorkoutSession` for editing, duplicating, or
/// "copy last workout" prefill.
@immutable
class WorkoutDetail {
  const WorkoutDetail({
    required this.id,
    required this.name,
    required this.startedAt,
    required this.completedAt,
    required this.notes,
    required this.exercises,
  });

  final int id;
  final String name;
  final DateTime startedAt;
  final DateTime? completedAt;
  final String? notes;
  final List<WorkoutExerciseDetail> exercises;
}
