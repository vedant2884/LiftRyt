import 'package:flutter/material.dart';
import 'package:mobile/core/motion/app_motion.dart';
import 'package:mobile/core/motion/motion_context.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/widgets/liftryt/liftryt_button.dart';

/// The shared shape every empty page/section already converged on by
/// hand (icon + title/subtitle + optional action) — formalized so future
/// screens compose it instead of re-deriving the same padding/typography
/// choices. Ships icon-based for now; bespoke line-art illustrations are
/// a deliberate later addition per empty state, not part of this widget's
/// initial API.
class LiftRytEmptyState extends StatelessWidget {
  const LiftRytEmptyState({
    required this.title,
    this.icon,
    this.subtitle,
    this.action,
    this.compact = false,
    super.key,
  });

  final IconData? icon;
  final String title;
  final String? subtitle;

  /// Typically a [LiftRytButton].
  final Widget? action;

  /// Tighter spacing for use inline inside a `LiftRytCard`, as opposed to
  /// a standalone full-block empty state.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: compact
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 32, color: colors.textTertiary),
          const SizedBox(height: AppSpacing.md),
        ],
        Text(
          title,
          textAlign: compact ? TextAlign.start : TextAlign.center,
          style: textTheme.titleMedium,
        ),
        if (subtitle != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            subtitle!,
            textAlign: compact ? TextAlign.start : TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
          ),
        ],
        if (action != null) ...[
          const SizedBox(height: AppSpacing.md),
          action!,
        ],
      ],
    );

    final padded = compact
        ? content
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
            child: Center(child: content),
          );

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: context.motionDuration(AppMotion.normal),
      curve: AppMotion.standard,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.scale(scale: 0.97 + (0.03 * t), child: child),
      ),
      child: padded,
    );
  }
}
