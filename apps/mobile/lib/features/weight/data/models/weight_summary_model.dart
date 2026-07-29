import 'package:mobile/features/weight/data/models/weight_entry_model.dart';
import 'package:mobile/features/weight/domain/entities/weight_summary.dart';

/// JSON DTO for `GET /api/v1/weight-entries`. Cached in Hive as a raw
/// `Map<String, dynamic>` (via `toJson`/`fromJson`), matching
/// `InsightsSummaryModel`'s precedent for a single infrequently-changing
/// aggregate response.
class WeightSummaryModel {
  const WeightSummaryModel({
    required this.entries,
    required this.trend,
    required this.currentWeightKg,
    required this.startingWeightKg,
    required this.changeKg,
    required this.goalWeightKg,
    required this.remainingToGoalKg,
  });

  factory WeightSummaryModel.fromJson(Map<String, dynamic> json) {
    final entriesJson = (json['entries'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    final trendJson = (json['trend'] as List<dynamic>)
        .cast<Map<String, dynamic>>();

    return WeightSummaryModel(
      entries: [
        for (final entry in entriesJson) WeightEntryModel.fromJson(entry),
      ],
      trend: [
        for (final point in trendJson)
          WeightTrendPointModel(
            date: DateTime.parse(point['date'] as String),
            weightKg: (point['weight_kg'] as num).toDouble(),
          ),
      ],
      currentWeightKg: (json['current_weight_kg'] as num?)?.toDouble(),
      startingWeightKg: (json['starting_weight_kg'] as num?)?.toDouble(),
      changeKg: (json['change_kg'] as num?)?.toDouble(),
      goalWeightKg: (json['goal_weight_kg'] as num?)?.toDouble(),
      remainingToGoalKg: (json['remaining_to_goal_kg'] as num?)?.toDouble(),
    );
  }

  final List<WeightEntryModel> entries;
  final List<WeightTrendPointModel> trend;

  final double? currentWeightKg;
  final double? startingWeightKg;
  final double? changeKg;
  final double? goalWeightKg;
  final double? remainingToGoalKg;

  Map<String, dynamic> toJson() {
    return {
      'entries': [
        for (final entry in entries)
          {
            'id': entry.id,
            'weight_kg': entry.weightKg,
            'logged_at': entry.loggedAt.toIso8601String().split('T').first,
          },
      ],
      'trend': [
        for (final point in trend)
          {
            'date': point.date.toIso8601String().split('T').first,
            'weight_kg': point.weightKg,
          },
      ],
      'current_weight_kg': currentWeightKg,
      'starting_weight_kg': startingWeightKg,
      'change_kg': changeKg,
      'goal_weight_kg': goalWeightKg,
      'remaining_to_goal_kg': remainingToGoalKg,
    };
  }

  WeightSummary toEntity() => WeightSummary(
    entries: [for (final entry in entries) entry.toEntity()],
    trend: [
      for (final point in trend)
        WeightTrendPoint(date: point.date, weightKg: point.weightKg),
    ],
    currentWeightKg: currentWeightKg,
    startingWeightKg: startingWeightKg,
    changeKg: changeKg,
    goalWeightKg: goalWeightKg,
    remainingToGoalKg: remainingToGoalKg,
  );
}

class WeightTrendPointModel {
  const WeightTrendPointModel({required this.date, required this.weightKg});

  final DateTime date;
  final double weightKg;
}
