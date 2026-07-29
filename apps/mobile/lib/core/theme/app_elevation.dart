import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_colors.dart';

/// A deliberately narrow shadow tier. The app's everyday surfaces
/// (`LiftRytCard`, list content) stay flat with a border — see
/// `LiftRytCard`'s own doc comment — this exists only for overlay-class
/// surfaces that sit *above* the page: dialogs, bottom sheets, hero
/// banners, celebration cards. Reach for this rarely; reaching for it
/// often means something should have been a flat card instead.
abstract final class AppElevation {
  static List<BoxShadow> raised(AppColors colors) => [
    BoxShadow(
      color: colors.textPrimary.withValues(alpha: 0.06),
      blurRadius: 24,
      offset: const Offset(0, 8),
    ),
  ];
}
