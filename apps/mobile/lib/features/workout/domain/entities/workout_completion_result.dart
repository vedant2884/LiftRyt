import 'package:flutter/foundation.dart';
import 'package:mobile/features/workout/domain/entities/personal_record.dart';

/// Powers the "Great Session" celebration screen. [isSynced] distinguishes a
/// server-enriched result (has PRs and a volume comparison) from a
/// local-only fallback built when finishing while offline (core counts
/// only — see `finish_workout_usecase.dart`).
@immutable
class WorkoutCompletionResult {
  const WorkoutCompletionResult({
    required this.durationSeconds,
    required this.totalExercises,
    required this.totalSets,
    required this.totalVolumeKg,
    required this.volumeDeltaVsLastKg,
    required this.personalRecords,
    required this.isSynced,
  });

  final int durationSeconds;
  final int totalExercises;
  final int totalSets;
  final double totalVolumeKg;
  final double? volumeDeltaVsLastKg;
  final List<PersonalRecord> personalRecords;
  final bool isSynced;
}
