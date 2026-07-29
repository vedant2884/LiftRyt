import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/core/network/dio_guard.dart';
import 'package:mobile/features/workout/data/datasources/workout_remote_datasource.dart';
import 'package:mobile/features/workout/data/models/active_workout_session_model.dart';
import 'package:mobile/features/workout/domain/entities/active_workout_session.dart';
import 'package:mobile/features/workout/domain/entities/workout_completion_result.dart';
import 'package:mobile/features/workout/domain/entities/workout_detail.dart';
import 'package:mobile/features/workout/domain/entities/workout_summary.dart';
import 'package:mobile/features/workout/domain/repositories/workout_repository.dart';

class WorkoutRepositoryImpl implements WorkoutRepository {
  const WorkoutRepositoryImpl(this._remoteDataSource);

  final WorkoutRemoteDataSource _remoteDataSource;

  @override
  Future<Result<(WorkoutDetail, WorkoutCompletionResult?)>> create(
    ActiveWorkoutSession session,
  ) async {
    return _guard(() async {
      final model = ActiveWorkoutSessionModel.fromEntity(session);
      return _remoteDataSource.create(model, completedAt: DateTime.now());
    });
  }

  @override
  Future<Result<WorkoutDetail>> update(
    int workoutId,
    ActiveWorkoutSession session,
  ) {
    return _guard(() {
      final model = ActiveWorkoutSessionModel.fromEntity(session);
      return _remoteDataSource.update(workoutId, model);
    });
  }

  @override
  Future<Result<void>> delete(int workoutId) {
    return _guard(() => _remoteDataSource.delete(workoutId));
  }

  @override
  Future<Result<List<WorkoutSummary>>> listRecent({int limit = 20}) {
    return _guard(() => _remoteDataSource.listRecent(limit: limit));
  }

  @override
  Future<Result<WorkoutDetail>> getDetail(int workoutId) {
    return _guard(() => _remoteDataSource.getDetail(workoutId));
  }

  @override
  Future<Result<WorkoutDetail>> getLatestByName(String name) {
    return _guard(() => _remoteDataSource.getLatestByName(name));
  }

  Future<Result<T>> _guard<T>(Future<T> Function() call) {
    return guardDioCall(
      call,
      onResponse: (e) => e.response?.statusCode == 404
          ? const ServerFailure('Not found')
          : null,
    );
  }
}
