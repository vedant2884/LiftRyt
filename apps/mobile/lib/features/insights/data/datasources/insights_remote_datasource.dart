import 'package:dio/dio.dart';
import 'package:mobile/features/insights/data/models/insights_summary_model.dart';

class InsightsRemoteDataSource {
  const InsightsRemoteDataSource(this._dio);

  final Dio _dio;

  Future<InsightsSummaryModel> getInsights() async {
    final response = await _dio.get<Map<String, dynamic>>('/api/v1/insights');
    return InsightsSummaryModel.fromJson(response.data!);
  }
}
