import 'package:flutter/material.dart';
import 'package:mobile/core/motion/app_motion.dart';
import 'package:mobile/core/motion/motion_context.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_radius.dart';
import 'package:mobile/core/theme/app_spacing.dart';

/// The shared card shell every list-of-facts screen (Dashboard, workout
/// history, ...) uses — one consistent border/radius/padding so a screen
/// reads as one system (Gestalt: common region) rather than a pile of
/// differently-styled widgets. Flat + bordered by design, not elevated —
/// see `AppElevation`'s doc comment for why shadows are reserved for
/// overlay surfaces instead of everyday cards like this one.
///
/// When [onTap] is set, the card scales down slightly on press — the
/// app's global `splashFactory` is `NoSplash`, so this is the only press
/// feedback a tappable card gets.
class LiftRytCard extends StatefulWidget {
  const LiftRytCard({required this.child, this.onTap, super.key});

  final Widget child;
  final VoidCallback? onTap;

  @override
  State<LiftRytCard> createState() => _LiftRytCardState();
}

class _LiftRytCardState extends State<LiftRytCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(AppRadius.md);

    final content = Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: radius,
        border: Border.all(color: colors.border),
      ),
      child: widget.child,
    );

    if (widget.onTap == null) return content;

    return AnimatedScale(
      scale: _pressed ? 0.98 : 1,
      duration: context.motionDuration(AppMotion.fast),
      curve: AppMotion.standard,
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: widget.onTap,
          onHighlightChanged: (pressed) => setState(() => _pressed = pressed),
          child: content,
        ),
      ),
    );
  }
}
