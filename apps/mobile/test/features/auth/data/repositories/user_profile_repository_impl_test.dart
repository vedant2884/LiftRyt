import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/error/exceptions.dart';
import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/auth/data/datasources/auth_api_datasource.dart';
import 'package:mobile/features/auth/data/models/user_profile_model.dart';
import 'package:mobile/features/auth/data/repositories/user_profile_repository_impl.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthApiDataSource extends Mock implements AuthApiDataSource {}

final _profile = UserProfileModel(
  id: 1,
  email: 'athlete@example.com',
  displayName: 'Test Athlete',
  avatarUrl: null,
  unitPreference: 'kg',
  createdAt: DateTime(2026),
);

void main() {
  late MockAuthApiDataSource api;
  late UserProfileRepositoryImpl repository;

  setUp(() {
    api = MockAuthApiDataSource();
    repository = UserProfileRepositoryImpl(api);
  });

  test('getProfile returns Ok on success', () async {
    when(() => api.fetchMe()).thenAnswer((_) async => _profile);

    final result = await repository.getProfile();

    result.when(
      ok: (profile) => expect(profile.email, 'athlete@example.com'),
      err: (_) => fail('expected Ok'),
    );
  });

  test('updateUnitPreference forwards the raw unit string', () async {
    when(
      () => api.updateUnitPreference('lb'),
    ).thenAnswer((_) async => _profile);

    final result = await repository.updateUnitPreference('lb');

    expect(result, isA<Ok<Object?>>());
    verify(() => api.updateUnitPreference('lb')).called(1);
  });

  test(
    'uploadAvatar maps a 415 response to a ServerFailure with detail',
    () async {
      when(() => api.uploadAvatar(any())).thenThrow(
        DioException(
          requestOptions: RequestOptions(),
          response: Response(
            requestOptions: RequestOptions(),
            statusCode: 415,
            data: {'detail': 'Avatar must be a JPEG, PNG, or WebP image'},
          ),
        ),
      );

      final result = await repository.uploadAvatar('/tmp/photo.gif');

      result.when(
        ok: (_) => fail('expected Err'),
        err: (failure) {
          expect(failure, isA<ServerFailure>());
          expect(failure.message, 'Avatar must be a JPEG, PNG, or WebP image');
        },
      );
    },
  );

  test('uploadAvatar maps a 413 response to a ServerFailure', () async {
    when(() => api.uploadAvatar(any())).thenThrow(
      DioException(
        requestOptions: RequestOptions(),
        response: Response(requestOptions: RequestOptions(), statusCode: 413),
      ),
    );

    final result = await repository.uploadAvatar('/tmp/photo.png');

    result.when(
      ok: (_) => fail('expected Err'),
      err: (failure) => expect(failure, isA<ServerFailure>()),
    );
  });

  test('deleteAvatar returns Ok on success', () async {
    when(() => api.deleteAvatar()).thenAnswer((_) async => _profile);

    final result = await repository.deleteAvatar();

    expect(result, isA<Ok<Object?>>());
  });

  test('exportData returns the raw JSON string', () async {
    when(() => api.exportData()).thenAnswer((_) async => '{"ok":true}');

    final result = await repository.exportData();

    result.when(
      ok: (json) => expect(json, '{"ok":true}'),
      err: (_) => fail('expected Ok'),
    );
  });

  test('deleteAccount returns Ok on success', () async {
    when(() => api.deleteAccount()).thenAnswer((_) async {});

    final result = await repository.deleteAccount();

    expect(result, isA<Ok<Object?>>());
  });

  test(
    'a NetworkException wrapped by the interceptor maps to NetworkFailure',
    () async {
      when(() => api.fetchMe()).thenThrow(
        DioException(
          requestOptions: RequestOptions(),
          error: const NetworkException(),
        ),
      );

      final result = await repository.getProfile();

      result.when(
        ok: (_) => fail('expected Err'),
        err: (failure) => expect(failure, isA<NetworkFailure>()),
      );
    },
  );

  test('an unrecognized DioException maps to UnexpectedFailure', () async {
    when(() => api.fetchMe()).thenThrow(
      DioException(
        requestOptions: RequestOptions(),
        type: DioExceptionType.connectionError,
      ),
    );

    final result = await repository.getProfile();

    result.when(
      ok: (_) => fail('expected Err'),
      err: (failure) => expect(failure, isA<UnexpectedFailure>()),
    );
  });
}
