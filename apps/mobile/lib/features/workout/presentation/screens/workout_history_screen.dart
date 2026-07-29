import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/core/motion/liftryt_page_route.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_radius.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/widgets/liftryt/liftryt_empty_state.dart';
import 'package:mobile/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:mobile/features/insights/presentation/providers/insights_providers.dart';
import 'package:mobile/features/workout/domain/entities/workout_summary.dart';
import 'package:mobile/features/workout/presentation/providers/active_workout_providers.dart';
import 'package:mobile/features/workout/presentation/providers/workout_history_providers.dart';
import 'package:mobile/features/workout/presentation/screens/workout_detail_screen.dart';
import 'package:mobile/features/workout/presentation/widgets/delete_workout_dialog.dart';
import 'package:mobile/features/workout/presentation/widgets/recent_workout_tile.dart';

/// Every previously logged workout, browse-only. This is deliberately the
/// *only* place workout history lives — the Log tab's landing screen
/// starts new workouts strictly from Training Plan templates now, never
/// from a past session, so "pick a template" and "browse history" are two
/// separate screens instead of one overloaded list. Tapping a tile opens
/// `WorkoutDetailScreen` (edit/duplicate/delete already live there); swipe
/// left here still deletes directly, unchanged from the old combined
/// screen's behavior.
class WorkoutHistoryScreen extends ConsumerStatefulWidget {
  const WorkoutHistoryScreen({super.key});

  @override
  ConsumerState<WorkoutHistoryScreen> createState() =>
      _WorkoutHistoryScreenState();
}

class _WorkoutHistoryScreenState extends ConsumerState<WorkoutHistoryScreen> {
  // Hides a deleted workout the instant its Dismissible finishes animating
  // away, synchronously with `onDismissed` — independent of when
  // `recentWorkoutsProvider`'s refetch actually completes, which avoids
  // "A dismissed Dismissible widget is still part of the tree" if the list
  // rebuilds with stale (pre-delete) data before the network call resolves.
  // Only ever added to on a *successful* delete — see `_confirmDelete`: a
  // failure returns `false` from `confirmDismiss`, so the tile is never
  // actually dismissed and there's nothing here to undo.
  final Set<int> _pendingDeleteIds = {};

  Future<void> _openWorkout(int workoutId) async {
    await Navigator.of(context).push(
      liftRytPageRoute<void>(
        builder: (_) => WorkoutDetailScreen(workoutId: workoutId),
      ),
    );
  }

  /// Used as `Dismissible.confirmDismiss` — shows the confirmation dialog,
  /// then (only if confirmed) performs the actual delete request, all
  /// before returning. Only returns `true` on a real, successful delete, so
  /// `Dismissible` only ever commits to its dismiss animation once the
  /// workout is actually gone server-side; on cancellation *or* failure it
  /// returns `false` and Flutter's own `Dismissible` snaps the tile back
  /// into place natively — no manual "undo the dismiss" bookkeeping needed.
  Future<bool> _confirmDelete(WorkoutSummary workout) async {
    final confirmed = await showDeleteWorkoutDialog(context);
    if (!confirmed) return false;

    final result = await ref.read(workoutRepositoryProvider).delete(workout.id);
    return result.when(
      ok: (_) {
        // The latter two are server-computed summaries that a deleted
        // workout affects (streaks, totals, volume, PRs) — invalidating is
        // enough to pick up fresh values next time either tab is viewed;
        // the app-shell's IndexedStack keeps them mounted across tab
        // switches, so without this they'd otherwise keep showing stale,
        // pre-delete numbers.
        ref
          ..invalidate(recentWorkoutsProvider)
          ..invalidate(dashboardProvider)
          ..invalidate(insightsProvider);
        return true;
      },
      err: (failure) {
        if (mounted) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(
                  'Could not delete "${workout.name}" — ${failure.message}',
                ),
              ),
            );
        }
        return false;
      },
    );
  }

  /// Only reached once [_confirmDelete] has resolved `true` and the
  /// `Dismissible` has finished animating away — the delete request has
  /// already succeeded by this point, so this just hides the tile locally,
  /// synchronously, matching the widget's own contract of updating the
  /// backing data immediately in `onDismissed`.
  void _handleDismissed(WorkoutSummary workout) {
    setState(() => _pendingDeleteIds.add(workout.id));
  }

  @override
  Widget build(BuildContext context) {
    final recentAsync = ref.watch(recentWorkoutsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Workout History')),
      body: recentAsync.when(
        data: _buildContent,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Text(
            "Couldn't load workout history",
            style:
                Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(
                  color: context.colors.textSecondary,
                ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(List<WorkoutSummary> allRecent) {
    final recent = allRecent
        .where((w) => !_pendingDeleteIds.contains(w.id))
        .toList();

    if (recent.isEmpty) {
      return const LiftRytEmptyState(
        icon: Icons.history,
        title: 'No workouts logged yet',
        subtitle: 'Sessions you complete will show up here.',
      );
    }

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        for (final workout in recent) ...[
          Dismissible(
            key: ValueKey(workout.id),
            direction: DismissDirection.endToStart,
            confirmDismiss: (_) => _confirmDelete(workout),
            onDismissed: (_) => _handleDismissed(workout),
            background: const _DeleteBackground(),
            child: RecentWorkoutTile(
              workout: workout,
              onTap: () => _openWorkout(workout.id),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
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
