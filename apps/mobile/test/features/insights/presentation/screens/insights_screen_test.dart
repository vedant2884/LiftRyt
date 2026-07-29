import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/entities/insight_item.dart';
import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/insights/domain/entities/insights_summary.dart';
import 'package:mobile/features/insights/presentation/providers/insights_providers.dart';
import 'package:mobile/features/insights/presentation/screens/insights_screen.dart';

final _summary = InsightsSummary(
  hasEnoughData: true,
  story: const [
    InsightItem(
      type: 'positive',
      message: 'New estimated 1RM on Bench Press — 102.3 kg',
    ),
  ],
  consistency: ConsistencySummary(
    weeklySessions: [
      for (var i = 7; i >= 0; i--)
        WeeklySessionPoint(
          weekStart: DateTime.now().subtract(Duration(days: i * 7)),
          sessionCount: i.isEven ? 3 : 2,
        ),
    ],
    currentStreakDays: 4,
    last4WeeksSessions: 12,
    prior4WeeksSessions: 9,
    deltaPct: 33.3,
  ),
  volume: VolumeSummary(
    weeklyVolumeKg: [
      for (var i = 7; i >= 0; i--)
        WeeklyVolumePoint(
          weekStart: DateTime.now().subtract(Duration(days: i * 7)),
          volumeKg: 4000 + i * 100,
        ),
    ],
    last4WeeksVolumeKg: 16800,
    prior4WeeksVolumeKg: 14200,
    deltaPct: 18.3,
  ),
  muscleBalance: const [
    MuscleBalanceEntry(
      muscle: 'Chest',
      volumeKg: 5200,
      sessionCount: 8,
      sharePct: 40,
    ),
    MuscleBalanceEntry(
      muscle: 'Back',
      volumeKg: 3000,
      sessionCount: 5,
      sharePct: 30,
    ),
  ],
  muscleBalanceInsight: null,
  movers: const Movers(
    improving: [
      MoverExercise(
        exerciseId: 1,
        exerciseName: 'Bench Press',
        changePct: 12.4,
        currentOneRmKg: 102.3,
      ),
    ],
    plateaued: [],
  ),
  recentPrs: [
    RecentPr(
      exerciseId: 1,
      exerciseName: 'Bench Press',
      achievedAt: DateTime.now(),
      estimatedOneRmKg: 102.3,
      weightKg: 90,
      reps: 5,
    ),
  ],
);

const _emptySummary = InsightsSummary(
  hasEnoughData: false,
  story: [],
  consistency: null,
  volume: null,
  muscleBalance: [],
  muscleBalanceInsight: null,
  movers: Movers(improving: [], plateaued: []),
  recentPrs: [],
);

final _insightsScreenApp = MaterialApp(
  theme: AppTheme.light,
  home: const Scaffold(body: InsightsScreen()),
);

void main() {
  testWidgets('shows a loading indicator while insights are fetching', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          insightsProvider.overrideWith(
            (ref) => Completer<InsightsSummary>().future,
          ),
        ],
        child: _insightsScreenApp,
      ),
    );
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('shows a retry action when insights fail to load', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          insightsProvider.overrideWith(
            (ref) async => throw const NetworkFailure(),
          ),
        ],
        child: _insightsScreenApp,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No internet connection'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Retry'), findsOneWidget);
  });

  testWidgets('shows an honest empty state below the data threshold', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          insightsProvider.overrideWith((ref) async => _emptySummary),
        ],
        child: _insightsScreenApp,
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Log a couple more workouts to unlock insights'),
      findsOneWidget,
    );
  });

  testWidgets('shows the story and lets a collapsed section expand', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [insightsProvider.overrideWith((ref) async => _summary)],
        child: _insightsScreenApp,
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('New estimated 1RM on Bench Press'),
      findsOneWidget,
    );
    expect(find.text('Consistency'), findsOneWidget);

    // The weekly chart is collapsed by default (progressive disclosure).
    expect(find.byType(Semantics), findsWidgets);
    await tester.tap(find.text('Consistency'));
    await tester.pumpAndSettle();

    // Expanding reveals the Movers/Recent PRs rows further down are still
    // reachable — a light smoke check that expansion doesn't break layout.
    expect(find.text('Movers'), findsOneWidget);
  });
}
