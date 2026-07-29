import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/motion/liftryt_page_route.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_radius.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/widgets/liftryt/liftryt_button.dart';
import 'package:mobile/features/exercises/domain/entities/exercise.dart';
import 'package:mobile/features/workout/presentation/providers/active_workout_providers.dart';
import 'package:mobile/features/workout/presentation/providers/workout_history_providers.dart';
import 'package:mobile/features/workout/presentation/screens/exercise_picker_screen.dart';
import 'package:mobile/features/workout/presentation/screens/workout_completion_screen.dart';
import 'package:mobile/features/workout/presentation/widgets/exercise_log_card.dart';
import 'package:mobile/features/workout/presentation/widgets/live_summary_bar.dart';

/// Built for use *during* a set, one-handed: primary actions (add exercise,
/// finish) sit low on the screen, in the thumb-reachable zone; the live
/// summary is glanceable-only at the top, no controls to mis-tap while
/// fatigued.
class ActiveWorkoutScreen extends ConsumerWidget {
  const ActiveWorkoutScreen({super.key});

  Future<void> _openExercisePicker(BuildContext context, WidgetRef ref) async {
    final exercise = await Navigator.of(context).push<Exercise>(
      MaterialPageRoute<Exercise>(builder: (_) => const ExercisePickerScreen()),
    );
    if (exercise != null) {
      await ref
          .read(activeWorkoutProvider.notifier)
          .addExercise(exerciseId: exercise.id, exerciseName: exercise.name);
    }
  }

  Future<void> _confirmDiscard(BuildContext context, WidgetRef ref) async {
    // A confirm dialog, not the undo-snackbar pattern used for deleting a
    // past workout: re-logging a whole in-progress session by hand if this
    // is tapped by mistake is real, costly, physical effort to redo — the
    // asymmetry justifies asking first here specifically.
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Discard workout?'),
        content: const Text('Everything logged in this session will be lost.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(activeWorkoutProvider.notifier).discard();
    }
  }

  Future<void> _saveEdit(BuildContext context, WidgetRef ref) async {
    final saved = await ref
        .read(saveWorkoutEditControllerProvider.notifier)
        .save();
    if (context.mounted && saved) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _finish(BuildContext context, WidgetRef ref) async {
    final result = await ref
        .read(finishWorkoutControllerProvider.notifier)
        .finish();
    ref.invalidate(recentWorkoutsProvider);
    // A plain push, not pushReplacement: `state` is already null by now, so
    // popping this reveals `StartWorkoutScreen` underneath — there's no
    // stale in-progress screen left to replace.
    if (context.mounted) {
      await Navigator.of(context).push(
        liftRytPageRoute<void>(
          builder: (_) => WorkoutCompletionScreen(result: result),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(activeWorkoutProvider);
    if (session == null) return const SizedBox.shrink();

    final isEditing = session.serverId != null;
    final canFinish = session.completedSetCount > 0;
    final finishState = ref.watch(finishWorkoutControllerProvider);
    final editState = ref.watch(saveWorkoutEditControllerProvider);
    final isBusy = finishState.isLoading || editState.isLoading;

    return Scaffold(
      appBar: AppBar(
        title: Text(session.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.close),
            tooltip: 'Discard workout',
            onPressed: isBusy ? null : () => _confirmDiscard(context, ref),
          ),
        ],
      ),
      body: Column(
        children: [
          LiveSummaryBar(session: session),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
              children: [
                for (var i = 0; i < session.exercises.length; i++)
                  ExerciseLogCard(
                    exerciseIndex: i,
                    exercise: session.exercises[i],
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  child: _AddExerciseButton(
                    onTap: () => _openExercisePicker(context, ref),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: SizedBox(
            height: 56,
            child: LiftRytButton(
              fullWidth: true,
              loading: isBusy,
              onPressed: !isEditing && !canFinish
                  ? null
                  : () => isEditing
                        ? _saveEdit(context, ref)
                        : _finish(context, ref),
              child: Text(isEditing ? 'Save Changes' : 'Finish Workout'),
            ),
          ),
        ),
      ),
    );
  }
}

class _AddExerciseButton extends StatelessWidget {
  const _AddExerciseButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(AppRadius.md);

    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(color: colors.border),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add, color: colors.primary),
              const SizedBox(width: AppSpacing.xs),
              Text(
                'Add Exercise',
                style: Theme.of(
                  context,
                ).textTheme.labelLarge?.copyWith(color: colors.primary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
