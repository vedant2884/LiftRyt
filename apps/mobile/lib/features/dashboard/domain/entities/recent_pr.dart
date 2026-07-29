import 'package:flutter/foundation.dart';

/// Defined now so the widget contract is stable — always `null` until the
/// Workout Logger + Exercise Library phases produce per-set data. See
/// `docs/ARCHITECTURE.md`.
@immutable
class RecentPr {
  const RecentPr({
    required this.exerciseName,
    required this.weightKg,
    required this.reps,
    required this.estimatedOneRepMaxKg,
    required this.achievedAt,
  });

  final String exerciseName;
  final double weightKg;
  final int reps;
  final double estimatedOneRepMaxKg;
  final DateTime achievedAt;
}
