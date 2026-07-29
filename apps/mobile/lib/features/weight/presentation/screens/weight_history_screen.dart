import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/motion/liftryt_fade_switcher.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_radius.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/utils/weight_units.dart';
import 'package:mobile/core/widgets/async_state_views.dart';
import 'package:mobile/core/widgets/liftryt/liftryt_card.dart';
import 'package:mobile/core/widgets/progress_timeline_chart.dart';
import 'package:mobile/features/auth/presentation/providers/auth_providers.dart';
import 'package:mobile/features/weight/domain/entities/weight_entry.dart';
import 'package:mobile/features/weight/domain/entities/weight_summary.dart';
import 'package:mobile/features/weight/presentation/providers/weight_providers.dart';
import 'package:mobile/features/weight/presentation/widgets/log_weight_sheet.dart';
import 'package:mobile/features/weight/presentation/widgets/set_goal_sheet.dart';

/// The full Weight Tracking surface: current status, a smoothed trend
/// chart with an optional goal line, and the editable history the
/// Dashboard's quick "log weight" action feeds into. Reached by tapping
/// the Dashboard's Current Weight card — that card's tap target now leads
/// here (drill into detail) rather than opening the log sheet a second
/// time, since Quick Actions already covers the fast-logging path.
class WeightHistoryScreen extends ConsumerStatefulWidget {
  const WeightHistoryScreen({super.key});

  @override
  ConsumerState<WeightHistoryScreen> createState() =>
      _WeightHistoryScreenState();
}

class _WeightHistoryScreenState extends ConsumerState<WeightHistoryScreen> {
  final _pendingDeleteIds = <int>{};
  final _pendingDeleteTimers = <int, Timer>{};

  @override
  void dispose() {
    for (final timer in _pendingDeleteTimers.values) {
      timer.cancel();
    }
    super.dispose();
  }

  Future<void> _openLogSheet({WeightEntry? existing}) async {
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => LogWeightSheet(existing: existing),
    );
  }

  Future<void> _openGoalSheet(double? currentGoalKg) async {
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SetGoalSheet(currentGoalKg: currentGoalKg),
    );
  }

  void _handleSwipeDelete(WeightEntry entry) {
    setState(() => _pendingDeleteIds.add(entry.id));

    _pendingDeleteTimers[entry.id] = Timer(
      const Duration(seconds: 4),
      () async {
        _pendingDeleteTimers.remove(entry.id);
        await ref
            .read(deleteWeightEntryControllerProvider.notifier)
            .delete(entry.id);
      },
    );

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Weight entry deleted'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              _pendingDeleteTimers.remove(entry.id)?.cancel();
              if (mounted) {
                setState(() => _pendingDeleteIds.remove(entry.id));
              }
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final summaryAsync = ref.watch(weightSummaryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Weight'),
        actions: [
          IconButton(
            icon: const Icon(Icons.flag_outlined),
            tooltip: 'Set goal weight',
            onPressed: () =>
                unawaited(_openGoalSheet(summaryAsync.value?.goalWeightKg)),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => unawaited(_openLogSheet()),
        tooltip: 'Log weight',
        child: const Icon(Icons.add),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => ref.refresh(weightSummaryProvider.future),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              LiftRytFadeSwitcher(
                child: summaryAsync.when(
                  data: (summary) => summary.entries.isEmpty
                      ? const _EmptyState(key: ValueKey('empty'))
                      : _HistoryBody(
                          key: const ValueKey('data'),
                          summary: summary,
                          pendingDeleteIds: _pendingDeleteIds,
                          onEdit: (entry) =>
                              unawaited(_openLogSheet(existing: entry)),
                          onDelete: _handleSwipeDelete,
                        ),
                  loading: () => const LoadingView(key: ValueKey('loading')),
                  error: (error, _) => ErrorView(
                    key: const ValueKey('error'),
                    failure: error is Failure ? error : null,
                    fallbackMessage: "Couldn't load your weight history",
                    onRetry: () => ref.invalidate(weightSummaryProvider),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
      child: Center(
        child: Column(
          children: [
            Icon(
              Icons.monitor_weight_outlined,
              size: 32,
              color: colors.textTertiary,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'No weight logged yet — tap + to add your first reading',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryBody extends StatelessWidget {
  const _HistoryBody({
    required this.summary,
    required this.pendingDeleteIds,
    required this.onEdit,
    required this.onDelete,
    super.key,
  });

  final WeightSummary summary;
  final Set<int> pendingDeleteIds;
  final ValueChanged<WeightEntry> onEdit;
  final ValueChanged<WeightEntry> onDelete;

  @override
  Widget build(BuildContext context) {
    final visibleEntries = [
      for (final entry in summary.entries)
        if (!pendingDeleteIds.contains(entry.id)) entry,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _HeaderStats(summary: summary),
        if (summary.trend.length >= 2) ...[
          const SizedBox(height: AppSpacing.lg),
          _TrendSection(summary: summary),
        ],
        const SizedBox(height: AppSpacing.xl),
        Text('History', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        for (final entry in visibleEntries) ...[
          Dismissible(
            key: ValueKey(entry.id),
            direction: DismissDirection.endToStart,
            onDismissed: (_) => onDelete(entry),
            background: const _DeleteBackground(),
            child: _WeightEntryTile(
              entry: entry,
              onTap: () => onEdit(entry),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}

class _HeaderStats extends ConsumerWidget {
  const _HeaderStats({required this.summary});

  final WeightSummary summary;

  /// Whether the latest change moved toward the goal, `null` when there's
  /// not enough information to say (no goal set, or the goal happens to
  /// equal the starting weight). Deliberately never colored as "bad" —
  /// only "on track" (success) or neutral — a single reading moving the
  /// wrong way isn't a failure worth flagging in red on a body-weight
  /// screen.
  bool? get _isOnTrack {
    final change = summary.changeKg;
    final goal = summary.goalWeightKg;
    final starting = summary.startingWeightKg;
    if (change == null || goal == null || starting == null) return null;
    final goalDirection = goal - starting;
    if (goalDirection == 0) return null;
    return (change > 0) == (goalDirection > 0);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final unit = ref.watch(unitPreferenceProvider);
    final current = summary.currentWeightKg;
    final change = summary.changeKg;
    final remaining = summary.remainingToGoalKg;
    final onTrack = _isOnTrack;

    return LiftRytCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Current Weight',
            style: textTheme.labelMedium?.copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                current == null ? '—' : unit.format(current),
                style: textTheme.headlineMedium,
              ),
              if (change != null) ...[
                const SizedBox(width: AppSpacing.sm),
                Text(
                  '${change > 0 ? '+' : ''}${unit.format(change)}',
                  style: textTheme.bodyMedium?.copyWith(
                    color: onTrack == true
                        ? colors.success
                        : colors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
          if (remaining != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              remaining.abs() < 0.1
                  ? 'Goal reached'
                  : '${unit.format(remaining.abs())} to goal',
              style: textTheme.bodySmall?.copyWith(
                color: remaining.abs() < 0.1
                    ? colors.success
                    : colors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TrendSection extends ConsumerWidget {
  const _TrendSection({required this.summary});

  final WeightSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unit = ref.watch(unitPreferenceProvider);

    return LiftRytCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Trend', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: AppSpacing.md),
          ProgressTimelineChart(
            dates: [for (final point in summary.trend) point.date],
            values: [
              for (final point in summary.trend)
                unit.displayValue(point.weightKg),
            ],
            valueLabel: (value) => '${value.toStringAsFixed(1)} ${unit.suffix}',
            goalValue: summary.goalWeightKg == null
                ? null
                : unit.displayValue(summary.goalWeightKg!),
          ),
        ],
      ),
    );
  }
}

class _WeightEntryTile extends ConsumerWidget {
  const _WeightEntryTile({required this.entry, required this.onTap});

  final WeightEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final unit = ref.watch(unitPreferenceProvider);

    return LiftRytCard(
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Text(
              unit.format(entry.weightKg),
              style: textTheme.titleMedium,
            ),
          ),
          Text(
            _relativeDate(entry.loggedAt),
            style: textTheme.bodySmall?.copyWith(color: colors.textSecondary),
          ),
        ],
      ),
    );
  }

  String _relativeDate(DateTime date) {
    final now = DateTime.now();
    final days = DateTime(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime(date.year, date.month, date.day)).inDays;
    if (days <= 0) return 'Today';
    if (days == 1) return 'Yesterday';
    if (days < 7) return '$days days ago';
    return '${date.month}/${date.day}/${date.year}';
  }
}

class _DeleteBackground extends StatelessWidget {
  const _DeleteBackground();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.error.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Icon(Icons.delete_outline, color: colors.error),
    );
  }
}
