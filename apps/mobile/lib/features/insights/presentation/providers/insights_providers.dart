import 'package:hive_ce/hive.dart';
import 'package:mobile/core/constants/hive_boxes.dart';
import 'package:mobile/core/di/core_providers.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/insights/data/datasources/insights_local_datasource.dart';
import 'package:mobile/features/insights/data/datasources/insights_remote_datasource.dart';
import 'package:mobile/features/insights/data/repositories/insights_repository_impl.dart';
import 'package:mobile/features/insights/domain/entities/insights_summary.dart';
import 'package:mobile/features/insights/domain/repositories/insights_repository.dart';
import 'package:mobile/features/insights/domain/usecases/get_insights_usecase.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'insights_providers.g.dart';

@Riverpod(keepAlive: true)
InsightsRemoteDataSource insightsRemoteDataSource(Ref ref) {
  return InsightsRemoteDataSource(ref.watch(dioProvider));
}

@Riverpod(keepAlive: true)
InsightsLocalDataSource insightsLocalDataSource(Ref ref) {
  return InsightsLocalDataSource(Hive.box<dynamic>(HiveBoxes.cache));
}

@Riverpod(keepAlive: true)
InsightsRepository insightsRepository(Ref ref) {
  return InsightsRepositoryImpl(
    ref.watch(insightsRemoteDataSourceProvider),
    ref.watch(insightsLocalDataSourceProvider),
    ref.watch(networkInfoProvider),
  );
}

@Riverpod(keepAlive: true)
GetInsightsUseCase getInsightsUseCase(Ref ref) {
  return GetInsightsUseCase(ref.watch(insightsRepositoryProvider));
}

/// Powers the Insights tab and pull-to-refresh.
@riverpod
Future<InsightsSummary> insights(Ref ref) async {
  final result = await ref.watch(getInsightsUseCaseProvider).call();
  return result.when(ok: (value) => value, err: (failure) => throw failure);
}
