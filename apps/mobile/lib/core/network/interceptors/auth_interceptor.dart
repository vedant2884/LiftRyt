import 'package:dio/dio.dart';

/// Attaches the current Firebase ID token as a `Bearer` header on every
/// outgoing request. Takes a token-getter callback rather than importing
/// `firebase_auth` directly, so `core/network` stays decoupled from any
/// specific auth provider — `core/di` is what wires the two together.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({required this.getIdToken});

  final Future<String?> Function() getIdToken;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final token = await getIdToken();
    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }
}
