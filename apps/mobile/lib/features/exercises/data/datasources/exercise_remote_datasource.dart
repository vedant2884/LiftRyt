import 'package:dio/dio.dart';
import 'package:mobile/features/exercises/data/models/exercise_model.dart';

class ExerciseRemoteDataSource {
  const ExerciseRemoteDataSource(this._dio);

  final Dio _dio;

  /// Fetches the *entire* visible list — no query params. The repository
  /// filters client-side; see its class doc for why.
  Future<List<ExerciseModel>> fetchAll() async {
    final response = await _dio.get<List<dynamic>>('/api/v1/exercises');
    return response.data!
        .cast<Map<String, dynamic>>()
        .map(ExerciseModel.fromJson)
        .toList();
  }

  Future<List<ExerciseModel>> fetchRecent({int limit = 10}) async {
    final response = await _dio.get<List<dynamic>>(
      '/api/v1/exercises/recent',
      queryParameters: {'limit': limit},
    );
    return response.data!
        .cast<Map<String, dynamic>>()
        .map(ExerciseModel.fromJson)
        .toList();
  }

  /// Returns the raw response rather than parsing it here — the
  /// repository caches this exact JSON for offline fallback, then parses
  /// it via `ExerciseDetailMapper`, so parsing happens in one place
  /// regardless of whether the data came from the network or the cache.
  Future<Map<String, dynamic>> fetchDetail(int exerciseId) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/api/v1/exercises/$exerciseId',
    );
    return response.data!;
  }

  Future<ExerciseModel> createCustom(Map<String, dynamic> payload) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/api/v1/exercises',
      data: payload,
    );
    return ExerciseModel.fromJson(response.data!);
  }

  Future<ExerciseModel> updateCustom(
    int exerciseId,
    Map<String, dynamic> payload,
  ) async {
    final response = await _dio.patch<Map<String, dynamic>>(
      '/api/v1/exercises/$exerciseId',
      data: payload,
    );
    return ExerciseModel.fromJson(response.data!);
  }

  Future<void> archiveCustom(int exerciseId) async {
    await _dio.delete<void>('/api/v1/exercises/$exerciseId');
  }

  Future<void> setFavorite(int exerciseId, {required bool isFavorite}) async {
    if (isFavorite) {
      await _dio.post<void>('/api/v1/exercises/$exerciseId/favorite');
    } else {
      await _dio.delete<void>('/api/v1/exercises/$exerciseId/favorite');
    }
  }

  Future<String?> updateNotes(int exerciseId, String? notes) async {
    final response = await _dio.patch<Map<String, dynamic>>(
      '/api/v1/exercises/$exerciseId/notes',
      data: {'notes': notes},
    );
    return response.data!['notes'] as String?;
  }
}
