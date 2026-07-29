import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile/core/motion/app_motion.dart';
import 'package:mobile/core/motion/motion_context.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/widgets/liftryt/weight_plate_painter.dart';

/// The premium loading state for workout-related screens — a rotating
/// weight plate at constant angular velocity (never speeding up or
/// slowing down, per the design brief) instead of a generic
/// `CircularProgressIndicator`. Deliberately scoped to workout-domain
/// screens only (Today's Training, Workout Templates, starting a
/// workout, syncing, Dashboard refresh) — most of the app still uses the
/// plain spinner, on purpose.
class LiftRytLoadingIndicator extends StatefulWidget {
  const LiftRytLoadingIndicator({
    this.size = 48,
    this.label,
    this.fadeIn = true,
    super.key,
  });

  final double size;
  final String? label;
  final bool fadeIn;

  @override
  State<LiftRytLoadingIndicator> createState() =>
      _LiftRytLoadingIndicatorState();
}

class _LiftRytLoadingIndicatorState extends State<LiftRytLoadingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // `context.reduceMotion` reads `MediaQuery`, which can only be looked
    // up once this widget is attached to the tree — `initState` is too
    // early for that lookup.
    if (!_started && !context.reduceMotion) {
      _started = true;
      unawaited(_controller.repeat());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final plate = RepaintBoundary(
      child: context.reduceMotion
          ? CustomPaint(
              size: Size.square(widget.size),
              painter: WeightPlatePainter(isDark: isDark),
            )
          : RotationTransition(
              turns: _controller,
              child: CustomPaint(
                size: Size.square(widget.size),
                painter: WeightPlatePainter(isDark: isDark),
              ),
            ),
    );

    final content = widget.label == null
        ? plate
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              plate,
              const SizedBox(height: AppSpacing.sm),
              Text(
                widget.label!,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          );

    if (!widget.fadeIn) return content;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: context.motionDuration(AppMotion.normal),
      curve: AppMotion.standard,
      builder: (context, opacity, child) =>
          Opacity(opacity: opacity, child: child),
      child: content,
    );
  }
}
