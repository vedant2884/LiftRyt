import 'package:flutter/foundation.dart';

@immutable
class PersonalRecord {
  const PersonalRecord({
    required this.exerciseName,
    required this.weightKg,
    required this.reps,
    required this.estimatedOneRepMaxKg,
    required this.previousBestKg,
  });

  final String exerciseName;
  final double weightKg;
  final int reps;
  final double estimatedOneRepMaxKg;
  final double? previousBestKg;
}
