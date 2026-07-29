import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/core/network/network_info.dart';
import 'package:mobile/features/insights/data/datasources/insights_local_datasource.dart';
import 'package:mobile/features/insights/data/datasources/insights_remote_datasource.dart';
import 'package:mobile/features/insights/data/models/insights_summary_model.dart';
import 'package:mobile/features/insights/data/repositories/insights_repository_impl.dart';
import 'package:mobile/features/insights/domain/entities/insights_summary.dart';
import 'package:mocktail/mocktail.dart';

class MockInsightsRemoteDataSource extends Mock
    implements InsightsRemoteDataSource {}

class MockInsightsLocalDataSource extends Mock
    implements InsightsLocalDataSource {}

class MockNetworkInfo extends Mock implements NetworkInfo {}

const _model = InsightsSummaryModel(
  hasEnoughData: true,
  story: [],
  consistency: null,
  volume: null,
  muscleBalance: [],
  muscleBalanceInsight: null,
  movers: Movers(improving: [], plateaued: []),
  recentPrs: [],
);

void main() {
  late MockInsightsRemoteDataSource remote;
  late MockInsightsLocalDataSource local;
  late MockNetworkInfo networkInfo;
  late InsightsRepositoryImpl repository;

  setUpAll(() {
    registerFallbackValue(_model);
  });

  setUp(() {
    remote = MockInsightsRemoteDataSource();
    local = MockInsightsLocalDataSource();
    networkInfo = MockNetworkInfo();
    repository = InsightsRepositoryImpl(remote, local, networkInfo);

    when(() => local.cache(any())).thenAnswer((_) async {});
  });

  test('online + fetch succeeds: returns fresh data and caches it', () async {
    when(() => networkInfo.isConnected).thenAnswer((_) async => true);
    when(() => remote.getInsights()).thenAnswer((_) async => _model);

    final result = await repository.getInsights();

    expect(result, isA<Ok<Object?>>());
    verify(() => local.cache(_model)).called(1);
  });

  test(
    'online + fetch fails + cache present: falls back to cache silently',
    () async {
      when(() => networkInfo.isConnected).thenAnswer((_) async => true);
      when(() => remote.getInsights()).thenThrow(Exception('boom'));
      when(() => local.getCached()).thenReturn(_model);

      final result = await repository.getInsights();

      result.when(
        ok: (summary) => expect(summary.hasEnoughData, isTrue),
        err: (_) => fail('expected a cache fallback, not an error'),
      );
    },
  );

  test('online + fetch fails + no cache: returns NetworkFailure', () async {
    when(() => networkInfo.isConnected).thenAnswer((_) async => true);
    when(() => remote.getInsights()).thenThrow(Exception('boom'));
    when(() => local.getCached()).thenReturn(null);

    final result = await repository.getInsights();

    result.when(
      ok: (_) => fail('expected Err'),
      err: (failure) => expect(failure, isA<NetworkFailure>()),
    );
  });

  test(
    'offline + cache present: serves cache without touching remote',
    () async {
      when(() => networkInfo.isConnected).thenAnswer((_) async => false);
      when(() => local.getCached()).thenReturn(_model);

      final result = await repository.getInsights();

      result.when(
        ok: (summary) => expect(summary.hasEnoughData, isTrue),
        err: (_) => fail('expected Ok from cache'),
      );
      verifyNever(() => remote.getInsights());
    },
  );

  test('offline + no cache: returns NetworkFailure', () async {
    when(() => networkInfo.isConnected).thenAnswer((_) async => false);
    when(() => local.getCached()).thenReturn(null);

    final result = await repository.getInsights();

    result.when(
      ok: (_) => fail('expected Err'),
      err: (failure) => expect(failure, isA<NetworkFailure>()),
    );
  });
}
