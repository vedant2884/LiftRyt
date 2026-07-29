import 'package:flutter/material.dart';
import 'package:hive_ce/hive.dart';
import 'package:mobile/core/constants/hive_boxes.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'theme_providers.g.dart';

const _themeModeKey = 'theme_mode';

/// The user's chosen theme — a device preference, not an account one (see
/// `docs/ARCHITECTURE.md`), so it lives in Hive rather than the backend and
/// survives sign-out. Defaults to `system`, matching the app's original
/// (pre-Profile-phase) behavior of never forcing a mode.
@Riverpod(keepAlive: true)
class AppThemeMode extends _$AppThemeMode {
  @override
  ThemeMode build() {
    final stored = _box.get(_themeModeKey) as String?;
    return switch (stored) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    await _box.put(_themeModeKey, mode.name);
  }

  Box<dynamic> get _box => Hive.box<dynamic>(HiveBoxes.settings);
}
