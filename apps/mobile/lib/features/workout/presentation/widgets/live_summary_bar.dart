import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/features/workout/domain/entities/active_workout_session.dart';
import 'package:mobile/features/workout/presentation/providers/active_workout_providers.dart';

/// Sticky, informational only (no controls) — glanceable progress while
/// training, updating live with zero network latency since every value is
/// computed from local state. Sits at the *top* of the screen deliberately:
/// information belongs there, primary actions (adding sets, finishing)
/// belong in the thumb-reachable lower two-thirds.
class LiveSummaryBar extends ConsumerWidget {
  const LiveSummaryBar({required this.session, super.key});

  final ActiveWorkoutSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final elapsed =
        ref.watch(activeWorkoutElapsedProvider).value ?? Duration.zero;
    final colors = context.colors;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _Stat(label: 'Duration', value: _formatDuration(elapsed)),
            _Stat(label: 'Exercises', value: '${session.exerciseCount}'),
            _Stat(label: 'Sets', value: '${session.completedSetCount}'),
            _Stat(
              label: 'Volume',
              value: '${session.volumeKg.toStringAsFixed(0)} kg',
            ),
          ],
        ),
      ),
    );
  }

  String _formatDuration(Duration elapsed) => '${elapsed.inMinutes} min';
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      label: '$label: $value',
      child: Column(
        children: [
          Text(
            label,
            style: textTheme.labelSmall?.copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(value, style: textTheme.titleMedium),
        ],
      ),
    );
  }
}
