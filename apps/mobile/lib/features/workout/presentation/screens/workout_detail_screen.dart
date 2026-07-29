import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:mobile/features/insights/presentation/providers/insights_providers.dart';
import 'package:mobile/features/workout/domain/entities/workout_detail.dart';
import 'package:mobile/features/workout/presentation/providers/active_workout_providers.dart';
import 'package:mobile/features/workout/presentation/providers/workout_history_providers.dart';
import 'package:mobile/features/workout/presentation/widgets/delete_workout_dialog.dart';

/// A read-only view of a past workout, with Edit (correct a mistake),
/// Duplicate (start a new session with the same exercises), and Delete —
/// also available via swipe on the history list itself; both entry points
/// share the same confirmation dialog and repository call.
class WorkoutDetailScreen extends ConsumerWidget {
  const WorkoutDetailScreen({required this.workoutId, super.key});

  final int workoutId;

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    WorkoutDetail detail,
  ) async {
    await ref
        .read(activeWorkoutProvider.notifier)
        .startFromDetail(detail, asNewWorkout: false);
    if (context.mounted) Navigator.of(context).pop();
  }

  Future<void> _duplicate(
    BuildContext context,
    WidgetRef ref,
    WorkoutDetail detail,
  ) async {
    await ref
        .read(activeWorkoutProvider.notifier)
        .startFromDetail(detail, asNewWorkout: true);
    if (context.mounted) Navigator.of(context).pop();
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    WorkoutDetail detail,
  ) async {
    final confirmed = await showDeleteWorkoutDialog(context);
    if (!confirmed) return;

    final result = await ref.read(workoutRepositoryProvider).delete(detail.id);
    switch (result) {
      case Ok():
        // Same three as the history list's swipe-delete — see that
        // screen's `_confirmDelete` for why: server-computed summaries
        // that a deleted workout affects, kept mounted across tab
        // switches by the app shell's IndexedStack.
        ref
          ..invalidate(recentWorkoutsProvider)
          ..invalidate(dashboardProvider)
          ..invalidate(insightsProvider);
        if (context.mounted) Navigator.of(context).pop();
      case Err(:final failure):
        if (context.mounted) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(
                  'Could not delete "${detail.name}" — ${failure.message}',
                ),
              ),
            );
        }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(workoutDetailProvider(workoutId));
    final colors = context.colors;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Workout'),
        actions: [
          detailAsync.maybeWhen(
            data: (detail) => PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'edit') {
                  unawaited(_edit(context, ref, detail));
                }
                if (value == 'duplicate') {
                  unawaited(_duplicate(context, ref, detail));
                }
                if (value == 'delete') {
                  unawaited(_delete(context, ref, detail));
                }
              },
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'edit', child: Text('Edit')),
                PopupMenuItem(value: 'duplicate', child: Text('Duplicate')),
                PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
            orElse: SizedBox.shrink,
          ),
        ],
      ),
      body: detailAsync.when(
        data: (detail) => _DetailBody(detail: detail),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Text(
            "Couldn't load this workout",
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
          ),
        ),
      ),
    );
  }
}

class _DetailBody extends StatelessWidget {
  const _DetailBody({required this.detail});

  final WorkoutDetail detail;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final notes = detail.notes;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Text(detail.name, style: textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.xs),
        Text(
          _formatDate(detail.startedAt),
          style: textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
        ),
        if (notes != null && notes.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Text(notes, style: textTheme.bodyMedium),
        ],
        const SizedBox(height: AppSpacing.lg),
        for (final exercise in detail.exercises) ...[
          Text(exercise.exerciseName, style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          for (final set in exercise.sets)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(
                'Set ${set.setNumber} · '
                '${set.weightKg.toStringAsFixed(1)} kg × ${set.reps}',
                style: textTheme.bodyMedium?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ),
          const SizedBox(height: AppSpacing.md),
        ],
      ],
    );
  }

  String _formatDate(DateTime date) => '${date.month}/${date.day}/${date.year}';
}
