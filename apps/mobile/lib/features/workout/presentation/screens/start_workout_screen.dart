import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/widgets/liftryt/liftryt_card.dart';
import 'package:mobile/features/workout/domain/entities/workout_summary.dart';
import 'package:mobile/features/workout/presentation/providers/active_workout_providers.dart';
import 'package:mobile/features/workout/presentation/providers/workout_history_providers.dart';
import 'package:mobile/features/workout/presentation/screens/workout_history_screen.dart';

/// The Log tab's landing screen whenever there's no session in progress.
/// Two paths to starting, ordered by expected frequency: quick-start chips
/// (one tap, prefilled from the last time you did that workout) for a
/// routine you've done before, a name field for something new. History is
/// one tap away via the AppBar, kept as its own screen on purpose — this
/// screen is about *starting*, browsing the past lives in
/// `WorkoutHistoryScreen`.
class StartWorkoutScreen extends ConsumerStatefulWidget {
  const StartWorkoutScreen({super.key});

  @override
  ConsumerState<StartWorkoutScreen> createState() => _StartWorkoutScreenState();
}

class _StartWorkoutScreenState extends ConsumerState<StartWorkoutScreen> {
  final _nameController = TextEditingController();
  bool _isStarting = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _start(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || _isStarting) return;
    setState(() => _isStarting = true);
    // No need to reset _isStarting on success — this screen is replaced by
    // ActiveWorkoutScreen the instant activeWorkoutProvider's state changes.
    await ref.read(activeWorkoutProvider.notifier).start(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    final recentAsync = ref.watch(recentWorkoutsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Log a Workout'),
        actions: [
          IconButton(
            onPressed: () => unawaited(
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const WorkoutHistoryScreen(),
                ),
              ),
            ),
            icon: const Icon(Icons.history),
            tooltip: 'Workout History',
          ),
        ],
      ),
      body: SafeArea(
        child: recentAsync.when(
          data: _buildContent,
          loading: () => const Center(child: CircularProgressIndicator()),
          // History is a nice-to-have here, not a blocker — starting a
          // fresh workout must always work even if the list can't load.
          error: (error, _) => _buildContent(const []),
        ),
      ),
    );
  }

  Widget _buildContent(List<WorkoutSummary> recent) {
    final quickStartNames = <String>[];
    for (final workout in recent) {
      if (quickStartNames.length == 5) break;
      if (!quickStartNames.contains(workout.name)) {
        quickStartNames.add(workout.name);
      }
    }

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Text(
          'Start a workout',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: AppSpacing.lg),
        if (quickStartNames.isNotEmpty) ...[
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final name in quickStartNames)
                _QuickStartChip(
                  name: name,
                  onTap: _isStarting ? null : () => _start(name),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _nameController,
                enabled: !_isStarting,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  hintText: 'Name a new workout',
                ),
                onSubmitted: _start,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            IconButton.filled(
              onPressed: _isStarting
                  ? null
                  : () => _start(_nameController.text),
              icon: _isStarting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.arrow_forward),
            ),
          ],
        ),
      ],
    );
  }
}

class _QuickStartChip extends StatelessWidget {
  const _QuickStartChip({required this.name, required this.onTap});

  final String name;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return LiftRytCard(onTap: onTap, child: Text(name));
  }
}
