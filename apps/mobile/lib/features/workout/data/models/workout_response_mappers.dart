import 'package:mobile/features/workout/domain/entities/personal_record.dart';
import 'package:mobile/features/workout/domain/entities/workout_completion_result.dart';
import 'package:mobile/features/workout/domain/entities/workout_detail.dart';
import 'package:mobile/features/workout/domain/entities/workout_summary.dart';

/// Small hand-written JSON parsers for the backend's workout response
/// shapes — kept together since `workout_remote_datasource.dart` uses all
/// three, and none is complex enough alone to earn its own file.
abstract final class WorkoutResponseMappers {
  static WorkoutDetail workoutDetailFromJson(Map<String, dynamic> json) {
    final exercisesJson = (json['exercises'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    final completedAt = json['completed_at'] as String?;
    return WorkoutDetail(
      id: json['id'] as int,
      name: json['name'] as String,
      startedAt: DateTime.parse(json['started_at'] as String),
      completedAt: completedAt == null ? null : DateTime.parse(completedAt),
      notes: json['notes'] as String?,
      exercises: [
        for (final exerciseJson in exercisesJson)
          WorkoutExerciseDetail(
            exerciseId: exerciseJson['exercise_id'] as int,
            exerciseName: exerciseJson['exercise_name'] as String,
            sets: [
              for (final setJson
                  in (exerciseJson['sets'] as List<dynamic>)
                      .cast<Map<String, dynamic>>())
                WorkoutSetDetail(
                  setNumber: setJson['set_number'] as int,
                  weightKg: (setJson['weight_kg'] as num).toDouble(),
                  reps: setJson['reps'] as int,
                ),
            ],
          ),
      ],
    );
  }

  static WorkoutSummary workoutSummaryFromJson(Map<String, dynamic> json) {
    final completedAt = json['completed_at'] as String?;
    return WorkoutSummary(
      id: json['id'] as int,
      name: json['name'] as String,
      startedAt: DateTime.parse(json['started_at'] as String),
      completedAt: completedAt == null ? null : DateTime.parse(completedAt),
      exerciseCount: json['exercise_count'] as int,
      setCount: json['set_count'] as int,
      volumeKg: (json['volume_kg'] as num).toDouble(),
    );
  }

  static WorkoutCompletionResult completionResultFromJson(
    Map<String, dynamic> json,
  ) {
    final recordsJson = (json['personal_records'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    final volumeDelta = json['volume_delta_vs_last_kg'] as num?;
    return WorkoutCompletionResult(
      durationSeconds: json['duration_seconds'] as int,
      totalExercises: json['total_exercises'] as int,
      totalSets: json['total_sets'] as int,
      totalVolumeKg: (json['total_volume_kg'] as num).toDouble(),
      volumeDeltaVsLastKg: volumeDelta?.toDouble(),
      isSynced: true,
      personalRecords: [
        for (final recordJson in recordsJson)
          PersonalRecord(
            exerciseName: recordJson['exercise_name'] as String,
            weightKg: (recordJson['weight_kg'] as num).toDouble(),
            reps: recordJson['reps'] as int,
            estimatedOneRepMaxKg: (recordJson['estimated_one_rm_kg'] as num)
                .toDouble(),
            previousBestKg: (recordJson['previous_best_kg'] as num?)
                ?.toDouble(),
          ),
      ],
    );
  }
}
