import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/utils/weight_units.dart';
import 'package:mobile/core/widgets/liftryt/liftryt_card.dart';
import 'package:mobile/features/auth/presentation/providers/auth_providers.dart';

class CurrentWeightCard extends ConsumerWidget {
  const CurrentWeightCard({
    required this.weightKg,
    required this.loggedAt,
    required this.onTap,
    super.key,
  });

  final double? weightKg;
  final DateTime? loggedAt;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final hasData = weightKg != null;
    final unit = ref.watch(unitPreferenceProvider);

    return LiftRytCard(
      onTap: onTap,
      child: Semantics(
        button: true,
        label: hasData
            ? 'Current weight: ${unit.format(weightKg!)}. Tap to view history.'
            : 'No weight logged yet. Tap to log one.',
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Current Weight',
                    style: textTheme.labelMedium?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    hasData ? unit.format(weightKg!) : 'Not logged yet',
                    style: textTheme.titleMedium,
                  ),
                  if (hasData) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      _relativeDate(loggedAt!),
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Icon(
              hasData ? Icons.chevron_right : Icons.add_circle_outline,
              color: hasData ? colors.textTertiary : colors.primary,
            ),
          ],
        ),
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
    if (days <= 0) return 'Logged today';
    if (days == 1) return 'Logged yesterday';
    return 'Logged $days days ago';
  }
}
