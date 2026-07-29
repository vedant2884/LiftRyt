import 'dart:async';

import 'package:hive_ce/hive.dart';
import 'package:mobile/core/constants/hive_boxes.dart';
import 'package:mobile/core/di/core_providers.dart';
import 'package:mobile/features/workout/data/datasources/active_workout_local_datasource.dart';
import 'package:mobile/features/workout/data/datasources/pending_workout_local_datasource.dart';
import 'package:mobile/features/workout/data/datasources/workout_remote_datasource.dart';
import 'package:mobile/features/workout/data/repositories/active_workout_repository_impl.dart';
import 'package:mobile/features/workout/data/repositories/pending_workout_repository_impl.dart';
import 'package:mobile/features/workout/data/repositories/workout_repository_impl.dart';
import 'package:mobile/features/workout/domain/entities/active_exercise.dart';
import 'package:mobile/features/workout/domain/entities/active_set.dart';
import 'package:mobile/features/workout/domain/entities/active_workout_session.dart';
import 'package:mobile/features/workout/domain/entities/workout_completion_result.dart';
import 'package:mobile/features/workout/domain/entities/workout_detail.dart';
import 'package:mobile/features/workout/domain/repositories/active_workout_repository.dart';
import 'package:mobile/features/workout/domain/repositories/pending_workout_repository.dart';
import 'package:mobile/features/workout/domain/repositories/workout_repository.dart';
import 'package:mobile/features/workout/domain/usecases/finish_workout_usecase.dart';
import 'package:mobile/features/workout/domain/usecases/start_workout_usecase.dart';
import 'package:mobile/features/workout/domain/usecases/sync_pending_workouts_usecase.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'active_workout_providers.g.dart';

@Riverpod(keepAlive: true)
ActiveWorkoutLocalDataSource activeWorkoutLocalDataSource(Ref ref) {
  return ActiveWorkoutLocalDataSource(
    Hive.box<dynamic>(HiveBoxes.activeWorkout),
  );
}

@Riverpod(keepAlive: true)
PendingWorkoutLocalDataSource pendingWorkoutLocalDataSource(Ref ref) {
  return PendingWorkoutLocalDataSource(
    Hive.box<dynamic>(HiveBoxes.activeWorkout),
  );
}

@Riverpod(keepAlive: true)
WorkoutRemoteDataSource workoutRemoteDataSource(Ref ref) {
  return WorkoutRemoteDataSource(ref.watch(dioProvider));
}

@Riverpod(keepAlive: true)
ActiveWorkoutRepository activeWorkoutRepository(Ref ref) {
  return ActiveWorkoutRepositoryImpl(
    ref.watch(activeWorkoutLocalDataSourceProvider),
  );
}

@Riverpod(keepAlive: true)
PendingWorkoutRepository pendingWorkoutRepository(Ref ref) {
  return PendingWorkoutRepositoryImpl(
    ref.watch(pendingWorkoutLocalDataSourceProvider),
  );
}

@Riverpod(keepAlive: true)
WorkoutRepository workoutRepository(Ref ref) {
  return WorkoutRepositoryImpl(ref.watch(workoutRemoteDataSourceProvider));
}

@Riverpod(keepAlive: true)
StartWorkoutUseCase startWorkoutUseCase(Ref ref) {
  return StartWorkoutUseCase(ref.watch(workoutRepositoryProvider));
}

@Riverpod(keepAlive: true)
FinishWorkoutUseCase finishWorkoutUseCase(Ref ref) {
  return FinishWorkoutUseCase(
    ref.watch(workoutRepositoryProvider),
    ref.watch(activeWorkoutRepositoryProvider),
    ref.watch(pendingWorkoutRepositoryProvider),
    ref.watch(networkInfoProvider),
  );
}

@Riverpod(keepAlive: true)
SyncPendingWorkoutsUseCase syncPendingWorkoutsUseCase(Ref ref) {
  return SyncPendingWorkoutsUseCase(
    ref.watch(pendingWorkoutRepositoryProvider),
    ref.watch(workoutRepositoryProvider),
    ref.watch(networkInfoProvider),
  );
}

/// The single source of truth for "is there a workout in progress" — the
/// Log tab watches this to decide which screen to show. Every mutation
/// method updates `state` (instant UI feedback) and persists to Hive (the
/// "Auto Save") before returning, in that order, so the UI never waits on
/// disk I/O to feel responsive.
@Riverpod(keepAlive: true)
class ActiveWorkout extends _$ActiveWorkout {
  @override
  ActiveWorkoutSession? build() {
    // Best-effort, not a robust background sync system: this fires once,
    // the first time anything in the app reads this provider (typically
    // opening the Log tab). Good enough for "usually syncs soon after
    // you're back online" without the complexity of a connectivity
    // listener — the data itself is never at risk either way, since it
    // stays queued in PendingWorkoutRepository until it succeeds.
    unawaited(
      Future.microtask(
        () => ref.read(syncPendingWorkoutsUseCaseProvider).call(),
      ),
    );
    return ref.read(activeWorkoutRepositoryProvider).load();
  }

  Future<void> _persist(ActiveWorkoutSession session) async {
    state = session;
    await ref.read(activeWorkoutRepositoryProvider).save(session);
  }

  Future<void> start(String name, {bool prefillFromLast = true}) async {
    final session = await ref
        .read(startWorkoutUseCaseProvider)
        .call(name: name, prefillFromLast: prefillFromLast);
    await _persist(session);
  }

  Future<void> startFromDetail(
    WorkoutDetail detail, {
    required bool asNewWorkout,
  }) async {
    final session = ActiveWorkoutSession.fromWorkoutDetail(
      detail,
      asNewWorkout: asNewWorkout,
    );
    await _persist(session);
  }

  /// A generic entry point for any feature that wants to start a session
  /// from an already-built [ActiveWorkoutSession] — e.g. the Training
  /// Plans feature building one from a Workout Template's exercise list.
  /// Deliberately knows nothing about where the session came from, so this
  /// file never needs to depend on another feature's domain entities.
  Future<void> startSession(ActiveWorkoutSession session) => _persist(session);

  /// Starts a fresh card for [exerciseId], first dropping every incomplete
  /// set from the exercises already on the session — otherwise the dangling
  /// empty set that `addSet`/legacy auto-append leaves at the bottom of the
  /// exercise you're navigating away from would stick around forever, since
  /// nothing else ever revisits it.
  ///
  /// Every existing exercise is kept regardless of how many completed sets
  /// it has — including zero — so an exercise you've added but haven't
  /// finished logging yet is never silently dropped from the session; only
  /// its *sets* are pruned, never the exercise itself.
  Future<void> addExercise({
    required int exerciseId,
    required String exerciseName,
  }) async {
    final current = state;
    if (current == null) return;
    final exercise = ActiveExercise(
      exerciseId: exerciseId,
      exerciseName: exerciseName,
      sets: const [ActiveSet(weightKg: 0, reps: 0, isCompleted: false)],
    );
    final loggedExercises = [
      for (final e in current.exercises)
        e.copyWith(sets: e.sets.where((s) => s.isCompleted).toList()),
    ];
    await _persist(
      current.copyWith(exercises: [...loggedExercises, exercise]),
    );
  }

  Future<void> removeExercise(int exerciseIndex) async {
    final current = state;
    if (current == null) return;
    final exercises = [...current.exercises]..removeAt(exerciseIndex);
    await _persist(current.copyWith(exercises: exercises));
  }

  Future<void> updateSet(
    int exerciseIndex,
    int setIndex, {
    double? weightKg,
    int? reps,
  }) async {
    final current = state;
    if (current == null) return;
    final exercises = [...current.exercises];
    final exercise = exercises[exerciseIndex];
    final sets = [...exercise.sets];
    sets[setIndex] = sets[setIndex].copyWith(weightKg: weightKg, reps: reps);
    exercises[exerciseIndex] = exercise.copyWith(sets: sets);
    await _persist(current.copyWith(exercises: exercises));
  }

  /// Tapping an already-completed set's checkmark again (`isCompleted:
  /// false`) undoes it in place — a quick way to fix a mis-tap without
  /// deleting the row. The next set is never created here — see [addSet].
  Future<void> setCompletion(
    int exerciseIndex,
    int setIndex, {
    required bool isCompleted,
  }) async {
    final current = state;
    if (current == null) return;
    final exercises = [...current.exercises];
    final exercise = exercises[exerciseIndex];
    final sets = [...exercise.sets];
    final target = sets[setIndex];
    if (isCompleted && (target.weightKg <= 0 || target.reps <= 0)) return;

    sets[setIndex] = target.copyWith(isCompleted: isCompleted);
    exercises[exerciseIndex] = exercise.copyWith(sets: sets);
    await _persist(current.copyWith(exercises: exercises));
  }

  /// Appends a new set to an exercise, pre-filled with the previous set's
  /// weight/reps — the common case (another set at the same weight) still
  /// needs no typing, just an explicit tap, rather than appearing on its own
  /// the moment the prior set is checked off.
  Future<void> addSet(int exerciseIndex) async {
    final current = state;
    if (current == null) return;
    final exercises = [...current.exercises];
    final exercise = exercises[exerciseIndex];
    final last = exercise.sets.isEmpty ? null : exercise.sets.last;
    final sets = [
      ...exercise.sets,
      ActiveSet(
        weightKg: last?.weightKg ?? 0,
        reps: last?.reps ?? 0,
        isCompleted: false,
      ),
    ];
    exercises[exerciseIndex] = exercise.copyWith(sets: sets);
    await _persist(current.copyWith(exercises: exercises));
  }

  Future<void> removeSet(int exerciseIndex, int setIndex) async {
    final current = state;
    if (current == null) return;
    final exercises = [...current.exercises];
    final exercise = exercises[exerciseIndex];
    final sets = [...exercise.sets]..removeAt(setIndex);
    exercises[exerciseIndex] = exercise.copyWith(sets: sets);
    await _persist(current.copyWith(exercises: exercises));
  }

  Future<void> updateNotes(String? notes) async {
    final current = state;
    if (current == null) return;
    await _persist(current.copyWith(notes: notes));
  }

  /// Drops the session without syncing anything — the undo-snackbar grace
  /// period lives in the screen that calls this, matching the pattern
  /// already used for deleting a past workout.
  Future<void> discard() async {
    state = null;
    await ref.read(activeWorkoutRepositoryProvider).clear();
  }

  Future<WorkoutCompletionResult> finish() async {
    final current = state;
    if (current == null) {
      throw StateError('finish() called with no active workout');
    }
    final result = await ref.read(finishWorkoutUseCaseProvider).call(current);
    state = null;
    return result;
  }
}

/// Ticks once a second while watched (e.g. by the live summary bar) and
/// stops the moment nothing is watching it (autoDispose) — no timer runs
/// while the user isn't looking at the active workout screen.
@riverpod
Stream<Duration> activeWorkoutElapsed(Ref ref) async* {
  final session = ref.watch(activeWorkoutProvider);
  if (session == null) {
    yield Duration.zero;
    return;
  }
  yield DateTime.now().difference(session.startedAt);
  yield* Stream.periodic(
    const Duration(seconds: 1),
    (_) => DateTime.now().difference(session.startedAt),
  );
}

/// Drives the "Finish Workout" button's brief loading state. Finishing
/// itself is designed to never throw (see `FinishWorkoutUseCase`), so this
/// mostly exists to give the button something to show while the sync
/// attempt is in flight.
@Riverpod(keepAlive: true)
class FinishWorkoutController extends _$FinishWorkoutController {
  @override
  FutureOr<void> build() {}

  Future<WorkoutCompletionResult> finish() async {
    state = const AsyncLoading();
    final result = await ref.read(activeWorkoutProvider.notifier).finish();
    if (ref.mounted) state = const AsyncData(null);
    return result;
  }
}
