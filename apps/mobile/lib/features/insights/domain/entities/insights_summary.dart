import 'package:flutter/foundation.dart';
import 'package:mobile/core/entities/insight_item.dart';

@immutable
class WeeklySessionPoint {
  const WeeklySessionPoint({
    required this.weekStart,
    required this.sessionCount,
  });

  final DateTime weekStart;
  final int sessionCount;
}

@immutable
class WeeklyVolumePoint {
  const WeeklyVolumePoint({required this.weekStart, required this.volumeKg});

  final DateTime weekStart;
  final double volumeKg;
}

@immutable
class ConsistencySummary {
  const ConsistencySummary({
    required this.weeklySessions,
    required this.currentStreakDays,
    required this.last4WeeksSessions,
    required this.prior4WeeksSessions,
    required this.deltaPct,
  });

  final List<WeeklySessionPoint> weeklySessions;
  final int currentStreakDays;
  final int last4WeeksSessions;
  final int prior4WeeksSessions;
  final double? deltaPct;
}

@immutable
class VolumeSummary {
  const VolumeSummary({
    required this.weeklyVolumeKg,
    required this.last4WeeksVolumeKg,
    required this.prior4WeeksVolumeKg,
    required this.deltaPct,
  });

  final List<WeeklyVolumePoint> weeklyVolumeKg;
  final double last4WeeksVolumeKg;
  final double prior4WeeksVolumeKg;
  final double? deltaPct;
}

@immutable
class MuscleBalanceEntry {
  const MuscleBalanceEntry({
    required this.muscle,
    required this.volumeKg,
    required this.sessionCount,
    required this.sharePct,
  });

  final String muscle;
  final double volumeKg;
  final int sessionCount;
  final double sharePct;
}

@immutable
class MoverExercise {
  const MoverExercise({
    required this.exerciseId,
    required this.exerciseName,
    required this.changePct,
    required this.currentOneRmKg,
  });

  final int exerciseId;
  final String exerciseName;
  final double changePct;
  final double currentOneRmKg;
}

@immutable
class PlateauedExercise {
  const PlateauedExercise({
    required this.exerciseId,
    required this.exerciseName,
    required this.weeksPlateaued,
  });

  final int exerciseId;
  final String exerciseName;
  final int weeksPlateaued;
}

@immutable
class Movers {
  const Movers({required this.improving, required this.plateaued});

  final List<MoverExercise> improving;
  final List<PlateauedExercise> plateaued;
}

@immutable
class RecentPr {
  const RecentPr({
    required this.exerciseId,
    required this.exerciseName,
    required this.achievedAt,
    required this.estimatedOneRmKg,
    required this.weightKg,
    required this.reps,
  });

  final int exerciseId;
  final String exerciseName;
  final DateTime achievedAt;
  final double estimatedOneRmKg;
  final double weightKg;
  final int reps;
}

/// `GET /api/v1/insights`'s full payload. When [hasEnoughData] is `false`
/// every other field is empty — the screen shows a single honest empty
/// state rather than charts built from one or two points.
@immutable
class InsightsSummary {
  const InsightsSummary({
    required this.hasEnoughData,
    required this.story,
    required this.consistency,
    required this.volume,
    required this.muscleBalance,
    required this.muscleBalanceInsight,
    required this.movers,
    required this.recentPrs,
  });

  final bool hasEnoughData;
  final List<InsightItem> story;
  final ConsistencySummary? consistency;
  final VolumeSummary? volume;
  final List<MuscleBalanceEntry> muscleBalance;
  final String? muscleBalanceInsight;
  final Movers movers;
  final List<RecentPr> recentPrs;
}
