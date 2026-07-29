import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/core/network/network_info.dart';
import 'package:mobile/features/workout/domain/entities/active_exercise.dart';
import 'package:mobile/features/workout/domain/entities/active_set.dart';
import 'package:mobile/features/workout/domain/entities/active_workout_session.dart';
import 'package:mobile/features/workout/domain/entities/workout_completion_result.dart';
import 'package:mobile/features/workout/domain/entities/workout_detail.dart';
import 'package:mobile/features/workout/domain/repositories/active_workout_repository.dart';
import 'package:mobile/features/workout/domain/repositories/pending_workout_repository.dart';
import 'package:mobile/features/workout/domain/repositories/workout_repository.dart';
import 'package:mobile/features/workout/domain/usecases/finish_workout_usecase.dart';
import 'package:mocktail/mocktail.dart';

class MockWorkoutRepository extends Mock implements WorkoutRepository {}

class MockActiveWorkoutRepository extends Mock
    implements ActiveWorkoutRepository {}

class MockPendingWorkoutRepository extends Mock
    implements PendingWorkoutRepository {}

class MockNetworkInfo extends Mock implements NetworkInfo {}

ActiveWorkoutSession _sessionWithOneCompletedSet() {
  return ActiveWorkoutSession(
    serverId: null,
    name: 'Push Day',
    startedAt: DateTime.now().subtract(const Duration(minutes: 30)),
    exercises: const [
      ActiveExercise(
        exerciseId: 1,
        exerciseName: 'Bench Press',
        sets: [
          ActiveSet(weightKg: 60, reps: 8, isCompleted: true),
          // Auto-prefilled after the set above but never confirmed — must
          // not be synced or counted.
          ActiveSet(weightKg: 60, reps: 8, isCompleted: false),
        ],
      ),
    ],
  );
}

WorkoutDetail _emptyDetail() {
  return WorkoutDetail(
    id: 1,
    name: 'Push Day',
    startedAt: DateTime.now(),
    completedAt: DateTime.now(),
    notes: null,
    exercises: const [],
  );
}

void main() {
  late MockWorkoutRepository workoutRepository;
  late MockActiveWorkoutRepository activeWorkoutRepository;
  late MockPendingWorkoutRepository pendingWorkoutRepository;
  late MockNetworkInfo networkInfo;
  late FinishWorkoutUseCase useCase;

  setUpAll(() {
    registerFallbackValue(_sessionWithOneCompletedSet());
  });

  setUp(() {
    workoutRepository = MockWorkoutRepository();
    activeWorkoutRepository = MockActiveWorkoutRepository();
    pendingWorkoutRepository = MockPendingWorkoutRepository();
    networkInfo = MockNetworkInfo();
    useCase = FinishWorkoutUseCase(
      workoutRepository,
      activeWorkoutRepository,
      pendingWorkoutRepository,
      networkInfo,
    );

    when(() => activeWorkoutRepository.clear()).thenAnswer((_) async {});
    when(() => pendingWorkoutRepository.add(any())).thenAnswer((_) async {});
  });

  test(
    'drops uncompleted sets before syncing; always clears active session',
    () async {
      when(() => networkInfo.isConnected).thenAnswer((_) async => true);
      when(() => workoutRepository.create(any())).thenAnswer((
        invocation,
      ) async {
        final synced =
            invocation.positionalArguments.first as ActiveWorkoutSession;
        expect(synced.exercises.single.sets, hasLength(1));
        expect(synced.exercises.single.sets.single.isCompleted, isTrue);
        return Ok((_emptyDetail(), null));
      });

      await useCase.call(_sessionWithOneCompletedSet());

      verify(() => activeWorkoutRepository.clear()).called(1);
    },
  );

  test(
    'online + sync succeeds: returns the server summary, not the fallback',
    () async {
      const summary = WorkoutCompletionResult(
        durationSeconds: 1800,
        totalExercises: 1,
        totalSets: 1,
        totalVolumeKg: 480,
        volumeDeltaVsLastKg: 320,
        personalRecords: [],
        isSynced: true,
      );
      when(() => networkInfo.isConnected).thenAnswer((_) async => true);
      when(
        () => workoutRepository.create(any()),
      ).thenAnswer((_) async => Ok((_emptyDetail(), summary)));

      final result = await useCase.call(_sessionWithOneCompletedSet());

      expect(result, same(summary));
      verifyNever(() => pendingWorkoutRepository.add(any()));
    },
  );

  test(
    'online + sync succeeds but backend omits a summary: falls back locally',
    () async {
      when(() => networkInfo.isConnected).thenAnswer((_) async => true);
      when(
        () => workoutRepository.create(any()),
      ).thenAnswer((_) async => Ok((_emptyDetail(), null)));

      final result = await useCase.call(_sessionWithOneCompletedSet());

      expect(result.isSynced, isFalse);
      expect(result.totalSets, 1);
      expect(result.totalVolumeKg, 480);
    },
  );

  test(
    'offline: never calls the server; queues the session; local-only result',
    () async {
      when(() => networkInfo.isConnected).thenAnswer((_) async => false);

      final result = await useCase.call(_sessionWithOneCompletedSet());

      expect(result.isSynced, isFalse);
      expect(result.totalSets, 1);
      expect(result.totalExercises, 1);
      verify(() => pendingWorkoutRepository.add(any())).called(1);
      verifyNever(() => workoutRepository.create(any()));
    },
  );

  test(
    'online but sync fails: queues for later retry, still returns local result',
    () async {
      when(() => networkInfo.isConnected).thenAnswer((_) async => true);
      when(
        () => workoutRepository.create(any()),
      ).thenAnswer((_) async => const Err(NetworkFailure()));

      final result = await useCase.call(_sessionWithOneCompletedSet());

      expect(result.isSynced, isFalse);
      verify(() => pendingWorkoutRepository.add(any())).called(1);
    },
  );
}
