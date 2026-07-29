import 'package:dio/dio.dart';
import 'package:mobile/features/weight/data/models/weight_entry_model.dart';
import 'package:mobile/features/weight/data/models/weight_summary_model.dart';

class WeightRemoteDataSource {
  const WeightRemoteDataSource(this._dio);

  final Dio _dio;

  Future<WeightEntryModel> logWeight({
    required double weightKg,
    required DateTime loggedAt,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/api/v1/weight-entries',
      data: _entryPayload(weightKg, loggedAt),
    );
    return WeightEntryModel.fromJson(response.data!);
  }

  Future<WeightSummaryModel> getSummary() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/api/v1/weight-entries',
    );
    return WeightSummaryModel.fromJson(response.data!);
  }

  Future<WeightEntryModel> updateEntry(
    int entryId, {
    required double weightKg,
    required DateTime loggedAt,
  }) async {
    final response = await _dio.patch<Map<String, dynamic>>(
      '/api/v1/weight-entries/$entryId',
      data: _entryPayload(weightKg, loggedAt),
    );
    return WeightEntryModel.fromJson(response.data!);
  }

  Future<void> deleteEntry(int entryId) {
    return _dio.delete<void>('/api/v1/weight-entries/$entryId');
  }

  Future<double?> setGoal(double? goalWeightKg) async {
    final response = await _dio.patch<Map<String, dynamic>>(
      '/api/v1/weight-entries/goal',
      data: {'goal_weight_kg': goalWeightKg},
    );
    return (response.data!['goal_weight_kg'] as num?)?.toDouble();
  }

  Map<String, dynamic> _entryPayload(double weightKg, DateTime loggedAt) => {
    'weight_kg': weightKg,
    'logged_at': loggedAt.toIso8601String().split('T').first,
  };
}
