/// Thrown by data sources (remote or local). Repositories catch these and
/// translate them into a `Failure` — exceptions never cross the repository
/// boundary into the domain/presentation layers.
class ServerException implements Exception {
  const ServerException([this.message = 'Server error']);

  final String message;
}

class CacheException implements Exception {
  const CacheException([this.message = 'Cache error']);

  final String message;
}

class NetworkException implements Exception {
  const NetworkException([this.message = 'No network connection']);

  final String message;
}
