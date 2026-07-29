import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/features/workout/presentation/providers/active_workout_providers.dart';
import 'package:mobile/features/workout/presentation/screens/active_workout_screen.dart';
import 'package:mobile/features/workout/presentation/screens/start_workout_screen.dart';

/// The Log tab's root: a workout in progress (including one just resumed
/// after an app restart — Hive already restored it by the time this
/// builds) goes straight to the logging screen; otherwise the start screen.
class LogTabScreen extends ConsumerWidget {
  const LogTabScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(activeWorkoutProvider);
    return session == null
        ? const StartWorkoutScreen()
        : const ActiveWorkoutScreen();
  }
}
