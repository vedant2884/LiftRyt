import 'package:dio/dio.dart';
import 'package:mobile/features/dashboard/data/models/dashboard_summary_model.dart';

class DashboardRemoteDataSource {
  const DashboardRemoteDataSource(this._dio);

  final Dio _dio;

  Future<DashboardSummaryModel> getDashboard() async {
    final response = await _dio.get<Map<String, dynamic>>('/api/v1/dashboard');
    return DashboardSummaryModel.fromJson(response.data!);
  }
}
