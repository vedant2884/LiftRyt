import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/exercises/domain/entities/exercise.dart';
import 'package:mobile/features/exercises/domain/repositories/exercise_repository.dart';

class GetRecentExercisesUseCase {
  const GetRecentExercisesUseCase(this._repository);

  final ExerciseRepository _repository;

  Future<Result<List<Exercise>>> call({int limit = 10}) {
    return _repository.recent(limit: limit);
  }
}
