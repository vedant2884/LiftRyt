import 'package:flutter/foundation.dart';

/// A set within an in-progress session. `isCompleted` is purely local UI
/// state — only completed sets are ever synced to the backend (see
/// ARCHITECTURE.md's local-first decision).
@immutable
class ActiveSet {
  const ActiveSet({
    required this.weightKg,
    required this.reps,
    required this.isCompleted,
  });

  final double weightKg;
  final int reps;
  final bool isCompleted;

  ActiveSet copyWith({double? weightKg, int? reps, bool? isCompleted}) {
    return ActiveSet(
      weightKg: weightKg ?? this.weightKg,
      reps: reps ?? this.reps,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }
}
