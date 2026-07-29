import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/features/exercises/domain/entities/exercise.dart';
import 'package:mobile/features/exercises/domain/entities/exercise_options.dart';
import 'package:mobile/features/exercises/presentation/providers/exercise_providers.dart';
import 'package:mobile/features/exercises/presentation/widgets/create_exercise_sheet.dart';

/// Search-as-you-type against an already-cached list (see
/// `ExerciseRepositoryImpl`) — results appear with no network latency, and
/// the picker works offline once the list has been fetched once.
///
/// Deliberately simpler than the Library tab: only search + muscle chips +
/// a "Recent" shortcut row, no equipment/movement-type filters. This
/// screen is reached mid-set, one-handed, possibly fatigued — the extra
/// filter axes belong in the unhurried Library tab instead. See
/// ARCHITECTURE.md's Phase 4 section.
class ExercisePickerScreen extends ConsumerStatefulWidget {
  const ExercisePickerScreen({super.key});

  @override
  ConsumerState<ExercisePickerScreen> createState() =>
      _ExercisePickerScreenState();
}

class _ExercisePickerScreenState extends ConsumerState<ExercisePickerScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  String? _muscle;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _createAndSelect() async {
    final created = await showModalBottomSheet<Exercise>(
      context: context,
      isScrollControlled: true,
      builder: (_) => CreateExerciseSheet(
        initialName: _query.isEmpty ? null : _query,
      ),
    );
    if (created != null && mounted) {
      Navigator.of(context).pop(created);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final showRecent = _query.isEmpty && _muscle == null;
    final resultsAsync = ref.watch(
      exerciseSearchProvider(
        query: _query.isEmpty ? null : _query,
        muscle: _muscle,
      ),
    );
    final recentAsync = ref.watch(recentExercisesProvider());

    return Scaffold(
      appBar: AppBar(
        title: const Text('Add Exercise'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(112),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  0,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: TextField(
                  controller: _searchController,
                  autofocus: true,
                  onChanged: (value) => setState(() => _query = value),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Search exercises',
                  ),
                ),
              ),
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  children: [
                    for (final muscle in muscleGroups)
                      Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.sm),
                        child: ChoiceChip(
                          label: Text(muscle),
                          selected: _muscle == muscle,
                          onSelected: (selected) {
                            setState(() => _muscle = selected ? muscle : null);
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      body: resultsAsync.when(
        data: (exercises) => _ExerciseList(
          exercises: exercises,
          recent: showRecent
              ? recentAsync.maybeWhen(
                  data: (value) => value,
                  orElse: () => const [],
                )
              : const [],
          searchQuery: _query,
          onCreateCustom: () => unawaited(_createAndSelect()),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Text(
              "Couldn't load exercises — check your connection and try again.",
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
            ),
          ),
        ),
      ),
    );
  }
}

class _ExerciseList extends StatelessWidget {
  const _ExerciseList({
    required this.exercises,
    required this.recent,
    required this.searchQuery,
    required this.onCreateCustom,
  });

  final List<Exercise> exercises;
  final List<Exercise> recent;
  final String searchQuery;
  final VoidCallback onCreateCustom;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      children: [
        if (recent.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.xs,
            ),
            child: Text('Recent', style: textTheme.labelLarge),
          ),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              children: [
                for (final exercise in recent)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.sm),
                    child: ActionChip(
                      label: Text(exercise.name),
                      onPressed: () => Navigator.of(context).pop(exercise),
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: AppSpacing.lg),
        ],
        if (exercises.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
            child: Center(
              child: Text(
                'No matching exercises',
                style: textTheme.bodyMedium?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ),
          )
        else
          for (final exercise in exercises)
            ListTile(
              title: Text(exercise.name),
              subtitle: Text(
                '${exercise.primaryMuscle} · ${exercise.equipment}',
              ),
              onTap: () => Navigator.of(context).pop(exercise),
            ),
        ListTile(
          leading: const Icon(Icons.add),
          title: Text(
            searchQuery.isEmpty
                ? 'Create a custom exercise'
                : 'Create "$searchQuery" as a custom exercise',
          ),
          onTap: onCreateCustom,
        ),
      ],
    );
  }
}
