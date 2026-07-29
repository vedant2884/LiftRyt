import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/error/exceptions.dart';
import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/core/network/dio_guard.dart';

void main() {
  test('returns Ok when the call succeeds', () async {
    final result = await guardDioCall(() async => 42);

    result.when(
      ok: (value) => expect(value, 42),
      err: (_) => fail('expected Ok'),
    );
  });

  test('maps a directly-thrown NetworkException to NetworkFailure', () async {
    final result = await guardDioCall<int>(
      () => throw const NetworkException(),
    );

    result.when(
      ok: (_) => fail('expected Err'),
      err: (failure) => expect(failure, isA<NetworkFailure>()),
    );
  });

  test('maps a directly-thrown ServerException to ServerFailure', () async {
    final result = await guardDioCall<int>(
      () => throw const ServerException('boom'),
    );

    result.when(
      ok: (_) => fail('expected Err'),
      err: (failure) {
        expect(failure, isA<ServerFailure>());
        expect(failure.message, 'boom');
      },
    );
  });

  test(
    'maps a NetworkException wrapped inside a DioException to NetworkFailure',
    () async {
      final result = await guardDioCall<int>(
        () => throw DioException(
          requestOptions: RequestOptions(),
          error: const NetworkException(),
        ),
      );

      result.when(
        ok: (_) => fail('expected Err'),
        err: (failure) => expect(failure, isA<NetworkFailure>()),
      );
    },
  );

  test(
    'maps a ServerException wrapped inside a DioException to ServerFailure',
    () async {
      final result = await guardDioCall<int>(
        () => throw DioException(
          requestOptions: RequestOptions(),
          error: const ServerException('wrapped'),
        ),
      );

      result.when(
        ok: (_) => fail('expected Err'),
        err: (failure) {
          expect(failure, isA<ServerFailure>());
          expect(failure.message, 'wrapped');
        },
      );
    },
  );

  test('consults onResponse for an unrecognized DioException', () async {
    final result = await guardDioCall<int>(
      () => throw DioException(
        requestOptions: RequestOptions(),
        response: Response(requestOptions: RequestOptions(), statusCode: 409),
      ),
      onResponse: (e) =>
          e.response?.statusCode == 409 ? const ConflictFailure('taken') : null,
    );

    result.when(
      ok: (_) => fail('expected Err'),
      err: (failure) => expect(failure, isA<ConflictFailure>()),
    );
  });

  test(
    'falls back to UnexpectedFailure when onResponse declines to map it',
    () async {
      final result = await guardDioCall<int>(
        () => throw DioException(
          requestOptions: RequestOptions(),
          response: Response(
            requestOptions: RequestOptions(),
            statusCode: 500,
          ),
        ),
        onResponse: (_) => null,
      );

      result.when(
        ok: (_) => fail('expected Err'),
        err: (failure) => expect(failure, isA<UnexpectedFailure>()),
      );
    },
  );

  test(
    'falls back to UnexpectedFailure when no onResponse is provided at all',
    () async {
      final result = await guardDioCall<int>(
        () => throw DioException(requestOptions: RequestOptions()),
      );

      result.when(
        ok: (_) => fail('expected Err'),
        err: (failure) => expect(failure, isA<UnexpectedFailure>()),
      );
    },
  );
}
