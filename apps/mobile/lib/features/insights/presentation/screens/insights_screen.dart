import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/entities/insight_item.dart';
import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/motion/liftryt_fade_switcher.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_radius.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/utils/weight_units.dart';
import 'package:mobile/core/widgets/async_state_views.dart';
import 'package:mobile/core/widgets/insight_row.dart';
import 'package:mobile/core/widgets/liftryt/liftryt_card.dart';
import 'package:mobile/features/auth/presentation/providers/auth_providers.dart';
import 'package:mobile/features/exercises/presentation/screens/exercise_detail_screen.dart';
import 'package:mobile/features/insights/domain/entities/insights_summary.dart';
import 'package:mobile/features/insights/presentation/providers/insights_providers.dart';
import 'package:mobile/features/insights/presentation/widgets/collapsible_section.dart';
import 'package:mobile/features/insights/presentation/widgets/weekly_bar_chart.dart';

/// The analytics hub: a headline "story" (what improved, what deserves
/// attention) always visible, with every supporting chart tucked behind a
/// collapsed summary row — progressive disclosure, so the screen never
/// shows more than a glance's worth by default. Every row that names an
/// exercise is tappable straight into that exercise's Detail screen —
/// Insights → Exercise → Exercise Intelligence, one continuous path, not
/// three separate destinations.
class InsightsScreen extends ConsumerWidget {
  const InsightsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final insightsAsync = ref.watch(insightsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Insights')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => ref.refresh(insightsProvider.future),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              LiftRytFadeSwitcher(
                child: insightsAsync.when(
                  data: (summary) => summary.hasEnoughData
                      ? _InsightsBody(
                          key: const ValueKey('data'),
                          summary: summary,
                        )
                      : const _EmptyState(key: ValueKey('empty')),
                  loading: () => const LoadingView(key: ValueKey('loading')),
                  error: (error, _) => ErrorView(
                    key: const ValueKey('error'),
                    failure: error is Failure ? error : null,
                    fallbackMessage: "Couldn't load your insights",
                    onRetry: () => ref.invalidate(insightsProvider),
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

void _openExercise(BuildContext context, int exerciseId) {
  unawaited(
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ExerciseDetailScreen(exerciseId: exerciseId),
      ),
    ),
  );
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
            Icon(Icons.insights_outlined, size: 32, color: colors.textTertiary),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Log a couple more workouts to unlock insights',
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

class _InsightsBody extends StatelessWidget {
  const _InsightsBody({required this.summary, super.key});

  final InsightsSummary summary;

  @override
  Widget build(BuildContext context) {
    final consistency = summary.consistency;
    final volume = summary.volume;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _StoryCard(story: summary.story),
        const SizedBox(height: AppSpacing.lg),
        if (consistency != null) ...[
          _ConsistencySection(consistency: consistency),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (volume != null) ...[
          _VolumeSection(volume: volume),
          const SizedBox(height: AppSpacing.sm),
        ],
        _MuscleBalanceSection(
          entries: summary.muscleBalance,
          insight: summary.muscleBalanceInsight,
        ),
        const SizedBox(height: AppSpacing.sm),
        _MoversSection(movers: summary.movers),
        const SizedBox(height: AppSpacing.sm),
        _RecentPrsSection(prs: summary.recentPrs),
      ],
    );
  }
}

class _StoryCard extends StatelessWidget {
  const _StoryCard({required this.story});

  final List<InsightItem> story;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return LiftRytCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Your last 4 weeks', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          for (final item in story) InsightRow(item: item),
        ],
      ),
    );
  }
}

class _DeltaBadge extends StatelessWidget {
  const _DeltaBadge({required this.deltaPct});

  final double deltaPct;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isPositive = deltaPct >= 0;
    final color = isPositive ? colors.success : colors.textSecondary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        '${isPositive ? '+' : ''}${deltaPct.toStringAsFixed(0)}%',
        style:
            Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

class _ConsistencySection extends StatelessWidget {
  const _ConsistencySection({required this.consistency});

  final ConsistencySummary consistency;

  @override
  Widget build(BuildContext context) {
    final delta = consistency.deltaPct;
    final streak = consistency.currentStreakDays;

    return CollapsibleSection(
      title: 'Consistency',
      subtitle:
          '${consistency.last4WeeksSessions} sessions'
          '${streak > 0 ? ' · $streak-day streak' : ''}',
      trailing: delta == null ? null : _DeltaBadge(deltaPct: delta),
      child: WeeklyBarChart(
        weekStarts: [for (final p in consistency.weeklySessions) p.weekStart],
        values: [
          for (final p in consistency.weeklySessions) p.sessionCount.toDouble(),
        ],
        valueLabel: (v) => '${v.toInt()} ${v == 1 ? 'session' : 'sessions'}',
      ),
    );
  }
}

class _VolumeSection extends ConsumerWidget {
  const _VolumeSection({required this.volume});

  final VolumeSummary volume;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final delta = volume.deltaPct;
    final unit = ref.watch(unitPreferenceProvider);

    return CollapsibleSection(
      title: 'Training Volume',
      subtitle:
          '${unit.format(volume.last4WeeksVolumeKg, decimals: 0)} in the '
          'last 4 weeks',
      trailing: delta == null ? null : _DeltaBadge(deltaPct: delta),
      child: WeeklyBarChart(
        weekStarts: [for (final p in volume.weeklyVolumeKg) p.weekStart],
        values: [for (final p in volume.weeklyVolumeKg) p.volumeKg],
        valueLabel: (kg) => unit.format(kg, decimals: 0),
      ),
    );
  }
}

class _MuscleBalanceSection extends StatelessWidget {
  const _MuscleBalanceSection({required this.entries, required this.insight});

  final List<MuscleBalanceEntry> entries;
  final String? insight;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final trained = entries.where((e) => e.volumeKg > 0).toList();
    final maxShare = entries.isEmpty
        ? 0.0
        : entries.map((e) => e.sharePct).reduce((a, b) => a > b ? a : b);

    return CollapsibleSection(
      title: 'Muscle Balance',
      subtitle: trained.isEmpty
          ? 'No training logged in the last 4 weeks'
          : '${trained.first.muscle} trained most',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (insight != null) ...[
            Text(
              insight!,
              style: textTheme.bodySmall?.copyWith(color: colors.warning),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          for (final entry in entries)
            _MuscleBar(entry: entry, maxShare: maxShare),
        ],
      ),
    );
  }
}

class _MuscleBar extends StatelessWidget {
  const _MuscleBar({required this.entry, required this.maxShare});

  final MuscleBalanceEntry entry;
  final double maxShare;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final fraction = maxShare <= 0
        ? 0.0
        : (entry.sharePct / maxShare).clamp(0.0, 1.0);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 76,
            child: Text(entry.muscle, style: textTheme.bodySmall),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: LinearProgressIndicator(
                value: fraction,
                minHeight: 8,
                backgroundColor: colors.surfaceElevated,
                valueColor: AlwaysStoppedAnimation(colors.primary),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          SizedBox(
            width: 38,
            child: Text(
              '${entry.sharePct.toStringAsFixed(0)}%',
              style: textTheme.bodySmall,
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}

class _MoversSection extends ConsumerWidget {
  const _MoversSection({required this.movers});

  final Movers movers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final unit = ref.watch(unitPreferenceProvider);
    final total = movers.improving.length + movers.plateaued.length;

    return CollapsibleSection(
      title: 'Movers',
      subtitle: total == 0
          ? 'Not enough history yet'
          : '${movers.improving.length} improving · '
                '${movers.plateaued.length} plateaued',
      child: total == 0
          ? Text(
              "Keep training — you'll need a few more sessions per exercise "
              'before trends show up here.',
              style: textTheme.bodySmall?.copyWith(color: colors.textSecondary),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final mover in movers.improving)
                  _MoverRow(
                    name: mover.exerciseName,
                    detail:
                        '+${mover.changePct.toStringAsFixed(0)}% · '
                        '${unit.format(mover.currentOneRmKg, decimals: 0)} '
                        'e1RM',
                    color: colors.success,
                    onTap: () => _openExercise(context, mover.exerciseId),
                  ),
                for (final plateaued in movers.plateaued)
                  _MoverRow(
                    name: plateaued.exerciseName,
                    detail: 'Plateaued ${plateaued.weeksPlateaued} weeks',
                    color: colors.warning,
                    onTap: () => _openExercise(context, plateaued.exerciseId),
                  ),
              ],
            ),
    );
  }
}

class _MoverRow extends StatelessWidget {
  const _MoverRow({
    required this.name,
    required this.detail,
    required this.color,
    required this.onTap,
  });

  final String name;
  final String detail;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final radius = BorderRadius.circular(AppRadius.sm);

    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: textTheme.bodyMedium),
                    Text(
                      detail,
                      style: textTheme.bodySmall?.copyWith(
                        color: context.colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                size: 18,
                color: context.colors.textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentPrsSection extends ConsumerWidget {
  const _RecentPrsSection({required this.prs});

  final List<RecentPr> prs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final unit = ref.watch(unitPreferenceProvider);

    return CollapsibleSection(
      title: 'Recent PRs',
      subtitle: prs.isEmpty ? 'None yet' : '${prs.length} recent',
      child: prs.isEmpty
          ? Text(
              'Personal records will show up here as you train.',
              style: textTheme.bodySmall?.copyWith(color: colors.textSecondary),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final pr in prs)
                  _MoverRow(
                    name: pr.exerciseName,
                    detail:
                        '${unit.format(pr.estimatedOneRmKg, decimals: 0)} '
                        'e1RM · ${_formatDate(pr.achievedAt)}',
                    color: colors.success,
                    onTap: () => _openExercise(context, pr.exerciseId),
                  ),
              ],
            ),
    );
  }

  String _formatDate(DateTime date) => '${date.month}/${date.day}';
}
