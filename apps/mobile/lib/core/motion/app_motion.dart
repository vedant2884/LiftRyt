import 'package:flutter/animation.dart';

/// Motion tokens — every animated widget in the app should build its
/// duration/curve from here instead of a literal, the same way
/// `AppSpacing`/`AppRadius` keep layout numbers out of call sites.
abstract final class AppMotion {
  /// Tap feedback, chip select, switch toggle — anything that resolves
  /// within a single gesture.
  static const Duration fast = Duration(milliseconds: 150);

  /// The default: state swaps, card entrance, section reveals.
  static const Duration normal = Duration(milliseconds: 250);

  /// Larger surfaces changing shape or position — bottom sheets, dialogs,
  /// hero-scale transitions.
  static const Duration slow = Duration(milliseconds: 400);

  /// PR/streak/success sequences. Bounded on purpose — "a couple of
  /// seconds," never an indulgent watch-it-play-out moment.
  static const Duration celebration = Duration(milliseconds: 900);

  /// Default enter / state-change easing — a gentle decelerate, not a
  /// bounce.
  static const Curve standard = Curves.easeOutCubic;

  /// Stronger deceleration reserved for primary CTAs and hero moments —
  /// used sparingly so it still reads as emphasis.
  static const Curve emphasized = Curves.easeOutQuint;

  /// The one spring-like curve in the system. Reserved for celebratory
  /// moments only (PR, streak milestone) — never routine UI, so it never
  /// reads as "gamey."
  static const Curve spring = Curves.easeOutBack;

  /// Exits and dismissals — accelerating out, mirrors [standard].
  static const Curve sharp = Curves.easeInCubic;
}
