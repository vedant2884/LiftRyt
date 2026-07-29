import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/workout/domain/entities/active_exercise.dart';
import 'package:mobile/features/workout/domain/entities/active_set.dart';
import 'package:mobile/features/workout/domain/entities/active_workout_session.dart';
import 'package:mobile/features/workout/domain/repositories/active_workout_repository.dart';
import 'package:mobile/features/workout/presentation/providers/active_workout_providers.dart';
import 'package:mobile/features/workout/presentation/screens/active_workout_screen.dart';
import 'package:mocktail/mocktail.dart';

class MockActiveWorkoutRepository extends Mock
    implements ActiveWorkoutRepository {}

/// Overrides only `build()` (bypassing the real Hive read and pending-sync
/// side effect); every mutation method (`addExercise`, `setCompletion`, ...)
/// is inherited unchanged from the real `ActiveWorkout`, so this exercises
/// the actual notifier logic end-to-end through the UI.
class _SeededActiveWorkout extends ActiveWorkout {
  @override
  ActiveWorkoutSession? build() {
    return ActiveWorkoutSession(
      serverId: null,
      name: 'Push Day',
      startedAt: DateTime.now(),
      exercises: const [
        ActiveExercise(
          exerciseId: 1,
          exerciseName: 'Bench Press',
          sets: [ActiveSet(weightKg: 60, reps: 8, isCompleted: false)],
        ),
      ],
    );
  }
}

void main() {
  setUpAll(() {
    registerFallbackValue(
      ActiveWorkoutSession.start('fallback'),
    );
  });

  testWidgets(
    'completing a set updates the live summary bar; the next set is only '
    'added on an explicit "Add Set" tap',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final repository = MockActiveWorkoutRepository();
      when(() => repository.save(any())).thenAnswer((_) async {});

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            activeWorkoutProvider.overrideWith(_SeededActiveWorkout.new),
            activeWorkoutRepositoryProvider.overrideWithValue(repository),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const ActiveWorkoutScreen(),
          ),
        ),
      );
      await tester.pump();

      // The Semantics wrapper's own label merges with its Text children's
      // automatic labels ("Sets: 0\nSets\n0"), so match the leading segment.
      expect(find.bySemanticsLabel(RegExp('^Sets: 0')), findsOneWidget);
      expect(find.text('Finish Workout'), findsOneWidget);

      // The Finish button is disabled until at least one set is completed —
      // Nielsen's error prevention, not just a visual affordance.
      final finishButton = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Finish Workout'),
      );
      expect(finishButton.onPressed, isNull);

      await tester.tap(find.byIcon(Icons.check).first);
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel(RegExp('^Sets: 1')), findsOneWidget);
      // No auto-appended set — completing a set no longer creates another.
      expect(find.byIcon(Icons.check), findsNWidgets(1));

      await tester.tap(find.text('Add Set'));
      await tester.pumpAndSettle();

      // Tapping "Add Set" explicitly is what creates the next (prefilled,
      // incomplete) set.
      expect(find.byIcon(Icons.check), findsNWidgets(2));

      final finishButtonAfter = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Finish Workout'),
      );
      expect(finishButtonAfter.onPressed, isNotNull);

      verify(() => repository.save(any())).called(greaterThan(0));
      semantics.dispose();
    },
  );

  test(
    'addExercise keeps a previous exercise even with zero completed sets, '
    'pruning only its incomplete sets — regression test for exercises '
    'disappearing when a new one is added',
    () async {
      final repository = MockActiveWorkoutRepository();
      when(() => repository.save(any())).thenAnswer((_) async {});

      final container = ProviderContainer(
        overrides: [
          activeWorkoutProvider.overrideWith(_SeededActiveWorkout.new),
          activeWorkoutRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);
      container.read(activeWorkoutProvider); // triggers build()

      // The seeded "Bench Press" set is never completed here.
      await container
          .read(activeWorkoutProvider.notifier)
          .addExercise(exerciseId: 2, exerciseName: 'Lat Pulldown');

      final session = container.read(activeWorkoutProvider)!;
      expect(session.exercises, hasLength(2));
      expect(session.exercises[0].exerciseName, 'Bench Press');
      expect(session.exercises[0].sets, isEmpty);
      expect(session.exercises[1].exerciseName, 'Lat Pulldown');
    },
  );

  test(
    "addExercise keeps a previous exercise's completed sets untouched while "
    'dropping its incomplete ones',
    () async {
      final repository = MockActiveWorkoutRepository();
      when(() => repository.save(any())).thenAnswer((_) async {});

      final container = ProviderContainer(
        overrides: [
          activeWorkoutProvider.overrideWith(_SeededActiveWorkout.new),
          activeWorkoutRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);
      container.read(activeWorkoutProvider);
      final notifier = container.read(activeWorkoutProvider.notifier);

      await notifier.setCompletion(0, 0, isCompleted: true);
      await notifier.addSet(0); // a fresh, incomplete second set
      await notifier.addExercise(exerciseId: 2, exerciseName: 'Lat Pulldown');

      final session = container.read(activeWorkoutProvider)!;
      expect(session.exercises, hasLength(2));
      final benchPress = session.exercises[0];
      expect(benchPress.exerciseName, 'Bench Press');
      expect(benchPress.sets, hasLength(1));
      expect(benchPress.sets.single.isCompleted, isTrue);
      expect(benchPress.sets.single.weightKg, 60);
      expect(benchPress.sets.single.reps, 8);
      expect(session.exercises[1].exerciseName, 'Lat Pulldown');
    },
  );

  test(
    'startSession replaces the current session with the given one, '
    'unmodified — proves the generic entry point a "start from template" '
    'feature would use persists exactly what it builds',
    () async {
      final repository = MockActiveWorkoutRepository();
      when(() => repository.save(any())).thenAnswer((_) async {});

      final container = ProviderContainer(
        overrides: [
          activeWorkoutProvider.overrideWith(_SeededActiveWorkout.new),
          activeWorkoutRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);
      container.read(activeWorkoutProvider);

      // Mirrors how a Workout Template's exercise list would be turned
      // into a fresh session: one blank, incomplete starter set per
      // exercise — no weight/reps/completion carried over from anywhere,
      // since a template has none of those to carry over in the first
      // place.
      final fromTemplate = ActiveWorkoutSession(
        serverId: null,
        name: 'Leg Day',
        startedAt: DateTime.now(),
        exercises: const [
          ActiveExercise(
            exerciseId: 5,
            exerciseName: 'Squat',
            sets: [ActiveSet(weightKg: 0, reps: 0, isCompleted: false)],
          ),
          ActiveExercise(
            exerciseId: 6,
            exerciseName: 'Leg Press',
            sets: [ActiveSet(weightKg: 0, reps: 0, isCompleted: false)],
          ),
        ],
      );

      await container
          .read(activeWorkoutProvider.notifier)
          .startSession(fromTemplate);

      final session = container.read(activeWorkoutProvider)!;
      expect(session.name, 'Leg Day');
      expect(session.exercises, hasLength(2));
      for (final exercise in session.exercises) {
        expect(exercise.sets, hasLength(1));
        expect(exercise.sets.single.weightKg, 0);
        expect(exercise.sets.single.reps, 0);
        expect(exercise.sets.single.isCompleted, isFalse);
      }
      verify(() => repository.save(fromTemplate)).called(1);
    },
  );

  testWidgets('discarding asks for confirmation before clearing the session', (
    tester,
  ) async {
    final repository = MockActiveWorkoutRepository();
    when(() => repository.save(any())).thenAnswer((_) async {});
    when(repository.clear).thenAnswer((_) async {});

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          activeWorkoutProvider.overrideWith(_SeededActiveWorkout.new),
          activeWorkoutRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ActiveWorkoutScreen(),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byTooltip('Discard workout'));
    await tester.pumpAndSettle();

    expect(find.text('Discard workout?'), findsOneWidget);
    verifyNever(repository.clear);

    await tester.tap(find.widgetWithText(TextButton, 'Discard'));
    await tester.pumpAndSettle();

    verify(repository.clear).called(1);
  });
}
