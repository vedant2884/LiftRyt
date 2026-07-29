import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/exercises/domain/entities/exercise.dart';
import 'package:mobile/features/exercises/domain/repositories/exercise_repository.dart';

class UpdateCustomExerciseUseCase {
  const UpdateCustomExerciseUseCase(this._repository);

  final ExerciseRepository _repository;

  Future<Result<Exercise>> call(
    int exerciseId, {
    required String name,
    required String primaryMuscle,
    required String equipment,
    required String movementType,
  }) {
    return _repository.updateCustom(
      exerciseId,
      name: name,
      primaryMuscle: primaryMuscle,
      equipment: equipment,
      movementType: movementType,
    );
  }
}
