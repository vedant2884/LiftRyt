import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/workout/domain/entities/active_workout_session.dart';
import 'package:mobile/features/workout/domain/entities/workout_completion_result.dart';
import 'package:mobile/features/workout/domain/entities/workout_detail.dart';
import 'package:mobile/features/workout/domain/entities/workout_summary.dart';

/// Remote sync — only ever called once, when a session finishes (or when
/// editing/browsing history). The active session itself never touches this
/// while in progress; see `ActiveWorkoutRepository`.
abstract interface class WorkoutRepository {
  /// `completion_summary` is non-null only when [session] has a completed
  /// exercise/set — i.e. the backend was asked to finish it, not just save
  /// a draft.
  Future<Result<(WorkoutDetail, WorkoutCompletionResult?)>> create(
    ActiveWorkoutSession session,
  );

  Future<Result<WorkoutDetail>> update(
    int workoutId,
    ActiveWorkoutSession session,
  );

  Future<Result<void>> delete(int workoutId);

  Future<Result<List<WorkoutSummary>>> listRecent({int limit = 20});

  Future<Result<WorkoutDetail>> getDetail(int workoutId);

  Future<Result<WorkoutDetail>> getLatestByName(String name);
}
