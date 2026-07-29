import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/workout/domain/entities/workout_detail.dart';
import 'package:mobile/features/workout/domain/repositories/workout_repository.dart';
import 'package:mobile/features/workout/presentation/providers/active_workout_providers.dart';
import 'package:mobile/features/workout/presentation/providers/workout_history_providers.dart';
import 'package:mobile/features/workout/presentation/screens/workout_detail_screen.dart';
import 'package:mocktail/mocktail.dart';

class MockWorkoutRepository extends Mock implements WorkoutRepository {}

final _legDay = WorkoutDetail(
  id: 1,
  name: 'Leg Day',
  startedAt: DateTime(2026, 7),
  completedAt: DateTime(2026, 7),
  notes: null,
  exercises: const [
    WorkoutExerciseDetail(
      exerciseId: 1,
      exerciseName: 'Squat',
      sets: [WorkoutSetDetail(setNumber: 1, weightKg: 100, reps: 5)],
    ),
  ],
);

Widget _harness(WorkoutRepository repository) {
  return ProviderScope(
    overrides: [
      workoutRepositoryProvider.overrideWithValue(repository),
      workoutDetailProvider(1).overrideWith((ref) async => _legDay),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const WorkoutDetailScreen(workoutId: 1),
                ),
              ),
              child: const Text('Open workout'),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> _openDetailAndTapDelete(WidgetTester tester) async {
  await tester.tap(find.text('Open workout'));
  await tester.pumpAndSettle();

  await tester.tap(find.byType(PopupMenuButton<String>));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(PopupMenuItem<String>, 'Delete'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the overflow menu offers Edit, Duplicate, and Delete', (
    tester,
  ) async {
    final repository = MockWorkoutRepository();

    await tester.pumpWidget(_harness(repository));
    await tester.tap(find.text('Open workout'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(PopupMenuItem<String>, 'Edit'), findsOneWidget);
    expect(
      find.widgetWithText(PopupMenuItem<String>, 'Duplicate'),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(PopupMenuItem<String>, 'Delete'),
      findsOneWidget,
    );
  });

  testWidgets('tapping Delete shows the confirmation dialog', (tester) async {
    final repository = MockWorkoutRepository();

    await tester.pumpWidget(_harness(repository));
    await _openDetailAndTapDelete(tester);

    expect(find.text('Delete Workout?'), findsOneWidget);
    expect(find.text('This action cannot be undone.'), findsOneWidget);
    verifyNever(() => repository.delete(any()));
  });

  testWidgets('cancelling the dialog stays on the workout detail screen', (
    tester,
  ) async {
    final repository = MockWorkoutRepository();

    await tester.pumpWidget(_harness(repository));
    await _openDetailAndTapDelete(tester);

    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Leg Day'), findsOneWidget);
    verifyNever(() => repository.delete(any()));
  });

  testWidgets(
    'confirming deletion removes the workout and returns to the previous '
    'screen',
    (tester) async {
      final repository = MockWorkoutRepository();
      when(() => repository.delete(1)).thenAnswer((_) async => const Ok(null));

      await tester.pumpWidget(_harness(repository));
      await _openDetailAndTapDelete(tester);

      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(find.text('Open workout'), findsOneWidget);
      expect(find.text('Leg Day'), findsNothing);
      verify(() => repository.delete(1)).called(1);
    },
  );

  testWidgets(
    'a failed deletion shows an error and keeps the workout on screen',
    (tester) async {
      final repository = MockWorkoutRepository();
      when(
        () => repository.delete(1),
      ).thenAnswer((_) async => const Err(ServerFailure('Server exploded')));

      await tester.pumpWidget(_harness(repository));
      await _openDetailAndTapDelete(tester);

      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(find.text('Leg Day'), findsOneWidget);
      expect(find.textContaining('Server exploded'), findsOneWidget);
    },
  );
}
