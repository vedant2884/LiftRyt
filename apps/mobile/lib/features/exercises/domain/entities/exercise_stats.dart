import 'package:flutter/foundation.dart';
import 'package:mobile/features/exercises/domain/entities/exercise.dart';
import 'package:mobile/features/exercises/domain/entities/exercise_intelligence.dart';

@immutable
class PersonalBest {
  const PersonalBest({
    required this.weightKg,
    required this.reps,
    required this.estimatedOneRmKg,
  });

  final double weightKg;
  final int reps;
  final double estimatedOneRmKg;
}

/// Derived from workout history, never stored — see the backend's
/// `analytics_service.exercise_stats`. The quick-glance figures shown at
/// the top of Exercise Detail; `ExerciseIntelligence` below is the deeper
/// dive.
@immutable
class ExerciseStats {
  const ExerciseStats({
    required this.timesPerformed,
    required this.lastPerformedAt,
    required this.personalBest,
  });

  final int timesPerformed;
  final DateTime? lastPerformedAt;
  final PersonalBest? personalBest;
}

@immutable
class ExerciseDetail {
  const ExerciseDetail({
    required this.exercise,
    required this.stats,
    required this.notes,
    required this.intelligence,
  });

  final Exercise exercise;
  final ExerciseStats stats;

  /// Always present regardless of performance history — a personal note
  /// can be written before ever logging the exercise.
  final String? notes;

  /// `null` until the exercise has been performed at least once.
  final ExerciseIntelligence? intelligence;
}
