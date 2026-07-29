import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:mobile/features/auth/data/models/user_profile_model.dart';

/// Talks to the backend's profile-management endpoints — everything under
/// `/api/v1/auth/me` and `/api/v1/users/me/*`.
class AuthApiDataSource {
  const AuthApiDataSource(this._dio);

  final Dio _dio;

  /// The call that triggers automatic profile creation/sync once Firebase
  /// sign-in has succeeded.
  Future<UserProfileModel> fetchMe() async {
    final response = await _dio.get<Map<String, dynamic>>('/api/v1/auth/me');
    return UserProfileModel.fromJson(response.data!);
  }

  Future<UserProfileModel> updateUnitPreference(String unitPreference) async {
    final response = await _dio.patch<Map<String, dynamic>>(
      '/api/v1/users/me/preferences',
      data: {'unit_preference': unitPreference},
    );
    return UserProfileModel.fromJson(response.data!);
  }

  Future<UserProfileModel> uploadAvatar(String filePath) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/api/v1/users/me/avatar',
      data: FormData.fromMap({
        'file': await MultipartFile.fromFile(filePath),
      }),
    );
    return UserProfileModel.fromJson(response.data!);
  }

  Future<UserProfileModel> deleteAvatar() async {
    final response = await _dio.delete<Map<String, dynamic>>(
      '/api/v1/users/me/avatar',
    );
    return UserProfileModel.fromJson(response.data!);
  }

  /// The full account data export, pretty-printed — this is handed
  /// straight to the OS share sheet as a file, so it should be readable
  /// if someone opens it directly.
  Future<String> exportData() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/api/v1/users/me/export',
    );
    return const JsonEncoder.withIndent('  ').convert(response.data);
  }

  Future<void> deleteAccount() => _dio.delete<void>('/api/v1/users/me');
}
