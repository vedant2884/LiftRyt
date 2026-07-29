import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/weight/domain/entities/weight_entry.dart';
import 'package:mobile/features/weight/domain/entities/weight_summary.dart';
import 'package:mobile/features/weight/presentation/providers/weight_providers.dart';
import 'package:mobile/features/weight/presentation/screens/weight_history_screen.dart';

final _summary = WeightSummary(
  entries: [
    WeightEntry(id: 2, weightKg: 81.5, loggedAt: DateTime.now()),
    WeightEntry(
      id: 1,
      weightKg: 83,
      loggedAt: DateTime.now().subtract(const Duration(days: 10)),
    ),
  ],
  trend: [
    WeightTrendPoint(
      date: DateTime.now().subtract(const Duration(days: 10)),
      weightKg: 83,
    ),
    WeightTrendPoint(date: DateTime.now(), weightKg: 81.5),
  ],
  currentWeightKg: 81.5,
  startingWeightKg: 83,
  changeKg: -1.5,
  goalWeightKg: 78,
  remainingToGoalKg: 3.5,
);

const _emptySummary = WeightSummary(
  entries: [],
  trend: [],
  currentWeightKg: null,
  startingWeightKg: null,
  changeKg: null,
  goalWeightKg: null,
  remainingToGoalKg: null,
);

final _weightScreenApp = MaterialApp(
  theme: AppTheme.light,
  home: const Scaffold(body: WeightHistoryScreen()),
);

void main() {
  testWidgets('shows a loading indicator while the summary is fetching', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          weightSummaryProvider.overrideWith(
            (ref) => Completer<WeightSummary>().future,
          ),
        ],
        child: _weightScreenApp,
      ),
    );
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('shows a retry action when the summary fails to load', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          weightSummaryProvider.overrideWith(
            (ref) async => throw const NetworkFailure(),
          ),
        ],
        child: _weightScreenApp,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No internet connection'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Retry'), findsOneWidget);
  });

  testWidgets('shows an empty state before anything has been logged', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          weightSummaryProvider.overrideWith((ref) async => _emptySummary),
        ],
        child: _weightScreenApp,
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('No weight logged yet — tap + to add your first reading'),
      findsOneWidget,
    );
  });

  testWidgets('shows current weight, goal progress, and history entries', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          weightSummaryProvider.overrideWith((ref) async => _summary),
        ],
        child: _weightScreenApp,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('81.5 kg'), findsWidgets);
    expect(find.text('3.5 kg to goal'), findsOneWidget);
    expect(find.text('83.0 kg'), findsOneWidget);
  });

  testWidgets('swiping an entry offers Undo before deleting it', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          weightSummaryProvider.overrideWith((ref) async => _summary),
        ],
        child: _weightScreenApp,
      ),
    );
    await tester.pumpAndSettle();

    await tester.drag(find.text('83.0 kg'), const Offset(-500, 0));
    await tester.pumpAndSettle();

    expect(find.text('83.0 kg'), findsNothing);
    expect(find.text('Weight entry deleted'), findsOneWidget);
    expect(find.widgetWithText(SnackBarAction, 'Undo'), findsOneWidget);
  });
}
