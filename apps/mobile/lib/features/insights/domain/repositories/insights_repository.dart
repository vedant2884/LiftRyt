import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/insights/domain/entities/insights_summary.dart';

abstract interface class InsightsRepository {
  Future<Result<InsightsSummary>> getInsights();
}
