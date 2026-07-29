import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/insights/domain/entities/insights_summary.dart';
import 'package:mobile/features/insights/domain/repositories/insights_repository.dart';

class GetInsightsUseCase {
  const GetInsightsUseCase(this._repository);

  final InsightsRepository _repository;

  Future<Result<InsightsSummary>> call() => _repository.getInsights();
}
