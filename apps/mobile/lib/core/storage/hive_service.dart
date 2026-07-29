import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:mobile/core/constants/hive_boxes.dart';

/// Initializes local storage before the app starts. Feature phases register
/// their `@HiveType` adapters and open their typed boxes here; `cache` is a
/// plain dynamic box (no adapter) for API responses stored as raw JSON maps.
abstract final class HiveService {
  static Future<void> init() async {
    await Hive.initFlutter();
    await Hive.openBox<dynamic>(HiveBoxes.cache);
    await Hive.openBox<dynamic>(HiveBoxes.activeWorkout);
    await Hive.openBox<dynamic>(HiveBoxes.settings);
  }

  /// Called on sign-out: both boxes hold data scoped to whoever was signed
  /// in (API response caches, and any in-progress workout session) — on a
  /// shared device, leaving them populated would let the next account to
  /// sign in see the previous account's cached exercises/favorites, or
  /// even resume their unfinished workout. Account-agnostic app config, if
  /// any is ever added, would need its own box to survive this.
  static Future<void> clearUserScopedData() async {
    await Hive.box<dynamic>(HiveBoxes.cache).clear();
    await Hive.box<dynamic>(HiveBoxes.activeWorkout).clear();
  }
}
