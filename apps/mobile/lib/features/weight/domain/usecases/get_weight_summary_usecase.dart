import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/weight/domain/entities/weight_summary.dart';
import 'package:mobile/features/weight/domain/repositories/weight_repository.dart';

class GetWeightSummaryUseCase {
  const GetWeightSummaryUseCase(this._repository);

  final WeightRepository _repository;

  Future<Result<WeightSummary>> call() => _repository.getSummary();
}
