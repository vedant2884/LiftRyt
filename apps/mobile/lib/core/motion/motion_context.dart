import 'package:flutter/widgets.dart';

/// The single place every animated widget checks the OS "reduce motion"
/// accessibility setting — so a future widget can't forget to respect it
/// the way the app's four pre-existing `AnimatedSwitcher` call sites each
/// had to remember to check `MediaQuery.disableAnimations` by hand.
extension MotionContext on BuildContext {
  bool get reduceMotion => MediaQuery.of(this).disableAnimations;

  /// [token] collapsed to zero when the user has reduce-motion on —
  /// content still changes instantly, nothing is ever stuck mid-animation
  /// or missing.
  Duration motionDuration(Duration token) =>
      reduceMotion ? Duration.zero : token;
}
