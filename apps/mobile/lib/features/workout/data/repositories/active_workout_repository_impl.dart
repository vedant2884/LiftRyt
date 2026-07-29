import 'package:mobile/features/workout/data/datasources/active_workout_local_datasource.dart';
import 'package:mobile/features/workout/data/models/active_workout_session_model.dart';
import 'package:mobile/features/workout/domain/entities/active_workout_session.dart';
import 'package:mobile/features/workout/domain/repositories/active_workout_repository.dart';

class ActiveWorkoutRepositoryImpl implements ActiveWorkoutRepository {
  const ActiveWorkoutRepositoryImpl(this._localDataSource);

  final ActiveWorkoutLocalDataSource _localDataSource;

  @override
  ActiveWorkoutSession? load() => _localDataSource.get()?.toEntity();

  @override
  Future<void> save(ActiveWorkoutSession session) {
    return _localDataSource.put(ActiveWorkoutSessionModel.fromEntity(session));
  }

  @override
  Future<void> clear() => _localDataSource.clear();
}
