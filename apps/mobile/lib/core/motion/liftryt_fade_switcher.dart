import 'package:flutter/material.dart';
import 'package:mobile/core/motion/app_motion.dart';
import 'package:mobile/core/motion/motion_context.dart';

/// The shared "swap this screen's loading/error/data state" transition —
/// replaces what used to be an `AnimatedSwitcher` + a hand-rolled
/// `reduceMotion` check, copy-pasted verbatim across four screens.
class LiftRytFadeSwitcher extends StatelessWidget {
  const LiftRytFadeSwitcher({
    required this.child,
    this.duration = AppMotion.normal,
    super.key,
  });

  final Widget child;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: context.motionDuration(duration),
      switchInCurve: AppMotion.standard,
      switchOutCurve: AppMotion.sharp,
      child: child,
    );
  }
}
