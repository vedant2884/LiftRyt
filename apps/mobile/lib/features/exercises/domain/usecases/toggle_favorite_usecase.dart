import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/exercises/domain/repositories/exercise_repository.dart';

class ToggleFavoriteUseCase {
  const ToggleFavoriteUseCase(this._repository);

  final ExerciseRepository _repository;

  Future<Result<void>> call(int exerciseId, {required bool isFavorite}) {
    return _repository.setFavorite(exerciseId, isFavorite: isFavorite);
  }
}
