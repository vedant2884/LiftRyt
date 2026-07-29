import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/widgets/liftryt/liftryt_loading_indicator.dart';
import 'package:mobile/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:mobile/features/dashboard/domain/entities/recent_pr.dart';
import 'package:mobile/features/dashboard/domain/entities/weekly_progress_day.dart';
import 'package:mobile/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:mobile/features/dashboard/presentation/screens/dashboard_screen.dart';

final _summary = DashboardSummary(
  todayWorkout: null,
  streakDays: 5,
  currentWeightKg: 72.3,
  currentWeightLoggedAt: DateTime.now(),
  recentPr: RecentPr(
    exerciseName: 'Bench Press',
    weightKg: 80,
    reps: 5,
    estimatedOneRepMaxKg: 92,
    achievedAt: DateTime.now(),
  ),
  weeklyProgress: [
    for (var i = 6; i >= 0; i--)
      WeeklyProgressDay(
        date: DateTime.now().subtract(Duration(days: i)),
        completed: i.isEven,
      ),
  ],
);

void main() {
  testWidgets('shows a loading indicator while the dashboard is fetching', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dashboardProvider.overrideWith(
            (ref) => Completer<DashboardSummary>().future,
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: DashboardScreen()),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(LiftRytLoadingIndicator), findsOneWidget);
  });

  testWidgets('shows a retry action when the dashboard fails to load', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dashboardProvider.overrideWith(
            (ref) async => throw const NetworkFailure(),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: DashboardScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No internet connection'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Retry'), findsOneWidget);
  });

  testWidgets('shows weight, PR, and quick actions once loaded', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [dashboardProvider.overrideWith((ref) async => _summary)],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: DashboardScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('72.3 kg'), findsOneWidget);
    expect(find.textContaining('Bench Press'), findsOneWidget);
    expect(find.text('Log Workout'), findsOneWidget);
    expect(find.text('Track Weight'), findsOneWidget);
    expect(find.text('View Analytics'), findsOneWidget);
  });
}
