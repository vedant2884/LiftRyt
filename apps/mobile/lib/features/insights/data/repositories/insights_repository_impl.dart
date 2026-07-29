import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/core/network/network_info.dart';
import 'package:mobile/features/insights/data/datasources/insights_local_datasource.dart';
import 'package:mobile/features/insights/data/datasources/insights_remote_datasource.dart';
import 'package:mobile/features/insights/domain/entities/insights_summary.dart';
import 'package:mobile/features/insights/domain/repositories/insights_repository.dart';

/// Mirrors `DashboardRepositoryImpl` exactly: fetch and cache while
/// online, fall back to the last-known summary on a transient failure or
/// while offline. Analytics data changes slowly — a slightly stale
/// summary is far better than a blank screen.
class InsightsRepositoryImpl implements InsightsRepository {
  const InsightsRepositoryImpl(
    this._remoteDataSource,
    this._localDataSource,
    this._networkInfo,
  );

  final InsightsRemoteDataSource _remoteDataSource;
  final InsightsLocalDataSource _localDataSource;
  final NetworkInfo _networkInfo;

  @override
  Future<Result<InsightsSummary>> getInsights() async {
    if (await _networkInfo.isConnected) {
      try {
        final model = await _remoteDataSource.getInsights();
        await _localDataSource.cache(model);
        return Ok(model.toEntity());
      } on Object catch (_) {
        // Falls through to the cache below rather than surfacing an error
        // for data we already have.
      }
    }

    final cached = _localDataSource.getCached();
    if (cached != null) {
      return Ok(cached.toEntity());
    }

    return const Err(NetworkFailure('No connection and nothing cached yet'));
  }
}
