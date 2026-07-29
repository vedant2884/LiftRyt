import 'package:flutter/foundation.dart';

/// A row in the workout history list — deliberately lighter than
/// `WorkoutDetail`, no exercise/set breakdown.
@immutable
class WorkoutSummary {
  const WorkoutSummary({
    required this.id,
    required this.name,
    required this.startedAt,
    required this.completedAt,
    required this.exerciseCount,
    required this.setCount,
    required this.volumeKg,
  });

  final int id;
  final String name;
  final DateTime startedAt;
  final DateTime? completedAt;
  final int exerciseCount;
  final int setCount;
  final double volumeKg;
}
