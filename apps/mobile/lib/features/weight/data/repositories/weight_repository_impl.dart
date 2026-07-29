import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/core/network/dio_guard.dart';
import 'package:mobile/core/network/network_info.dart';
import 'package:mobile/features/weight/data/datasources/weight_local_datasource.dart';
import 'package:mobile/features/weight/data/datasources/weight_remote_datasource.dart';
import 'package:mobile/features/weight/domain/entities/weight_entry.dart';
import 'package:mobile/features/weight/domain/entities/weight_summary.dart';
import 'package:mobile/features/weight/domain/repositories/weight_repository.dart';

class WeightRepositoryImpl implements WeightRepository {
  const WeightRepositoryImpl(
    this._remoteDataSource,
    this._localDataSource,
    this._networkInfo,
  );

  final WeightRemoteDataSource _remoteDataSource;
  final WeightLocalDataSource _localDataSource;
  final NetworkInfo _networkInfo;

  @override
  Future<Result<WeightEntry>> logWeight({
    required double weightKg,
    required DateTime loggedAt,
  }) {
    return _guardOnline(() async {
      final model = await _remoteDataSource.logWeight(
        weightKg: weightKg,
        loggedAt: loggedAt,
      );
      return model.toEntity();
    });
  }

  @override
  Future<Result<WeightEntry>> updateEntry(
    int entryId, {
    required double weightKg,
    required DateTime loggedAt,
  }) {
    return _guardOnline(() async {
      final model = await _remoteDataSource.updateEntry(
        entryId,
        weightKg: weightKg,
        loggedAt: loggedAt,
      );
      return model.toEntity();
    });
  }

  @override
  Future<Result<void>> deleteEntry(int entryId) {
    return _guardOnline(() => _remoteDataSource.deleteEntry(entryId));
  }

  @override
  Future<Result<double?>> setGoal(double? goalWeightKg) {
    return _guardOnline(() => _remoteDataSource.setGoal(goalWeightKg));
  }

  @override
  Future<Result<WeightSummary>> getSummary() async {
    if (await _networkInfo.isConnected) {
      try {
        final model = await _remoteDataSource.getSummary();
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

  /// Every write in this feature is online-only: pre-checks connectivity
  /// (rather than relying solely on the `DioException` mapping below) so
  /// an offline attempt fails immediately and honestly.
  Future<Result<T>> _guardOnline<T>(Future<T> Function() action) async {
    if (!await _networkInfo.isConnected) {
      return const Err(NetworkFailure());
    }
    return guardDioCall(
      action,
      onResponse: (e) => e.response?.statusCode == 404
          ? const ServerFailure('Weight entry not found')
          : null,
    );
  }
}
