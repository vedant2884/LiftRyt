import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/error/exceptions.dart';
import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/core/network/network_info.dart';
import 'package:mobile/features/weight/data/datasources/weight_local_datasource.dart';
import 'package:mobile/features/weight/data/datasources/weight_remote_datasource.dart';
import 'package:mobile/features/weight/data/models/weight_entry_model.dart';
import 'package:mobile/features/weight/data/models/weight_summary_model.dart';
import 'package:mobile/features/weight/data/repositories/weight_repository_impl.dart';
import 'package:mocktail/mocktail.dart';

class MockWeightRemoteDataSource extends Mock
    implements WeightRemoteDataSource {}

class MockWeightLocalDataSource extends Mock implements WeightLocalDataSource {}

class MockNetworkInfo extends Mock implements NetworkInfo {}

final _entryModel = WeightEntryModel(
  id: 1,
  weightKg: 82,
  loggedAt: DateTime(2026, 7, 24),
);

WeightSummaryModel _summaryModel() => WeightSummaryModel.fromJson({
  'entries': <dynamic>[],
  'trend': <dynamic>[],
  'current_weight_kg': 82.0,
  'starting_weight_kg': 82.0,
  'change_kg': null,
  'goal_weight_kg': null,
  'remaining_to_goal_kg': null,
});

void main() {
  late MockWeightRemoteDataSource remote;
  late MockWeightLocalDataSource local;
  late MockNetworkInfo networkInfo;
  late WeightRepositoryImpl repository;
  final summaryModel = _summaryModel();

  setUpAll(() {
    registerFallbackValue(summaryModel);
  });

  setUp(() {
    remote = MockWeightRemoteDataSource();
    local = MockWeightLocalDataSource();
    networkInfo = MockNetworkInfo();
    repository = WeightRepositoryImpl(remote, local, networkInfo);

    when(() => local.cache(any())).thenAnswer((_) async {});
  });

  group('getSummary', () {
    test('online + fetch succeeds: returns fresh data and caches it', () async {
      when(() => networkInfo.isConnected).thenAnswer((_) async => true);
      when(() => remote.getSummary()).thenAnswer((_) async => summaryModel);

      final result = await repository.getSummary();

      expect(result, isA<Ok<Object?>>());
      verify(() => local.cache(summaryModel)).called(1);
    });

    test(
      'online + fetch fails + cache present: falls back to cache silently',
      () async {
        when(() => networkInfo.isConnected).thenAnswer((_) async => true);
        when(() => remote.getSummary()).thenThrow(Exception('boom'));
        when(() => local.getCached()).thenReturn(summaryModel);

        final result = await repository.getSummary();

        result.when(
          ok: (summary) => expect(summary.currentWeightKg, 82.0),
          err: (_) => fail('expected a cache fallback, not an error'),
        );
      },
    );

    test('online + fetch fails + no cache: returns NetworkFailure', () async {
      when(() => networkInfo.isConnected).thenAnswer((_) async => true);
      when(() => remote.getSummary()).thenThrow(Exception('boom'));
      when(() => local.getCached()).thenReturn(null);

      final result = await repository.getSummary();

      result.when(
        ok: (_) => fail('expected Err'),
        err: (failure) => expect(failure, isA<NetworkFailure>()),
      );
    });

    test(
      'offline + cache present: serves cache without touching remote',
      () async {
        when(() => networkInfo.isConnected).thenAnswer((_) async => false);
        when(() => local.getCached()).thenReturn(summaryModel);

        final result = await repository.getSummary();

        result.when(
          ok: (summary) => expect(summary.currentWeightKg, 82.0),
          err: (_) => fail('expected Ok from cache'),
        );
        verifyNever(() => remote.getSummary());
      },
    );

    test('offline + no cache: returns NetworkFailure', () async {
      when(() => networkInfo.isConnected).thenAnswer((_) async => false);
      when(() => local.getCached()).thenReturn(null);

      final result = await repository.getSummary();

      result.when(
        ok: (_) => fail('expected Err'),
        err: (failure) => expect(failure, isA<NetworkFailure>()),
      );
    });
  });

  group('online-only mutations', () {
    test('logWeight while offline returns NetworkFailure', () async {
      when(() => networkInfo.isConnected).thenAnswer((_) async => false);

      final result = await repository.logWeight(
        weightKg: 82,
        loggedAt: DateTime(2026, 7, 24),
      );

      result.when(
        ok: (_) => fail('expected Err'),
        err: (failure) => expect(failure, isA<NetworkFailure>()),
      );
      verifyNever(
        () => remote.logWeight(
          weightKg: any(named: 'weightKg'),
          loggedAt: any(named: 'loggedAt'),
        ),
      );
    });

    test('logWeight while online returns Ok', () async {
      when(() => networkInfo.isConnected).thenAnswer((_) async => true);
      when(
        () => remote.logWeight(
          weightKg: any(named: 'weightKg'),
          loggedAt: any(named: 'loggedAt'),
        ),
      ).thenAnswer((_) async => _entryModel);

      final result = await repository.logWeight(
        weightKg: 82,
        loggedAt: DateTime(2026, 7, 24),
      );

      expect(result, isA<Ok<Object?>>());
    });

    test('updateEntry maps a 404 DioException to a ServerFailure', () async {
      when(() => networkInfo.isConnected).thenAnswer((_) async => true);
      when(
        () => remote.updateEntry(
          any(),
          weightKg: any(named: 'weightKg'),
          loggedAt: any(named: 'loggedAt'),
        ),
      ).thenThrow(
        DioException(
          requestOptions: RequestOptions(),
          response: Response(
            requestOptions: RequestOptions(),
            statusCode: 404,
          ),
        ),
      );

      final result = await repository.updateEntry(
        999,
        weightKg: 82,
        loggedAt: DateTime(2026, 7, 24),
      );

      result.when(
        ok: (_) => fail('expected Err'),
        err: (failure) => expect(failure, isA<ServerFailure>()),
      );
    });

    test('deleteEntry while offline returns NetworkFailure', () async {
      when(() => networkInfo.isConnected).thenAnswer((_) async => false);

      final result = await repository.deleteEntry(1);

      result.when(
        ok: (_) => fail('expected Err'),
        err: (failure) => expect(failure, isA<NetworkFailure>()),
      );
    });

    test('setGoal while online returns the saved value', () async {
      when(() => networkInfo.isConnected).thenAnswer((_) async => true);
      when(() => remote.setGoal(75)).thenAnswer((_) async => 75.0);

      final result = await repository.setGoal(75);

      result.when(
        ok: (value) => expect(value, 75.0),
        err: (_) => fail('expected Ok'),
      );
    });

    test('setGoal maps a network exception to NetworkFailure', () async {
      when(() => networkInfo.isConnected).thenAnswer((_) async => true);
      when(
        () => remote.setGoal(any()),
      ).thenThrow(const NetworkException('offline'));

      final result = await repository.setGoal(75);

      result.when(
        ok: (_) => fail('expected Err'),
        err: (failure) => expect(failure, isA<NetworkFailure>()),
      );
    });
  });
}
