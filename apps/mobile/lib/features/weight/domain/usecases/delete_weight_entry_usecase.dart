import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/weight/domain/repositories/weight_repository.dart';

class DeleteWeightEntryUseCase {
  const DeleteWeightEntryUseCase(this._repository);

  final WeightRepository _repository;

  Future<Result<void>> call(int entryId) => _repository.deleteEntry(entryId);
}
