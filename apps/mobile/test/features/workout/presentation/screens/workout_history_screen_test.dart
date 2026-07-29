import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/workout/domain/entities/workout_summary.dart';
import 'package:mobile/features/workout/domain/repositories/workout_repository.dart';
import 'package:mobile/features/workout/presentation/providers/active_workout_providers.dart';
import 'package:mobile/features/workout/presentation/providers/workout_history_providers.dart';
import 'package:mobile/features/workout/presentation/screens/workout_history_screen.dart';
import 'package:mocktail/mocktail.dart';

class MockWorkoutRepository extends Mock implements WorkoutRepository {}

final _pushDay = WorkoutSummary(
  id: 1,
  name: 'Push Day',
  startedAt: DateTime(2026, 7),
  completedAt: DateTime(2026, 7),
  exerciseCount: 3,
  setCount: 9,
  volumeKg: 1200,
);

Widget _harness(WorkoutRepository repository) {
  return ProviderScope(
    overrides: [
      workoutRepositoryProvider.overrideWithValue(repository),
      recentWorkoutsProvider.overrideWith((ref) async => [_pushDay]),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      home: const WorkoutHistoryScreen(),
    ),
  );
}

Future<void> _swipeAway(WidgetTester tester) async {
  await tester.drag(find.byType(Dismissible), const Offset(-500, 0));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('lists past workouts', (tester) async {
    final repository = MockWorkoutRepository();

    await tester.pumpWidget(_harness(repository));
    await tester.pumpAndSettle();

    expect(find.text('Push Day'), findsOneWidget);
  });

  testWidgets('shows an empty state when nothing has been logged yet', (
    tester,
  ) async {
    final repository = MockWorkoutRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          workoutRepositoryProvider.overrideWithValue(repository),
          recentWorkoutsProvider.overrideWith((ref) async => []),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const WorkoutHistoryScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No workouts logged yet'), findsOneWidget);
  });

  testWidgets('swiping a workout shows a confirmation dialog', (tester) async {
    final repository = MockWorkoutRepository();

    await tester.pumpWidget(_harness(repository));
    await tester.pump();

    await _swipeAway(tester);

    expect(find.text('Delete Workout?'), findsOneWidget);
    expect(find.text('This action cannot be undone.'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Cancel'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Delete'), findsOneWidget);
  });

  testWidgets('cancelling the confirmation keeps the workout in the list', (
    tester,
  ) async {
    final repository = MockWorkoutRepository();

    await tester.pumpWidget(_harness(repository));
    await tester.pump();

    await _swipeAway(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Push Day'), findsOneWidget);
    verifyNever(() => repository.delete(any()));
  });

  testWidgets(
    'confirming deletion removes the workout and refreshes history',
    (tester) async {
      final repository = MockWorkoutRepository();
      when(() => repository.delete(1)).thenAnswer((_) async => const Ok(null));

      await tester.pumpWidget(_harness(repository));
      await tester.pump();

      await _swipeAway(tester);
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(find.text('Push Day'), findsNothing);
      verify(() => repository.delete(1)).called(1);
    },
  );

  testWidgets(
    'a failed deletion keeps the workout and shows an error, not a crash',
    (tester) async {
      final repository = MockWorkoutRepository();
      when(
        () => repository.delete(1),
      ).thenAnswer((_) async => const Err(ServerFailure('Server exploded')));

      await tester.pumpWidget(_harness(repository));
      await tester.pump();

      await _swipeAway(tester);
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();

      // Still there — the tile snapped back into place, not resurrected.
      expect(find.text('Push Day'), findsOneWidget);
      expect(find.textContaining('Server exploded'), findsOneWidget);
    },
  );
}
