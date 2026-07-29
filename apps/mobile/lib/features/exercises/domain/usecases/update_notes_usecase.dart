import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/exercises/domain/repositories/exercise_repository.dart';

class UpdateNotesUseCase {
  const UpdateNotesUseCase(this._repository);

  final ExerciseRepository _repository;

  Future<Result<String?>> call(int exerciseId, {required String? notes}) {
    return _repository.updateNotes(exerciseId, notes: notes);
  }
}
