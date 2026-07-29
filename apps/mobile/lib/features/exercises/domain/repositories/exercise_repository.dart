import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/exercises/domain/entities/exercise.dart';
import 'package:mobile/features/exercises/domain/entities/exercise_stats.dart';

abstract interface class ExerciseRepository {
  /// Fetches the full visible list (global + this user's own custom
  /// exercises) once, caching it, then always filters — and ranks by
  /// match quality — client-side. Instant results, no per-keystroke
  /// network round trip, and works offline after the first successful
  /// fetch. See the implementation's class doc for why this still holds
  /// once custom exercises and favorites are in the mix.
  Future<Result<List<Exercise>>> search({
    String? query,
    String? muscle,
    String? equipment,
    String? movementType,
    bool favoritesOnly = false,
  });

  /// Exercises actually logged in a completed workout, most recent first —
  /// always fetched fresh (not cached): it's a small, cheap, time-sensitive
  /// read, not worth the staleness risk of caching.
  Future<Result<List<Exercise>>> recent({int limit = 10});

  Future<Result<ExerciseDetail>> getDetail(int exerciseId);

  Future<Result<Exercise>> createCustom({
    required String name,
    required String primaryMuscle,
    required String equipment,
    required String movementType,
  });

  Future<Result<Exercise>> updateCustom(
    int exerciseId, {
    required String name,
    required String primaryMuscle,
    required String equipment,
    required String movementType,
  });

  /// "Delete" a custom exercise — archives it server-side rather than
  /// removing it, so past workouts that reference it keep displaying
  /// correctly. See the backend model's doc comment.
  Future<Result<void>> archiveCustom(int exerciseId);

  Future<Result<void>> setFavorite(int exerciseId, {required bool isFavorite});

  /// Online-only for now — a personal note is a low-frequency, non-
  /// blocking action, not part of the "log a set fast" critical path (the
  /// same call Phase 2 made for weight logging). Kept behind this one
  /// interface method specifically so an offline queue can be added later
  /// by changing only `ExerciseRepositoryImpl`'s internals — the domain
  /// interface and every caller above it would stay untouched.
  Future<Result<String?>> updateNotes(int exerciseId, {required String? notes});
}
