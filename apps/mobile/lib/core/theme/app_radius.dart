/// Corner-radius scale. The app favors flat surfaces with subtle borders
/// over heavy elevation, so radii stay small and consistent rather than
/// the oversized "rounded card" look.
abstract final class AppRadius {
  static const double sm = 6;
  static const double md = 8;
  static const double lg = 12;
  static const double full = 999;
}
