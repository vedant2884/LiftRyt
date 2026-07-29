import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/weight/domain/repositories/weight_repository.dart';

class SetWeightGoalUseCase {
  const SetWeightGoalUseCase(this._repository);

  final WeightRepository _repository;

  Future<Result<double?>> call(double? goalWeightKg) =>
      _repository.setGoal(goalWeightKg);
}
