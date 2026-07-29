import 'package:flutter/foundation.dart';
import 'package:mobile/features/workout/domain/entities/active_set.dart';

@immutable
class ActiveExercise {
  const ActiveExercise({
    required this.exerciseId,
    required this.exerciseName,
    required this.sets,
  });

  final int exerciseId;
  final String exerciseName;
  final List<ActiveSet> sets;

  ActiveExercise copyWith({List<ActiveSet>? sets}) {
    return ActiveExercise(
      exerciseId: exerciseId,
      exerciseName: exerciseName,
      sets: sets ?? this.sets,
    );
  }
}
