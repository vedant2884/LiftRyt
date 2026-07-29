import 'package:dio/dio.dart';
import 'package:mobile/features/workout/data/models/active_workout_session_model.dart';
import 'package:mobile/features/workout/data/models/workout_response_mappers.dart';
import 'package:mobile/features/workout/domain/entities/workout_completion_result.dart';
import 'package:mobile/features/workout/domain/entities/workout_detail.dart';
import 'package:mobile/features/workout/domain/entities/workout_summary.dart';

class WorkoutRemoteDataSource {
  const WorkoutRemoteDataSource(this._dio);

  final Dio _dio;

  Future<(WorkoutDetail, WorkoutCompletionResult?)> create(
    ActiveWorkoutSessionModel session, {
    required DateTime completedAt,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/api/v1/workouts',
      data: session.toApiPayload(completedAt: completedAt),
    );
    final body = response.data!;
    final workout = WorkoutResponseMappers.workoutDetailFromJson(
      body['workout'] as Map<String, dynamic>,
    );
    final summaryJson = body['completion_summary'] as Map<String, dynamic>?;
    final summary = summaryJson == null
        ? null
        : WorkoutResponseMappers.completionResultFromJson(summaryJson);
    return (workout, summary);
  }

  Future<WorkoutDetail> update(
    int workoutId,
    ActiveWorkoutSessionModel session,
  ) async {
    final response = await _dio.patch<Map<String, dynamic>>(
      '/api/v1/workouts/$workoutId',
      data: session.toApiPayload(),
    );
    return WorkoutResponseMappers.workoutDetailFromJson(response.data!);
  }

  Future<void> delete(int workoutId) async {
    await _dio.delete<void>('/api/v1/workouts/$workoutId');
  }

  Future<List<WorkoutSummary>> listRecent({int limit = 20}) async {
    final response = await _dio.get<List<dynamic>>(
      '/api/v1/workouts',
      queryParameters: {'limit': limit},
    );
    return response.data!
        .cast<Map<String, dynamic>>()
        .map(WorkoutResponseMappers.workoutSummaryFromJson)
        .toList();
  }

  Future<WorkoutDetail> getDetail(int workoutId) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/api/v1/workouts/$workoutId',
    );
    return WorkoutResponseMappers.workoutDetailFromJson(response.data!);
  }

  Future<WorkoutDetail> getLatestByName(String name) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/api/v1/workouts/latest',
      queryParameters: {'name': name},
    );
    return WorkoutResponseMappers.workoutDetailFromJson(response.data!);
  }
}
