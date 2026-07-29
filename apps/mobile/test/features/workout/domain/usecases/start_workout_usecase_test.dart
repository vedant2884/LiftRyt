import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/features/workout/domain/entities/workout_detail.dart';
import 'package:mobile/features/workout/domain/repositories/workout_repository.dart';
import 'package:mobile/features/workout/domain/usecases/start_workout_usecase.dart';
import 'package:mocktail/mocktail.dart';

class MockWorkoutRepository extends Mock implements WorkoutRepository {}

void main() {
  late MockWorkoutRepository repository;
  late StartWorkoutUseCase useCase;

  setUp(() {
    repository = MockWorkoutRepository();
    useCase = StartWorkoutUseCase(repository);
  });

  test(
    'prefills exercises and sets from the last workout with the same name, '
    'as a new (unsynced) workout, with sets requiring confirmation',
    () async {
      final previous = WorkoutDetail(
        id: 1,
        name: 'Push Day',
        startedAt: DateTime.now(),
        completedAt: DateTime.now(),
        notes: null,
        exercises: const [
          WorkoutExerciseDetail(
            exerciseId: 5,
            exerciseName: 'Bench Press',
            sets: [WorkoutSetDetail(setNumber: 1, weightKg: 60, reps: 8)],
          ),
        ],
      );
      when(
        () => repository.getLatestByName('Push Day'),
      ).thenAnswer((_) async => Ok(previous));

      final session = await useCase.call(name: 'Push Day');

      expect(session.serverId, isNull);
      expect(session.exercises, hasLength(1));
      expect(session.exercises.single.exerciseName, 'Bench Press');
      expect(session.exercises.single.sets.single.weightKg, 60);
      expect(session.exercises.single.sets.single.isCompleted, isFalse);
    },
  );

  test(
    'falls back to a blank session when there is no previous workout with '
    'that name',
    () async {
      when(() => repository.getLatestByName('Leg Day')).thenAnswer(
        (_) async => const Err(ServerFailure('Not found')),
      );

      final session = await useCase.call(name: 'Leg Day');

      expect(session.exercises, isEmpty);
      expect(session.name, 'Leg Day');
    },
  );

  test('skips the lookup entirely when prefillFromLast is false', () async {
    final session = await useCase.call(
      name: 'New Routine',
      prefillFromLast: false,
    );

    expect(session.exercises, isEmpty);
    verifyNever(() => repository.getLatestByName(any()));
  });
}
