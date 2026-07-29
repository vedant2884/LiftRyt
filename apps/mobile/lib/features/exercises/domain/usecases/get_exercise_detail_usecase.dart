import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/exercises/domain/entities/exercise_stats.dart';
import 'package:mobile/features/exercises/domain/repositories/exercise_repository.dart';

class GetExerciseDetailUseCase {
  const GetExerciseDetailUseCase(this._repository);

  final ExerciseRepository _repository;

  Future<Result<ExerciseDetail>> call(int exerciseId) {
    return _repository.getDetail(exerciseId);
  }
}
