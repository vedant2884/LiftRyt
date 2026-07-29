import 'package:dio/dio.dart';
import 'package:mobile/core/error/exceptions.dart';
import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/error/result.dart';

/// The one error-mapping shape every repository's remote call used to
/// hand-roll separately: `NetworkException`/`ServerException` (thrown
/// directly, or wrapped inside a `DioException` by `ErrorInterceptor`)
/// become the matching `Failure`; anything else falls through to
/// [onResponse] for a repository-specific status-code mapping (a 409
/// conflict, a 404 "not found", a 413/415 upload rejection, ...), then to
/// [UnexpectedFailure] if nothing claims it.
///
/// Each repository still owns *what* its status codes mean — only the
/// surrounding try/catch shape is shared.
Future<Result<T>> guardDioCall<T>(
  Future<T> Function() call, {
  Failure? Function(DioException error)? onResponse,
}) async {
  try {
    return Ok(await call());
  } on NetworkException catch (_) {
    return const Err(NetworkFailure());
  } on ServerException catch (e) {
    return Err(ServerFailure(e.message));
  } on DioException catch (e) {
    final wrapped = e.error;
    if (wrapped is NetworkException) {
      return const Err(NetworkFailure());
    }
    if (wrapped is ServerException) {
      return Err(ServerFailure(wrapped.message));
    }
    final mapped = onResponse?.call(e);
    if (mapped != null) {
      return Err(mapped);
    }
    return const Err(UnexpectedFailure());
  }
}
