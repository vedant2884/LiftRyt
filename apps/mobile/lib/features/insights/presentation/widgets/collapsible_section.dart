import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_radius.dart';
import 'package:mobile/core/theme/app_spacing.dart';

/// The shared "summary row that expands into detail" shell every Insights
/// section uses — collapsed by default. Progressive disclosure: the
/// summary line (plus an optional trailing badge) is the headline; the
/// chart or list only renders once the user asks for it, so the screen
/// never shows more than a glance's worth of information by default.
class CollapsibleSection extends StatelessWidget {
  const CollapsibleSection({
    required this.title,
    required this.subtitle,
    required this.child,
    this.trailing,
    super.key,
  });

  final String title;
  final String subtitle;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final radius = BorderRadius.circular(AppRadius.md);

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: radius,
        border: Border.all(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      // A Material ancestor is required between the decorated Container
      // and ExpansionTile's ListTile, or its ink splashes paint on (and
      // are hidden by) the Container's own background instead.
      child: Material(
        type: MaterialType.transparency,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            childrenPadding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.md,
            ),
            iconColor: colors.textSecondary,
            collapsedIconColor: colors.textSecondary,
            title: Text(title, style: textTheme.titleSmall),
            subtitle: Text(
              subtitle,
              style: textTheme.bodySmall?.copyWith(color: colors.textSecondary),
            ),
            trailing: trailing == null
                ? Icon(Icons.expand_more, color: colors.textSecondary)
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      trailing!,
                      const SizedBox(width: AppSpacing.xs),
                      Icon(Icons.expand_more, color: colors.textSecondary),
                    ],
                  ),
            children: [child],
          ),
        ),
      ),
    );
  }
}
