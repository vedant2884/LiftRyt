import 'package:dio/dio.dart';
import 'package:mobile/core/config/env.dart';
import 'package:mobile/core/network/interceptors/auth_interceptor.dart';
import 'package:mobile/core/network/interceptors/error_interceptor.dart';
import 'package:mobile/core/network/interceptors/logging_interceptor.dart';

/// Builds the single [Dio] instance used app-wide. [getIdToken] is provided
/// by `core/di` (backed by Firebase) — omitted, no auth header is attached,
/// which is what lets this file stay ignorant of any specific auth provider.
Dio buildDioClient({Future<String?> Function()? getIdToken}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: Env.apiBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
    ),
  );

  dio.interceptors.addAll([
    ErrorInterceptor(),
    LoggingInterceptor(),
    if (getIdToken != null) AuthInterceptor(getIdToken: getIdToken),
  ]);

  return dio;
}
