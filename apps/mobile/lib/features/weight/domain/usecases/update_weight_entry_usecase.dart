import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/weight/domain/entities/weight_entry.dart';
import 'package:mobile/features/weight/domain/repositories/weight_repository.dart';

class UpdateWeightEntryUseCase {
  const UpdateWeightEntryUseCase(this._repository);

  final WeightRepository _repository;

  Future<Result<WeightEntry>> call(
    int entryId, {
    required double weightKg,
    required DateTime loggedAt,
  }) {
    return _repository.updateEntry(
      entryId,
      weightKg: weightKg,
      loggedAt: loggedAt,
    );
  }
}
