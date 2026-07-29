import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/exercises/domain/entities/exercise.dart';
import 'package:mobile/features/exercises/domain/repositories/exercise_repository.dart';

class SearchExercisesUseCase {
  const SearchExercisesUseCase(this._repository);

  final ExerciseRepository _repository;

  Future<Result<List<Exercise>>> call({
    String? query,
    String? muscle,
    String? equipment,
    String? movementType,
    bool favoritesOnly = false,
  }) {
    return _repository.search(
      query: query,
      muscle: muscle,
      equipment: equipment,
      movementType: movementType,
      favoritesOnly: favoritesOnly,
    );
  }
}
