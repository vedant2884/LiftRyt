import 'package:mobile/features/workout/data/datasources/pending_workout_local_datasource.dart';
import 'package:mobile/features/workout/data/models/active_workout_session_model.dart';
import 'package:mobile/features/workout/domain/entities/active_workout_session.dart';
import 'package:mobile/features/workout/domain/repositories/pending_workout_repository.dart';

class PendingWorkoutRepositoryImpl implements PendingWorkoutRepository {
  const PendingWorkoutRepositoryImpl(this._localDataSource);

  final PendingWorkoutLocalDataSource _localDataSource;

  @override
  List<ActiveWorkoutSession> getAll() {
    return _localDataSource.getAll().map((model) => model.toEntity()).toList();
  }

  @override
  Future<void> add(ActiveWorkoutSession session) {
    return _localDataSource.add(ActiveWorkoutSessionModel.fromEntity(session));
  }

  @override
  Future<void> replaceAll(List<ActiveWorkoutSession> sessions) {
    return _localDataSource.replaceAll(
      sessions.map(ActiveWorkoutSessionModel.fromEntity).toList(),
    );
  }
}
