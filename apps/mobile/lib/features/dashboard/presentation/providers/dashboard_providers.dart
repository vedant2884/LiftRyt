import 'package:mobile/core/di/core_providers.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/dashboard/data/datasources/dashboard_local_datasource.dart';
import 'package:mobile/features/dashboard/data/datasources/dashboard_remote_datasource.dart';
import 'package:mobile/features/dashboard/data/repositories/dashboard_repository_impl.dart';
import 'package:mobile/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:mobile/features/dashboard/domain/repositories/dashboard_repository.dart';
import 'package:mobile/features/dashboard/domain/usecases/get_dashboard_usecase.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'dashboard_providers.g.dart';

@Riverpod(keepAlive: true)
DashboardRemoteDataSource dashboardRemoteDataSource(Ref ref) {
  return DashboardRemoteDataSource(ref.watch(dioProvider));
}

@Riverpod(keepAlive: true)
DashboardLocalDataSource dashboardLocalDataSource(Ref ref) {
  return DashboardLocalDataSource(dashboardCacheBox());
}

@Riverpod(keepAlive: true)
DashboardRepository dashboardRepository(Ref ref) {
  return DashboardRepositoryImpl(
    ref.watch(dashboardRemoteDataSourceProvider),
    ref.watch(dashboardLocalDataSourceProvider),
    ref.watch(networkInfoProvider),
  );
}

@Riverpod(keepAlive: true)
GetDashboardUseCase getDashboardUseCase(Ref ref) {
  return GetDashboardUseCase(ref.watch(dashboardRepositoryProvider));
}

/// Powers the Dashboard screen and pull-to-refresh
/// (`ref.refresh(dashboardProvider.future)`).
@riverpod
Future<DashboardSummary> dashboard(Ref ref) async {
  final result = await ref.watch(getDashboardUseCaseProvider).call();
  return result.when(ok: (value) => value, err: (failure) => throw failure);
}
