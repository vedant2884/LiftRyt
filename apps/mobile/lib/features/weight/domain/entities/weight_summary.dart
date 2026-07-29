import 'package:flutter/foundation.dart';
import 'package:mobile/features/weight/domain/entities/weight_entry.dart';

@immutable
class WeightTrendPoint {
  const WeightTrendPoint({required this.date, required this.weightKg});

  final DateTime date;
  final double weightKg;
}

/// The single aggregate payload behind the Weight History screen: the raw
/// entries (for the list), a smoothed trend line (for the chart), and the
/// goal-progress numbers — one request, mirroring how `InsightsSummary`
/// and `DashboardSummary` each back their whole screen with one call.
@immutable
class WeightSummary {
  const WeightSummary({
    required this.entries,
    required this.trend,
    required this.currentWeightKg,
    required this.startingWeightKg,
    required this.changeKg,
    required this.goalWeightKg,
    required this.remainingToGoalKg,
  });

  final List<WeightEntry> entries;
  final List<WeightTrendPoint> trend;
  final double? currentWeightKg;
  final double? startingWeightKg;
  final double? changeKg;
  final double? goalWeightKg;
  final double? remainingToGoalKg;
}
