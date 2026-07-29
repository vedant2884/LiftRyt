import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/core/network/dio_guard.dart';
import 'package:mobile/features/auth/data/datasources/auth_api_datasource.dart';
import 'package:mobile/features/auth/domain/entities/user_profile.dart';
import 'package:mobile/features/auth/domain/repositories/user_profile_repository.dart';

class UserProfileRepositoryImpl implements UserProfileRepository {
  const UserProfileRepositoryImpl(this._apiDataSource);

  final AuthApiDataSource _apiDataSource;

  @override
  Future<Result<UserProfile>> getProfile() {
    return _guard(() async => (await _apiDataSource.fetchMe()).toEntity());
  }

  @override
  Future<Result<UserProfile>> updateUnitPreference(String unitPreference) {
    return _guard(() async {
      final model = await _apiDataSource.updateUnitPreference(unitPreference);
      return model.toEntity();
    });
  }

  @override
  Future<Result<UserProfile>> uploadAvatar(String filePath) {
    return _guard(() async {
      final model = await _apiDataSource.uploadAvatar(filePath);
      return model.toEntity();
    });
  }

  @override
  Future<Result<UserProfile>> deleteAvatar() {
    return _guard(() async => (await _apiDataSource.deleteAvatar()).toEntity());
  }

  @override
  Future<Result<String>> exportData() => _guard(_apiDataSource.exportData);

  @override
  Future<Result<void>> deleteAccount() => _guard(_apiDataSource.deleteAccount);

  Future<Result<T>> _guard<T>(Future<T> Function() call) {
    return guardDioCall(
      call,
      onResponse: (e) {
        if (e.response?.statusCode != 415 && e.response?.statusCode != 413) {
          return null;
        }
        final detail = e.response?.data is Map
            ? (e.response?.data as Map)['detail'] as String?
            : null;
        return ServerFailure(detail ?? 'That image could not be used');
      },
    );
  }
}
