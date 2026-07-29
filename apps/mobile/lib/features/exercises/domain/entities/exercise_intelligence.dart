import 'package:flutter/foundation.dart';
import 'package:mobile/core/entities/insight_item.dart';

/// One completed session's performance on this exercise — the atomic unit
/// of the progress timeline, mirroring the backend's
/// `analytics_service.session_timeseries_for_exercise`.
@immutable
class ProgressPoint {
  const ProgressPoint({
    required this.performedAt,
    required this.workoutId,
    required this.bestWeightKg,
    required this.bestReps,
    required this.estimatedOneRmKg,
    required this.sessionVolumeKg,
  });

  final DateTime performedAt;
  final int workoutId;
  final double bestWeightKg;
  final int bestReps;
  final double estimatedOneRmKg;
  final double sessionVolumeKg;
}

/// `null` on `ExerciseDetail` until the exercise has been performed at
/// least once — every field here is meaningless without history. Built
/// entirely from real workout data server-side; nothing here is invented.
@immutable
class ExerciseIntelligence {
  const ExerciseIntelligence({
    required this.lifetimeVolumeKg,
    required this.averageWeightKg,
    required this.averageReps,
    required this.averageSetsPerSession,
    required this.trainingFrequencyPerWeek,
    required this.firstPerformedAt,
    required this.progressTimeline,
    required this.insights,
  });

  final double lifetimeVolumeKg;
  final double averageWeightKg;
  final double averageReps;
  final double averageSetsPerSession;
  final double trainingFrequencyPerWeek;
  final DateTime firstPerformedAt;
  final List<ProgressPoint> progressTimeline;
  final List<InsightItem> insights;
}
