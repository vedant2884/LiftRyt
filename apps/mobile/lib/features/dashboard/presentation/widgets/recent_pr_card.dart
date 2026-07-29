import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/utils/weight_units.dart';
import 'package:mobile/core/widgets/liftryt/liftryt_card.dart';
import 'package:mobile/features/auth/presentation/providers/auth_providers.dart';
import 'package:mobile/features/dashboard/domain/entities/recent_pr.dart';

class RecentPrCard extends ConsumerWidget {
  const RecentPrCard({required this.pr, super.key});

  final RecentPr? pr;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final unit = ref.watch(unitPreferenceProvider);

    return LiftRytCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Recent Personal Record',
            style: textTheme.labelMedium?.copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.xs),
          if (pr == null)
            Text(
              'Your personal records will show up here once you log a workout',
              style: textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
            )
          else
            Text(
              '${pr!.exerciseName} · '
              '${unit.format(pr!.weightKg)} × ${pr!.reps}',
              style: textTheme.titleMedium,
            ),
        ],
      ),
    );
  }
}
