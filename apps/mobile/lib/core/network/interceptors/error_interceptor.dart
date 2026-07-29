import 'package:dio/dio.dart';
import 'package:mobile/core/error/exceptions.dart';

/// Normalizes every Dio failure mode into one of the app's own exception
/// types (attached as [DioException.error]) so remote data sources only
/// ever need to catch [ServerException] / [NetworkException], never reason
/// about Dio's internal [DioExceptionType] enum.
class ErrorInterceptor extends Interceptor {
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final mapped = switch (err.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout ||
      DioExceptionType.connectionError => const NetworkException(),
      DioExceptionType.badResponse => ServerException(
        'Request failed with status ${err.response?.statusCode}',
      ),
      _ => const ServerException(),
    };

    handler.next(err.copyWith(error: mapped));
  }
}
