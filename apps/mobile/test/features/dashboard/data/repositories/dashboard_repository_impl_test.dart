import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/core/network/network_info.dart';
import 'package:mobile/features/dashboard/data/datasources/dashboard_local_datasource.dart';
import 'package:mobile/features/dashboard/data/datasources/dashboard_remote_datasource.dart';
import 'package:mobile/features/dashboard/data/models/dashboard_summary_model.dart';
import 'package:mobile/features/dashboard/data/repositories/dashboard_repository_impl.dart';
import 'package:mocktail/mocktail.dart';

class MockDashboardRemoteDataSource extends Mock
    implements DashboardRemoteDataSource {}

class MockDashboardLocalDataSource extends Mock
    implements DashboardLocalDataSource {}

class MockNetworkInfo extends Mock implements NetworkInfo {}

final _model = DashboardSummaryModel(
  todayWorkout: null,
  streakDays: 2,
  currentWeightKg: 70.4,
  currentWeightLoggedAt: DateTime(2026),
  recentPr: null,
  weeklyProgress: const [],
);

void main() {
  late MockDashboardRemoteDataSource remote;
  late MockDashboardLocalDataSource local;
  late MockNetworkInfo networkInfo;
  late DashboardRepositoryImpl repository;

  setUpAll(() {
    registerFallbackValue(_model);
  });

  setUp(() {
    remote = MockDashboardRemoteDataSource();
    local = MockDashboardLocalDataSource();
    networkInfo = MockNetworkInfo();
    repository = DashboardRepositoryImpl(remote, local, networkInfo);

    when(() => local.cache(any())).thenAnswer((_) async {});
  });

  test('online + fetch succeeds: returns fresh data and caches it', () async {
    when(() => networkInfo.isConnected).thenAnswer((_) async => true);
    when(() => remote.getDashboard()).thenAnswer((_) async => _model);

    final result = await repository.getDashboard();

    expect(result, isA<Ok<Object?>>());
    verify(() => local.cache(_model)).called(1);
  });

  test(
    'online + fetch fails + cache present: falls back to cache silently',
    () async {
      when(() => networkInfo.isConnected).thenAnswer((_) async => true);
      when(() => remote.getDashboard()).thenThrow(Exception('boom'));
      when(() => local.getCached()).thenReturn(_model);

      final result = await repository.getDashboard();

      result.when(
        ok: (summary) => expect(summary.streakDays, 2),
        err: (_) => fail('expected a cache fallback, not an error'),
      );
    },
  );

  test('online + fetch fails + no cache: returns NetworkFailure', () async {
    when(() => networkInfo.isConnected).thenAnswer((_) async => true);
    when(() => remote.getDashboard()).thenThrow(Exception('boom'));
    when(() => local.getCached()).thenReturn(null);

    final result = await repository.getDashboard();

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

      final result = await repository.getDashboard();

      result.when(
        ok: (summary) => expect(summary.currentWeightKg, 70.4),
        err: (_) => fail('expected Ok from cache'),
      );
      verifyNever(() => remote.getDashboard());
    },
  );

  test('offline + no cache: returns NetworkFailure', () async {
    when(() => networkInfo.isConnected).thenAnswer((_) async => false);
    when(() => local.getCached()).thenReturn(null);

    final result = await repository.getDashboard();

    result.when(
      ok: (_) => fail('expected Err'),
      err: (failure) => expect(failure, isA<NetworkFailure>()),
    );
  });
}
