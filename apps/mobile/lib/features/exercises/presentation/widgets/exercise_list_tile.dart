import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_radius.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/features/exercises/domain/entities/exercise.dart';
import 'package:mobile/features/exercises/presentation/widgets/favorite_star_button.dart';

/// Shared between the in-workout picker and the Library tab — one row
/// design for "an exercise in a list," so the two surfaces read as the
/// same system rather than two different visual languages for the same
/// data.
class ExerciseListTile extends StatelessWidget {
  const ExerciseListTile({
    required this.exercise,
    required this.onTap,
    this.showFavorite = true,
    super.key,
  });

  final Exercise exercise;
  final VoidCallback onTap;
  final bool showFavorite;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;

    return ListTile(
      title: Row(
        children: [
          Flexible(
            child: Text(exercise.name, overflow: TextOverflow.ellipsis),
          ),
          if (exercise.isCustom) ...[
            const SizedBox(width: AppSpacing.xs),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Text(
                'Yours',
                style: textTheme.labelSmall?.copyWith(color: colors.primary),
              ),
            ),
          ],
        ],
      ),
      subtitle: Text('${exercise.primaryMuscle} · ${exercise.equipment}'),
      trailing: showFavorite
          ? FavoriteStarButton(
              exerciseId: exercise.id,
              isFavorite: exercise.isFavorite,
            )
          : null,
      onTap: onTap,
    );
  }
}
