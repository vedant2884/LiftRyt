import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/core/network/network_info.dart';
import 'package:mobile/features/dashboard/data/datasources/dashboard_local_datasource.dart';
import 'package:mobile/features/dashboard/data/datasources/dashboard_remote_datasource.dart';
import 'package:mobile/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:mobile/features/dashboard/domain/repositories/dashboard_repository.dart';

class DashboardRepositoryImpl implements DashboardRepository {
  const DashboardRepositoryImpl(
    this._remoteDataSource,
    this._localDataSource,
    this._networkInfo,
  );

  final DashboardRemoteDataSource _remoteDataSource;
  final DashboardLocalDataSource _localDataSource;
  final NetworkInfo _networkInfo;

  @override
  Future<Result<DashboardSummary>> getDashboard() async {
    if (await _networkInfo.isConnected) {
      try {
        final model = await _remoteDataSource.getDashboard();
        await _localDataSource.cache(model);
        return Ok(model.toEntity());
      } on Object catch (_) {
        // A transient failure while online still falls back to cache below
        // rather than surfacing an error for data we already have.
      }
    }

    final cached = _localDataSource.getCached();
    if (cached != null) {
      return Ok(cached.toEntity());
    }

    return const Err(NetworkFailure('No connection and nothing cached yet'));
  }
}
