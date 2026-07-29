import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_radius.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/widgets/liftryt/liftryt_button.dart';
import 'package:mobile/features/workout/domain/entities/personal_record.dart';
import 'package:mobile/features/workout/domain/entities/workout_completion_result.dart';

/// The reward moment — Nielsen's "visibility of system status" applies to
/// good news too: a bare "Workout Saved" toast would undersell what just
/// happened. Every number here already existed (from `LiveSummaryBar` and
/// the sync response); this screen's only job is presenting them as an
/// accomplishment instead of a confirmation.
class WorkoutCompletionScreen extends StatelessWidget {
  const WorkoutCompletionScreen({required this.result, super.key});

  final WorkoutCompletionResult result;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;

    return PopScope(
      // Only "Done" dismisses this — a stray back-swipe shouldn't cut the
      // moment short before it's registered.
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              children: [
                const Spacer(),
                Text(
                  'Great Session 💪',
                  style: textTheme.headlineMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xl),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _StatBlock(value: '${result.totalSets}', label: 'Sets'),
                    _StatBlock(
                      value: '${result.totalExercises}',
                      label: 'Exercises',
                    ),
                    _StatBlock(
                      value: '${result.totalVolumeKg.toStringAsFixed(0)} kg',
                      label: 'Volume',
                    ),
                  ],
                ),
                if (result.volumeDeltaVsLastKg != null) ...[
                  const SizedBox(height: AppSpacing.lg),
                  _DeltaBadge(deltaKg: result.volumeDeltaVsLastKg!),
                ],
                for (final record in result.personalRecords)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: _PrBadge(record: record),
                  ),
                if (!result.isSynced) ...[
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    "Saved on this device — it'll upload once you're "
                    'back online.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
                const Spacer(),
                SizedBox(
                  height: 56,
                  child: LiftRytButton(
                    fullWidth: true,
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Done'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatBlock extends StatelessWidget {
  const _StatBlock({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      label: '$value $label',
      child: Column(
        children: [
          Text(value, style: textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.xs),
          Text(
            label,
            style: textTheme.bodySmall?.copyWith(color: colors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _DeltaBadge extends StatelessWidget {
  const _DeltaBadge({required this.deltaKg});

  final double deltaKg;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final isUp = deltaKg > 0;
    final isFlat = deltaKg == 0;
    final color = isUp ? colors.success : colors.textSecondary;
    final label = isFlat
        ? 'Same volume as last time'
        : '${isUp ? '+' : ''}${deltaKg.toStringAsFixed(0)} kg vs Last Time';

    return _Pill(
      color: color,
      icon: isFlat
          ? Icons.trending_flat
          : (isUp ? Icons.trending_up : Icons.trending_down),
      label: label,
      style: textTheme.labelLarge,
    );
  }
}

class _PrBadge extends StatelessWidget {
  const _PrBadge({required this.record});

  final PersonalRecord record;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;

    return _Pill(
      color: colors.warning,
      icon: Icons.emoji_events,
      label: 'New ${record.exerciseName} PR',
      style: textTheme.labelLarge,
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.color,
    required this.icon,
    required this.label,
    this.style,
  });

  final Color color;
  final IconData icon;
  final String label;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: AppSpacing.xs),
          Text(label, style: style?.copyWith(color: color)),
        ],
      ),
    );
  }
}
