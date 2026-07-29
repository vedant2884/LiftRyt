import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/workout/domain/entities/active_workout_session.dart';
import 'package:mobile/features/workout/domain/entities/workout_summary.dart';
import 'package:mobile/features/workout/domain/repositories/active_workout_repository.dart';
import 'package:mobile/features/workout/domain/repositories/workout_repository.dart';
import 'package:mobile/features/workout/presentation/providers/active_workout_providers.dart';
import 'package:mobile/features/workout/presentation/providers/workout_history_providers.dart';
import 'package:mobile/features/workout/presentation/screens/start_workout_screen.dart';
import 'package:mocktail/mocktail.dart';

class MockActiveWorkoutRepository extends Mock
    implements ActiveWorkoutRepository {}

class MockWorkoutRepository extends Mock implements WorkoutRepository {}

/// Bypasses `build()`'s real Hive read and pending-sync side effect —
/// mutation methods (`start`, `startSession`, ...) are inherited unchanged
/// from the real `ActiveWorkout`, so a tap still exercises the actual
/// session-construction logic, it just never touches Hive.
class _NoOpActiveWorkout extends ActiveWorkout {
  @override
  ActiveWorkoutSession? build() => null;
}

WorkoutSummary _pushDaySummary({required int id}) => WorkoutSummary(
  id: id,
  name: 'Push Day',
  startedAt: DateTime(2026, 7),
  completedAt: DateTime(2026, 7),
  exerciseCount: 3,
  setCount: 9,
  volumeKg: 1200,
);

final WorkoutSummary _pushDay = _pushDaySummary(id: 1);

Widget _harness({
  required List<WorkoutSummary> recent,
  required ActiveWorkoutRepository activeWorkoutRepository,
  required WorkoutRepository workoutRepository,
}) {
  return ProviderScope(
    overrides: [
      recentWorkoutsProvider.overrideWith((ref) async => recent),
      activeWorkoutProvider.overrideWith(_NoOpActiveWorkout.new),
      activeWorkoutRepositoryProvider.overrideWithValue(
        activeWorkoutRepository,
      ),
      workoutRepositoryProvider.overrideWithValue(workoutRepository),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      home: const StartWorkoutScreen(),
    ),
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(ActiveWorkoutSession.start('fallback'));
  });

  testWidgets('shows the History action in the AppBar', (tester) async {
    final activeWorkoutRepository = MockActiveWorkoutRepository();
    final workoutRepository = MockWorkoutRepository();

    await tester.pumpWidget(
      _harness(
        recent: const [],
        activeWorkoutRepository: activeWorkoutRepository,
        workoutRepository: workoutRepository,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('Workout History'), findsOneWidget);
  });

  testWidgets('shows a deduped quick-start chip per recent workout name', (
    tester,
  ) async {
    final activeWorkoutRepository = MockActiveWorkoutRepository();
    final workoutRepository = MockWorkoutRepository();

    await tester.pumpWidget(
      _harness(
        recent: [_pushDay, _pushDaySummary(id: 2)],
        activeWorkoutRepository: activeWorkoutRepository,
        workoutRepository: workoutRepository,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Push Day'), findsOneWidget);
  });

  testWidgets('tapping a quick-start chip starts that workout', (
    tester,
  ) async {
    final activeWorkoutRepository = MockActiveWorkoutRepository();
    when(() => activeWorkoutRepository.save(any())).thenAnswer((_) async {});
    final workoutRepository = MockWorkoutRepository();
    when(
      () => workoutRepository.getLatestByName('Push Day'),
    ).thenAnswer((_) async => const Err(NetworkFailure()));

    await tester.pumpWidget(
      _harness(
        recent: [_pushDay],
        activeWorkoutRepository: activeWorkoutRepository,
        workoutRepository: workoutRepository,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Push Day'));
    // Not pumpAndSettle: tapping flips `_isStarting`, which shows an
    // indeterminate CircularProgressIndicator that never settles on its own
    // — in the real app this screen is replaced by navigation before that
    // matters, but nothing here triggers that, so just pump the async gap.
    await tester.pump();
    await tester.pump();

    final saved =
        verify(() => activeWorkoutRepository.save(captureAny())).captured.single
            as ActiveWorkoutSession;
    expect(saved.name, 'Push Day');
  });

  testWidgets('the custom-workout name field starts a plain session', (
    tester,
  ) async {
    final activeWorkoutRepository = MockActiveWorkoutRepository();
    when(() => activeWorkoutRepository.save(any())).thenAnswer((_) async {});
    final workoutRepository = MockWorkoutRepository();
    when(
      () => workoutRepository.getLatestByName('Cardio'),
    ).thenAnswer((_) async => const Err(NetworkFailure()));

    await tester.pumpWidget(
      _harness(
        recent: const [],
        activeWorkoutRepository: activeWorkoutRepository,
        workoutRepository: workoutRepository,
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Cardio');
    await tester.tap(find.byIcon(Icons.arrow_forward));
    // Not pumpAndSettle — see the comment on the equivalent tap above.
    await tester.pump();
    await tester.pump();

    final saved =
        verify(() => activeWorkoutRepository.save(captureAny())).captured.single
            as ActiveWorkoutSession;
    expect(saved.name, 'Cardio');
  });
}
