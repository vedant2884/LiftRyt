import 'package:mobile/core/entities/insight_item.dart';
import 'package:mobile/features/exercises/data/models/exercise_model.dart';
import 'package:mobile/features/exercises/domain/entities/exercise_intelligence.dart';
import 'package:mobile/features/exercises/domain/entities/exercise_stats.dart';

/// Parses `GET /api/v1/exercises/{id}`'s response — an `ExerciseRead` shape
/// with nested `stats`, `notes`, and `intelligence` — into the domain's
/// `ExerciseDetail`.
abstract final class ExerciseDetailMapper {
  static ExerciseDetail fromJson(Map<String, dynamic> json) {
    final exercise = ExerciseModel.fromJson(json).toEntity();
    final stats = json['stats'] as Map<String, dynamic>;
    final bestJson = stats['personal_best'] as Map<String, dynamic>?;
    final lastPerformedRaw = stats['last_performed_at'] as String?;
    final intelligenceJson = json['intelligence'] as Map<String, dynamic>?;

    return ExerciseDetail(
      exercise: exercise,
      stats: ExerciseStats(
        timesPerformed: stats['times_performed'] as int,
        lastPerformedAt: lastPerformedRaw == null
            ? null
            : DateTime.parse(lastPerformedRaw),
        personalBest: bestJson == null
            ? null
            : PersonalBest(
                weightKg: (bestJson['weight_kg'] as num).toDouble(),
                reps: bestJson['reps'] as int,
                estimatedOneRmKg: (bestJson['estimated_one_rm_kg'] as num)
                    .toDouble(),
              ),
      ),
      notes: json['notes'] as String?,
      intelligence: intelligenceJson == null
          ? null
          : _intelligenceFromJson(intelligenceJson),
    );
  }

  static ExerciseIntelligence _intelligenceFromJson(Map<String, dynamic> json) {
    final timelineJson = (json['progress_timeline'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    final insightsJson = (json['insights'] as List<dynamic>)
        .cast<Map<String, dynamic>>();

    return ExerciseIntelligence(
      lifetimeVolumeKg: (json['lifetime_volume_kg'] as num).toDouble(),
      averageWeightKg: (json['average_weight_kg'] as num).toDouble(),
      averageReps: (json['average_reps'] as num).toDouble(),
      averageSetsPerSession: (json['average_sets_per_session'] as num)
          .toDouble(),
      trainingFrequencyPerWeek: (json['training_frequency_per_week'] as num)
          .toDouble(),
      firstPerformedAt: DateTime.parse(json['first_performed_at'] as String),
      progressTimeline: [
        for (final point in timelineJson)
          ProgressPoint(
            performedAt: DateTime.parse(point['performed_at'] as String),
            workoutId: point['workout_id'] as int,
            bestWeightKg: (point['best_weight_kg'] as num).toDouble(),
            bestReps: point['best_reps'] as int,
            estimatedOneRmKg: (point['estimated_one_rm_kg'] as num).toDouble(),
            sessionVolumeKg: (point['session_volume_kg'] as num).toDouble(),
          ),
      ],
      insights: [
        for (final item in insightsJson)
          InsightItem(
            type: item['type'] as String,
            message: item['message'] as String,
          ),
      ],
    );
  }
}
