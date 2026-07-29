import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_radius.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/features/workout/domain/entities/active_exercise.dart';
import 'package:mobile/features/workout/presentation/providers/active_workout_providers.dart';
import 'package:mobile/features/workout/presentation/widgets/set_row.dart';

class ExerciseLogCard extends ConsumerWidget {
  const ExerciseLogCard({
    required this.exerciseIndex,
    required this.exercise,
    super.key,
  });

  final int exerciseIndex;
  final ActiveExercise exercise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.sm,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    exercise.exerciseName,
                    style: textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close, color: colors.textTertiary),
                  tooltip: 'Remove exercise',
                  onPressed: () {
                    unawaited(
                      ref
                          .read(activeWorkoutProvider.notifier)
                          .removeExercise(exerciseIndex),
                    );
                  },
                ),
              ],
            ),
          ),
          for (var setIndex = 0; setIndex < exercise.sets.length; setIndex++)
            SetRow(
              exerciseIndex: exerciseIndex,
              setIndex: setIndex,
              set: exercise.sets[setIndex],
              setNumber: setIndex + 1,
            ),
          _AddSetRow(
            onTap: () => unawaited(
              ref.read(activeWorkoutProvider.notifier).addSet(exerciseIndex),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
      ),
    );
  }
}

class _AddSetRow extends StatelessWidget {
  const _AddSetRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              Icon(Icons.add, size: 18, color: colors.primary),
              const SizedBox(width: AppSpacing.xs),
              Text(
                'Add Set',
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
