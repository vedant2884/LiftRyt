import 'package:flutter/material.dart';
import 'package:mobile/core/entities/insight_item.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_spacing.dart';

/// A single analytics narrative line: a status dot + message. Shared by
/// the Insights tab's "story" and Exercise Detail's intelligence strip —
/// both are the same kind of content (a plain claim backed by a real
/// number), so they render identically rather than each inventing their
/// own treatment.
class InsightRow extends StatelessWidget {
  const InsightRow({required this.item, super.key});

  final InsightItem item;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final dotColor = switch (item.type) {
      'positive' => colors.success,
      'warning' => colors.warning,
      _ => colors.textTertiary,
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.only(top: 6),
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(item.message, style: textTheme.bodyMedium)),
        ],
      ),
    );
  }
}
