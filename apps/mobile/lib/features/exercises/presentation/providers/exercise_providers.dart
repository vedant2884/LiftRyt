import 'dart:async';

import 'package:hive_ce/hive.dart';
import 'package:mobile/core/constants/hive_boxes.dart';
import 'package:mobile/core/di/core_providers.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/exercises/data/datasources/exercise_local_datasource.dart';
import 'package:mobile/features/exercises/data/datasources/exercise_remote_datasource.dart';
import 'package:mobile/features/exercises/data/repositories/exercise_repository_impl.dart';
import 'package:mobile/features/exercises/domain/entities/exercise.dart';
import 'package:mobile/features/exercises/domain/entities/exercise_stats.dart';
import 'package:mobile/features/exercises/domain/repositories/exercise_repository.dart';
import 'package:mobile/features/exercises/domain/usecases/archive_custom_exercise_usecase.dart';
import 'package:mobile/features/exercises/domain/usecases/create_custom_exercise_usecase.dart';
import 'package:mobile/features/exercises/domain/usecases/get_exercise_detail_usecase.dart';
import 'package:mobile/features/exercises/domain/usecases/get_recent_exercises_usecase.dart';
import 'package:mobile/features/exercises/domain/usecases/search_exercises_usecase.dart';
import 'package:mobile/features/exercises/domain/usecases/toggle_favorite_usecase.dart';
import 'package:mobile/features/exercises/domain/usecases/update_custom_exercise_usecase.dart';
import 'package:mobile/features/exercises/domain/usecases/update_notes_usecase.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'exercise_providers.g.dart';

@Riverpod(keepAlive: true)
ExerciseRemoteDataSource exerciseRemoteDataSource(Ref ref) {
  return ExerciseRemoteDataSource(ref.watch(dioProvider));
}

@Riverpod(keepAlive: true)
ExerciseLocalDataSource exerciseLocalDataSource(Ref ref) {
  return ExerciseLocalDataSource(Hive.box<dynamic>(HiveBoxes.cache));
}

@Riverpod(keepAlive: true)
ExerciseRepository exerciseRepository(Ref ref) {
  return ExerciseRepositoryImpl(
    ref.watch(exerciseRemoteDataSourceProvider),
    ref.watch(exerciseLocalDataSourceProvider),
    ref.watch(networkInfoProvider),
  );
}

@Riverpod(keepAlive: true)
SearchExercisesUseCase searchExercisesUseCase(Ref ref) {
  return SearchExercisesUseCase(ref.watch(exerciseRepositoryProvider));
}

@Riverpod(keepAlive: true)
GetRecentExercisesUseCase getRecentExercisesUseCase(Ref ref) {
  return GetRecentExercisesUseCase(ref.watch(exerciseRepositoryProvider));
}

@Riverpod(keepAlive: true)
GetExerciseDetailUseCase getExerciseDetailUseCase(Ref ref) {
  return GetExerciseDetailUseCase(ref.watch(exerciseRepositoryProvider));
}

@Riverpod(keepAlive: true)
CreateCustomExerciseUseCase createCustomExerciseUseCase(Ref ref) {
  return CreateCustomExerciseUseCase(ref.watch(exerciseRepositoryProvider));
}

@Riverpod(keepAlive: true)
UpdateCustomExerciseUseCase updateCustomExerciseUseCase(Ref ref) {
  return UpdateCustomExerciseUseCase(ref.watch(exerciseRepositoryProvider));
}

@Riverpod(keepAlive: true)
ArchiveCustomExerciseUseCase archiveCustomExerciseUseCase(Ref ref) {
  return ArchiveCustomExerciseUseCase(ref.watch(exerciseRepositoryProvider));
}

@Riverpod(keepAlive: true)
ToggleFavoriteUseCase toggleFavoriteUseCase(Ref ref) {
  return ToggleFavoriteUseCase(ref.watch(exerciseRepositoryProvider));
}

@Riverpod(keepAlive: true)
UpdateNotesUseCase updateNotesUseCase(Ref ref) {
  return UpdateNotesUseCase(ref.watch(exerciseRepositoryProvider));
}

/// Drives both the picker and the Library tab: re-runs on every
/// keystroke/filter change, but resolves instantly after the first fetch
/// since the repository filters an already-cached list.
@riverpod
Future<List<Exercise>> exerciseSearch(
  Ref ref, {
  String? query,
  String? muscle,
  String? equipment,
  String? movementType,
  bool favoritesOnly = false,
}) async {
  final result = await ref
      .watch(searchExercisesUseCaseProvider)
      .call(
        query: query,
        muscle: muscle,
        equipment: equipment,
        movementType: movementType,
        favoritesOnly: favoritesOnly,
      );
  return result.when(
    ok: (exercises) => exercises,
    err: (failure) => throw failure,
  );
}

/// Informational-only accessory row — a failure degrades to an empty
/// (hidden) section rather than surfacing an error banner for something
/// this non-critical.
@riverpod
Future<List<Exercise>> recentExercises(Ref ref, {int limit = 5}) async {
  final result = await ref
      .watch(getRecentExercisesUseCaseProvider)
      .call(limit: limit);
  return result.when(ok: (exercises) => exercises, err: (_) => const []);
}

@riverpod
Future<ExerciseDetail> exerciseDetail(Ref ref, int exerciseId) async {
  final result = await ref
      .watch(getExerciseDetailUseCaseProvider)
      .call(exerciseId);
  return result.when(ok: (detail) => detail, err: (failure) => throw failure);
}

/// Drives the create/edit custom-exercise sheet's Save button. A null
/// [SaveCustomExerciseController.save]'s `exerciseId` argument means
/// create; non-null means update — one controller, one form, both flows.
@Riverpod(keepAlive: true)
class SaveCustomExerciseController extends _$SaveCustomExerciseController {
  @override
  FutureOr<void> build() {}

  Future<Exercise?> save({
    required int? exerciseId,
    required String name,
    required String primaryMuscle,
    required String equipment,
    required String movementType,
  }) async {
    state = const AsyncLoading();
    final result = exerciseId == null
        ? await ref
              .read(createCustomExerciseUseCaseProvider)
              .call(
                name: name,
                primaryMuscle: primaryMuscle,
                equipment: equipment,
                movementType: movementType,
              )
        : await ref
              .read(updateCustomExerciseUseCaseProvider)
              .call(
                exerciseId,
                name: name,
                primaryMuscle: primaryMuscle,
                equipment: equipment,
                movementType: movementType,
              );
    if (!ref.mounted) return null;
    return result.when(
      ok: (exercise) {
        ref
          ..invalidate(exerciseSearchProvider)
          ..invalidate(recentExercisesProvider);
        state = const AsyncData(null);
        return exercise;
      },
      err: (failure) {
        state = AsyncError(failure, StackTrace.current);
        return null;
      },
    );
  }
}

/// Drives the Exercise Detail notes field's save-on-submit. Deliberately
/// its own tiny controller rather than folding into
/// `SaveCustomExerciseController` — notes can be edited on *any* visible
/// exercise, not just ones the user owns.
@Riverpod(keepAlive: true)
class SaveNotesController extends _$SaveNotesController {
  @override
  FutureOr<void> build() {}

  Future<bool> save(int exerciseId, {required String? notes}) async {
    state = const AsyncLoading();
    final result = await ref
        .read(updateNotesUseCaseProvider)
        .call(exerciseId, notes: notes);
    if (!ref.mounted) return false;
    return result.when(
      ok: (_) {
        ref.invalidate(exerciseDetailProvider(exerciseId));
        state = const AsyncData(null);
        return true;
      },
      err: (failure) {
        state = AsyncError(failure, StackTrace.current);
        return false;
      },
    );
  }
}
