import 'package:mobile/features/workout/domain/entities/active_exercise.dart';
import 'package:mobile/features/workout/domain/entities/active_set.dart';
import 'package:mobile/features/workout/domain/entities/active_workout_session.dart';

/// Hive persistence codec for [ActiveWorkoutSession] — round-trips through
/// `toJson`/`fromJson` as a raw map (same pattern as the Dashboard cache).
/// `toApiPayload` is separate because its shape (no `set_number`, no
/// `is_completed` — only completed sets are ever included) matches the
/// backend's `WorkoutCreate` request schema, not the local persistence
/// shape.
class ActiveWorkoutSessionModel {
  const ActiveWorkoutSessionModel({
    required this.serverId,
    required this.name,
    required this.startedAt,
    required this.exercises,
    this.notes,
  });

  factory ActiveWorkoutSessionModel.fromEntity(ActiveWorkoutSession session) {
    return ActiveWorkoutSessionModel(
      serverId: session.serverId,
      name: session.name,
      startedAt: session.startedAt,
      exercises: session.exercises,
      notes: session.notes,
    );
  }

  factory ActiveWorkoutSessionModel.fromJson(Map<String, dynamic> json) {
    final exercisesJson = (json['exercises'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    return ActiveWorkoutSessionModel(
      serverId: json['server_id'] as int?,
      name: json['name'] as String,
      startedAt: DateTime.parse(json['started_at'] as String),
      notes: json['notes'] as String?,
      exercises: [
        for (final exerciseJson in exercisesJson)
          ActiveExercise(
            exerciseId: exerciseJson['exercise_id'] as int,
            exerciseName: exerciseJson['exercise_name'] as String,
            sets: [
              for (final setJson
                  in (exerciseJson['sets'] as List<dynamic>)
                      .cast<Map<String, dynamic>>())
                ActiveSet(
                  weightKg: (setJson['weight_kg'] as num).toDouble(),
                  reps: setJson['reps'] as int,
                  isCompleted: setJson['is_completed'] as bool,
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

  ActiveWorkoutSession toEntity() {
    return ActiveWorkoutSession(
      serverId: serverId,
      name: name,
      startedAt: startedAt,
      exercises: exercises,
      notes: notes,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'server_id': serverId,
      'name': name,
      'started_at': startedAt.toIso8601String(),
      'notes': notes,
      'exercises': [
        for (final exercise in exercises)
          {
            'exercise_id': exercise.exerciseId,
            'exercise_name': exercise.exerciseName,
            'sets': [
              for (final set in exercise.sets)
                {
                  'weight_kg': set.weightKg,
                  'reps': set.reps,
                  'is_completed': set.isCompleted,
                },
            ],
          },
      ],
    };
  }

  /// Only ever called with a session whose sets are already all completed
  /// (see `FinishWorkoutUseCase`, which strips incomplete ones first).
  Map<String, dynamic> toApiPayload({DateTime? completedAt}) {
    return {
      'name': name,
      'started_at': startedAt.toIso8601String(),
      if (completedAt != null) 'completed_at': completedAt.toIso8601String(),
      if (notes != null) 'notes': notes,
      'exercises': [
        for (final exercise in exercises)
          {
            'exercise_id': exercise.exerciseId,
            'sets': [
              for (final set in exercise.sets)
                {'weight_kg': set.weightKg, 'reps': set.reps},
            ],
          },
      ],
    };
  }
}
