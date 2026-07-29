import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/workout/domain/entities/workout_detail.dart';
import 'package:mobile/features/workout/domain/entities/workout_summary.dart';
import 'package:mobile/features/workout/presentation/providers/active_workout_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'workout_history_providers.g.dart';

@riverpod
Future<List<WorkoutSummary>> recentWorkouts(Ref ref) async {
  final result = await ref.watch(workoutRepositoryProvider).listRecent();
  return result.when(
    ok: (workouts) => workouts,
    err: (failure) => throw failure,
  );
}

@riverpod
Future<WorkoutDetail> workoutDetail(Ref ref, int workoutId) async {
  final result = await ref
      .watch(workoutRepositoryProvider)
      .getDetail(workoutId);
  return result.when(ok: (detail) => detail, err: (failure) => throw failure);
}

/// Drives the workout-detail screen's "Save" button when editing a past
/// workout — a quieter flow than finishing a new one: no celebration
/// screen, just persists the correction and returns to the detail view.
@Riverpod(keepAlive: true)
class SaveWorkoutEditController extends _$SaveWorkoutEditController {
  @override
  FutureOr<void> build() {}

  Future<bool> save() async {
    final session = ref.read(activeWorkoutProvider);
    if (session == null || session.serverId == null) return false;

    state = const AsyncLoading();
    final result = await ref
        .read(workoutRepositoryProvider)
        .update(session.serverId!, session);
    if (!ref.mounted) return false;
    switch (result) {
      case Ok():
        await ref.read(activeWorkoutProvider.notifier).discard();
        if (!ref.mounted) return false;
        ref.invalidate(workoutDetailProvider(session.serverId!));
        ref.invalidate(recentWorkoutsProvider);
        state = const AsyncData(null);
        return true;
      case Err(:final failure):
        state = AsyncError(failure, StackTrace.current);
        return false;
    }
  }
}
