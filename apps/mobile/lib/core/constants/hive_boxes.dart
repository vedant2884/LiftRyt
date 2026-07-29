/// Hive box name constants. One constant per box — never a string literal
/// at the call site, so a rename is a one-file change.
abstract final class HiveBoxes {
  /// Small key-value cache for "last known" API responses (e.g. the
  /// dashboard summary) that should still render while offline.
  static const String cache = 'cache';

  /// The in-progress workout session, if any — separate from [cache]
  /// deliberately: this is real user data that must never be evicted, not a
  /// disposable read-through cache. This box *is* the app's "auto save."
  static const String activeWorkout = 'active_workout';

  /// Device-level app preferences (theme mode) — deliberately its own box,
  /// not [cache]: these aren't tied to whoever is signed in, so they must
  /// survive `HiveService.clearUserScopedData()` on sign-out untouched.
  static const String settings = 'settings';
}
