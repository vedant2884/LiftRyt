import 'package:dio/dio.dart';
import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/core/network/dio_guard.dart';
import 'package:mobile/core/network/network_info.dart';
import 'package:mobile/features/exercises/data/datasources/exercise_local_datasource.dart';
import 'package:mobile/features/exercises/data/datasources/exercise_remote_datasource.dart';
import 'package:mobile/features/exercises/data/models/exercise_detail_mapper.dart';
import 'package:mobile/features/exercises/data/models/exercise_model.dart';
import 'package:mobile/features/exercises/domain/entities/exercise.dart';
import 'package:mobile/features/exercises/domain/entities/exercise_stats.dart';
import 'package:mobile/features/exercises/domain/repositories/exercise_repository.dart';

/// The visible exercise list (global + this user's custom exercises) is
/// small — dozens, not thousands — and changes rarely, so it's fetched
/// once and cached; every filter (search text, muscle, equipment, movement
/// type, favorites-only) then runs entirely client-side. That's both
/// faster (no per-keystroke network latency) and offline-safe after the
/// first fetch. Adding custom exercises and favorites to the mix doesn't
/// change this calculus — it only means the cache must be invalidated
/// after any mutation, which every write method below does.
class ExerciseRepositoryImpl implements ExerciseRepository {
  const ExerciseRepositoryImpl(
    this._remoteDataSource,
    this._localDataSource,
    this._networkInfo,
  );

  final ExerciseRemoteDataSource _remoteDataSource;
  final ExerciseLocalDataSource _localDataSource;
  final NetworkInfo _networkInfo;

  Future<Result<List<ExerciseModel>>> _cachedOrFetch() async {
    var exercises = _localDataSource.getCached();
    if (exercises != null) return Ok(exercises);

    if (!await _networkInfo.isConnected) {
      return const Err(
        NetworkFailure("No connection and the exercise list isn't cached yet"),
      );
    }
    try {
      exercises = await _remoteDataSource.fetchAll();
      await _localDataSource.cache(exercises);
      return Ok(exercises);
    } on Object catch (_) {
      return const Err(ServerFailure('Could not load exercises'));
    }
  }

  @override
  Future<Result<List<Exercise>>> search({
    String? query,
    String? muscle,
    String? equipment,
    String? movementType,
    bool favoritesOnly = false,
  }) async {
    final result = await _cachedOrFetch();
    return result.when(
      ok: (exercises) => Ok(
        _filterAndRank(
          exercises,
          query: query,
          muscle: muscle,
          equipment: equipment,
          movementType: movementType,
          favoritesOnly: favoritesOnly,
        ),
      ),
      err: Err.new,
    );
  }

  List<Exercise> _filterAndRank(
    List<ExerciseModel> models, {
    required String? query,
    required String? muscle,
    required String? equipment,
    required String? movementType,
    required bool favoritesOnly,
  }) {
    final normalizedQuery = query?.trim().toLowerCase();
    final matches =
        models.where((model) {
          final matchesQuery =
              normalizedQuery == null ||
              normalizedQuery.isEmpty ||
              model.name.toLowerCase().contains(normalizedQuery);
          final matchesMuscle = muscle == null || model.primaryMuscle == muscle;
          final matchesEquipment =
              equipment == null || model.equipment == equipment;
          final matchesMovement =
              movementType == null || model.movementType == movementType;
          final matchesFavorite = !favoritesOnly || model.isFavorite;
          return matchesQuery &&
              matchesMuscle &&
              matchesEquipment &&
              matchesMovement &&
              matchesFavorite;
        }).toList()..sort((a, b) {
          if (normalizedQuery != null && normalizedQuery.isNotEmpty) {
            final relevance = _relevance(
              a.name,
              normalizedQuery,
            ).compareTo(_relevance(b.name, normalizedQuery));
            if (relevance != 0) return relevance;
          }
          return a.name.compareTo(b.name);
        });

    return matches.map((model) => model.toEntity()).toList();
  }

  /// Exact match, then starts-with, then contains — so searching "press"
  /// surfaces "Overhead Press" ahead of "Close-Grip Bench Press", and
  /// searching "b" prioritizes names that start with B.
  int _relevance(String name, String query) {
    final lower = name.toLowerCase();
    if (lower == query) return 0;
    if (lower.startsWith(query)) return 1;
    return 2;
  }

  @override
  Future<Result<List<Exercise>>> recent({int limit = 10}) {
    return _guard(() async {
      final models = await _remoteDataSource.fetchRecent(limit: limit);
      return models.map((model) => model.toEntity()).toList();
    });
  }

  /// Not routed through `_guard`: a definitive 404 (exercise deleted, or
  /// archived by another session) should surface immediately rather than
  /// silently falling back to a stale cached copy, while a connectivity
  /// failure — offline, or a transient server error while online — should
  /// fall back to cache exactly like every other read-heavy screen.
  @override
  Future<Result<ExerciseDetail>> getDetail(int exerciseId) async {
    if (await _networkInfo.isConnected) {
      try {
        final json = await _remoteDataSource.fetchDetail(exerciseId);
        await _localDataSource.cacheDetail(exerciseId, json);
        return Ok(ExerciseDetailMapper.fromJson(json));
      } on DioException catch (e) {
        if (e.response?.statusCode == 404) {
          return const Err(ServerFailure('Exercise not found'));
        }
        // Any other failure while online falls through to the cache below.
      } on Object catch (_) {
        // Same fallback for non-Dio errors (e.g. malformed JSON).
      }
    }

    final cached = _localDataSource.getCachedDetail(exerciseId);
    if (cached != null) {
      return Ok(ExerciseDetailMapper.fromJson(cached));
    }
    return const Err(
      NetworkFailure("No connection and this exercise isn't cached yet"),
    );
  }

  @override
  Future<Result<Exercise>> createCustom({
    required String name,
    required String primaryMuscle,
    required String equipment,
    required String movementType,
  }) {
    return _guard(() async {
      final model = await _remoteDataSource.createCustom({
        'name': name,
        'primary_muscle': primaryMuscle,
        'equipment': equipment,
        'movement_type': movementType,
      });
      await _localDataSource.clear();
      return model.toEntity();
    });
  }

  @override
  Future<Result<Exercise>> updateCustom(
    int exerciseId, {
    required String name,
    required String primaryMuscle,
    required String equipment,
    required String movementType,
  }) {
    return _guard(() async {
      final model = await _remoteDataSource.updateCustom(exerciseId, {
        'name': name,
        'primary_muscle': primaryMuscle,
        'equipment': equipment,
        'movement_type': movementType,
      });
      await _localDataSource.clear();
      await _localDataSource.clearDetail(exerciseId);
      return model.toEntity();
    });
  }

  @override
  Future<Result<void>> archiveCustom(int exerciseId) {
    return _guard(() async {
      await _remoteDataSource.archiveCustom(exerciseId);
      await _localDataSource.clear();
      await _localDataSource.clearDetail(exerciseId);
    });
  }

  @override
  Future<Result<void>> setFavorite(int exerciseId, {required bool isFavorite}) {
    return _guard(() async {
      await _remoteDataSource.setFavorite(exerciseId, isFavorite: isFavorite);
      await _localDataSource.clear();
      await _localDataSource.clearDetail(exerciseId);
    });
  }

  @override
  Future<Result<String?>> updateNotes(
    int exerciseId, {
    required String? notes,
  }) {
    return _guard(() async {
      final saved = await _remoteDataSource.updateNotes(exerciseId, notes);
      await _localDataSource.clearDetail(exerciseId);
      return saved;
    });
  }

  Future<Result<T>> _guard<T>(Future<T> Function() call) {
    return guardDioCall(
      call,
      onResponse: (e) => switch (e.response?.statusCode) {
        409 => const ConflictFailure(
          'You already have an exercise with this name',
        ),
        404 => const ServerFailure('Exercise not found'),
        _ => null,
      },
    );
  }
}
