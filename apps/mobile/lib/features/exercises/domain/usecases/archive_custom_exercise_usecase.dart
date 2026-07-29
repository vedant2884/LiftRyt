import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/exercises/domain/repositories/exercise_repository.dart';

class ArchiveCustomExerciseUseCase {
  const ArchiveCustomExerciseUseCase(this._repository);

  final ExerciseRepository _repository;

  Future<Result<void>> call(int exerciseId) {
    return _repository.archiveCustom(exerciseId);
  }
}
