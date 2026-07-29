import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/error/exceptions.dart';
import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/core/network/network_info.dart';
import 'package:mobile/features/exercises/data/datasources/exercise_local_datasource.dart';
import 'package:mobile/features/exercises/data/datasources/exercise_remote_datasource.dart';
import 'package:mobile/features/exercises/data/models/exercise_model.dart';
import 'package:mobile/features/exercises/data/repositories/exercise_repository_impl.dart';
import 'package:mocktail/mocktail.dart';

class MockExerciseRemoteDataSource extends Mock
    implements ExerciseRemoteDataSource {}

class MockExerciseLocalDataSource extends Mock
    implements ExerciseLocalDataSource {}

class MockNetworkInfo extends Mock implements NetworkInfo {}

const _benchPress = ExerciseModel(
  id: 1,
  name: 'Bench Press',
  primaryMuscle: 'Chest',
  equipment: 'Barbell',
  movementType: 'Compound',
  isCustom: false,
  isFavorite: false,
);
const _inclineBenchPress = ExerciseModel(
  id: 2,
  name: 'Incline Bench Press',
  primaryMuscle: 'Chest',
  equipment: 'Barbell',
  movementType: 'Compound',
  isCustom: false,
  isFavorite: true,
);
const _lateralRaise = ExerciseModel(
  id: 3,
  name: 'Lateral Raise',
  primaryMuscle: 'Shoulders',
  equipment: 'Dumbbell',
  movementType: 'Isolation',
  isCustom: false,
  isFavorite: false,
);
const _myCableCurl = ExerciseModel(
  id: 4,
  name: 'My Cable Curl',
  primaryMuscle: 'Biceps',
  equipment: 'Cable',
  movementType: 'Isolation',
  isCustom: true,
  isFavorite: false,
);

const _allExercises = <ExerciseModel>[
  _benchPress,
  _inclineBenchPress,
  _lateralRaise,
  _myCableCurl,
];

const _benchPressDetailJson = <String, dynamic>{
  'id': 1,
  'name': 'Bench Press',
  'primary_muscle': 'Chest',
  'equipment': 'Barbell',
  'movement_type': 'Compound',
  'is_custom': false,
  'is_favorite': false,
  'stats': {
    'times_performed': 0,
    'last_performed_at': null,
    'personal_best': null,
  },
  'notes': null,
  'intelligence': null,
};

void main() {
  late MockExerciseRemoteDataSource remote;
  late MockExerciseLocalDataSource local;
  late MockNetworkInfo networkInfo;
  late ExerciseRepositoryImpl repository;

  setUpAll(() {
    registerFallbackValue(<String, dynamic>{});
  });

  setUp(() {
    remote = MockExerciseRemoteDataSource();
    local = MockExerciseLocalDataSource();
    networkInfo = MockNetworkInfo();
    repository = ExerciseRepositoryImpl(remote, local, networkInfo);
  });

  group('search', () {
    test('fetches and caches once, then serves subsequent searches from '
        'the cache without touching the network again', () async {
      when(() => local.getCached()).thenReturn(null);
      when(() => networkInfo.isConnected).thenAnswer((_) async => true);
      when(() => remote.fetchAll()).thenAnswer((_) async => _allExercises);
      when(() => local.cache(any())).thenAnswer((_) async {});

      await repository.search();

      when(() => local.getCached()).thenReturn(_allExercises);
      await repository.search(query: 'bench');

      verify(() => remote.fetchAll()).called(1);
    });

    test(
      'offline with nothing cached yet returns a NetworkFailure',
      () async {
        when(() => local.getCached()).thenReturn(null);
        when(() => networkInfo.isConnected).thenAnswer((_) async => false);

        final result = await repository.search();

        result.when(
          ok: (_) => fail('expected Err'),
          err: (failure) => expect(failure, isA<NetworkFailure>()),
        );
      },
    );

    test('filters by name substring, case-insensitively', () async {
      when(() => local.getCached()).thenReturn(_allExercises);

      final result = await repository.search(query: 'BENCH');

      final names = result.when(
        ok: (exercises) => exercises.map((e) => e.name).toSet(),
        err: (_) => <String>{},
      );
      expect(names, {'Bench Press', 'Incline Bench Press'});
    });

    test('ranks an exact match ahead of a starts-with match ahead of a '
        'contains match', () async {
      when(() => local.getCached()).thenReturn(const [
        ExerciseModel(
          id: 10,
          name: 'Close-Grip Bench Press',
          primaryMuscle: 'Triceps',
          equipment: 'Barbell',
          movementType: 'Compound',
          isCustom: false,
          isFavorite: false,
        ),
        ExerciseModel(
          id: 11,
          name: 'Bench',
          primaryMuscle: 'Chest',
          equipment: 'Barbell',
          movementType: 'Compound',
          isCustom: false,
          isFavorite: false,
        ),
        _benchPress,
      ]);

      final result = await repository.search(query: 'Bench');

      final names = result.when(
        ok: (exercises) => exercises.map((e) => e.name).toList(),
        err: (_) => <String>[],
      );
      expect(names, ['Bench', 'Bench Press', 'Close-Grip Bench Press']);
    });

    test('filters by muscle, equipment, and movement type', () async {
      when(() => local.getCached()).thenReturn(_allExercises);

      final result = await repository.search(
        muscle: 'Shoulders',
        equipment: 'Dumbbell',
        movementType: 'Isolation',
      );

      final names = result.when(
        ok: (exercises) => exercises.map((e) => e.name).toSet(),
        err: (_) => <String>{},
      );
      expect(names, {'Lateral Raise'});
    });

    test('favoritesOnly excludes everything not favorited', () async {
      when(() => local.getCached()).thenReturn(_allExercises);

      final result = await repository.search(favoritesOnly: true);

      final names = result.when(
        ok: (exercises) => exercises.map((e) => e.name).toSet(),
        err: (_) => <String>{},
      );
      expect(names, {'Incline Bench Press'});
    });
  });

  group('mutations invalidate the cache', () {
    setUp(() {
      when(() => local.clear()).thenAnswer((_) async {});
      when(() => local.clearDetail(any())).thenAnswer((_) async {});
    });

    test('createCustom clears the cache on success', () async {
      when(
        () => remote.createCustom(any()),
      ).thenAnswer((_) async => _myCableCurl);

      await repository.createCustom(
        name: 'My Cable Curl',
        primaryMuscle: 'Biceps',
        equipment: 'Cable',
        movementType: 'Isolation',
      );

      verify(() => local.clear()).called(1);
    });

    test('updateCustom clears the cache on success', () async {
      when(
        () => remote.updateCustom(any(), any()),
      ).thenAnswer((_) async => _myCableCurl);

      await repository.updateCustom(
        4,
        name: 'Renamed',
        primaryMuscle: 'Biceps',
        equipment: 'Cable',
        movementType: 'Isolation',
      );

      verify(() => local.clear()).called(1);
    });

    test('archiveCustom clears the cache on success', () async {
      when(() => remote.archiveCustom(any())).thenAnswer((_) async {});

      await repository.archiveCustom(4);

      verify(() => local.clear()).called(1);
    });

    test('setFavorite clears the cache on success', () async {
      when(
        () => remote.setFavorite(any(), isFavorite: any(named: 'isFavorite')),
      ).thenAnswer((_) async {});

      await repository.setFavorite(1, isFavorite: true);

      verify(() => local.clear()).called(1);
    });
  });

  group('error mapping', () {
    test('a 409 response maps to ConflictFailure', () async {
      when(() => remote.createCustom(any())).thenThrow(
        DioException(
          requestOptions: RequestOptions(),
          response: Response(
            requestOptions: RequestOptions(),
            statusCode: 409,
          ),
        ),
      );

      final result = await repository.createCustom(
        name: 'Bench Press',
        primaryMuscle: 'Chest',
        equipment: 'Barbell',
        movementType: 'Compound',
      );

      result.when(
        ok: (_) => fail('expected Err'),
        err: (failure) => expect(failure, isA<ConflictFailure>()),
      );
    });

    test(
      'a fetch failure while online with nothing cached maps to '
      'NetworkFailure',
      () async {
        when(() => networkInfo.isConnected).thenAnswer((_) async => true);
        when(
          () => remote.fetchDetail(any()),
        ).thenThrow(const NetworkException());
        when(() => local.getCachedDetail(any())).thenReturn(null);

        final result = await repository.getDetail(1);

        result.when(
          ok: (_) => fail('expected Err'),
          err: (failure) => expect(failure, isA<NetworkFailure>()),
        );
      },
    );

    test('a 404 on getDetail surfaces immediately as "not found", never '
        'falling back to a stale cache', () async {
      when(() => networkInfo.isConnected).thenAnswer((_) async => true);
      when(() => remote.fetchDetail(any())).thenThrow(
        DioException(
          requestOptions: RequestOptions(),
          response: Response(requestOptions: RequestOptions(), statusCode: 404),
        ),
      );

      final result = await repository.getDetail(1);

      result.when(
        ok: (_) => fail('expected Err'),
        err: (failure) => expect(failure, isA<ServerFailure>()),
      );
      verifyNever(() => local.getCachedDetail(any()));
    });

    test('offline with a cached detail falls back to it', () async {
      when(() => networkInfo.isConnected).thenAnswer((_) async => false);
      when(
        () => local.getCachedDetail(any()),
      ).thenReturn(_benchPressDetailJson);

      final result = await repository.getDetail(1);

      result.when(
        ok: (detail) => expect(detail.exercise.name, 'Bench Press'),
        err: (_) => fail('expected Ok from cache'),
      );
    });
  });
}
