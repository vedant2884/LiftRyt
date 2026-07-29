import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/theme_providers.dart';
import 'package:mobile/features/auth/domain/entities/app_user.dart';
import 'package:mobile/features/auth/presentation/providers/auth_providers.dart';
import 'package:mobile/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:mobile/features/dashboard/domain/entities/weekly_progress_day.dart';
import 'package:mobile/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:mobile/features/workout/domain/entities/active_workout_session.dart';
import 'package:mobile/features/workout/presentation/providers/active_workout_providers.dart';
import 'package:mobile/main.dart';

const _fakeUser = AppUser(uid: 'test-uid', email: 'athlete@example.com');

final _emptyDashboard = DashboardSummary(
  todayWorkout: null,
  streakDays: 0,
  currentWeightKg: null,
  currentWeightLoggedAt: null,
  recentPr: null,
  weeklyProgress: [
    for (var i = 6; i >= 0; i--)
      WeeklyProgressDay(
        date: DateTime.now().subtract(Duration(days: i)),
        completed: false,
      ),
  ],
);

/// Overrides `build()` to skip the real implementation's Hive read (and
/// pending-sync side effect) entirely — this test never calls
/// `HiveService.init()`, so no box exists to read from.
class _FakeActiveWorkout extends ActiveWorkout {
  @override
  ActiveWorkoutSession? build() => null;
}

/// Same reasoning as [_FakeActiveWorkout]: `AppThemeMode.build()` reads a
/// Hive box this test never opens.
class _FakeAppThemeMode extends AppThemeMode {
  @override
  ThemeMode build() => ThemeMode.system;
}

void main() {
  testWidgets(
    'signed-in app shows the real Dashboard and switches tabs via bottom nav',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith((ref) => Stream.value(_fakeUser)),
            dashboardProvider.overrideWith((ref) async => _emptyDashboard),
            activeWorkoutProvider.overrideWith(_FakeActiveWorkout.new),
            appThemeModeProvider.overrideWith(_FakeAppThemeMode.new),
          ],
          child: const LiftRytApp(),
        ),
      );
      await tester.pumpAndSettle();

      // The Dashboard's honest empty state for a brand-new user — proves the
      // real screen rendered, not the Phase 0 placeholder.
      expect(find.text('Not logged yet'), findsOneWidget);
      expect(find.text('Log Workout'), findsOneWidget);

      await tester.tap(find.widgetWithText(NavigationDestination, 'Log'));
      await tester.pumpAndSettle();

      // No active session — the Log tab still renders its real landing
      // screen (quick-start + custom-workout fallback), not an error.
      expect(find.text('Start a workout'), findsOneWidget);
    },
  );

  testWidgets('signed-out app is redirected to the login screen', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          appThemeModeProvider.overrideWith(_FakeAppThemeMode.new),
        ],
        child: const LiftRytApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Start a workout'), findsNothing);
  });
}
