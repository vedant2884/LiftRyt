import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/weight/domain/entities/weight_entry.dart';
import 'package:mobile/features/weight/domain/repositories/weight_repository.dart';

class LogWeightUseCase {
  const LogWeightUseCase(this._repository);

  final WeightRepository _repository;

  Future<Result<WeightEntry>> call({
    required double weightKg,
    required DateTime loggedAt,
  }) {
    return _repository.logWeight(weightKg: weightKg, loggedAt: loggedAt);
  }
}
