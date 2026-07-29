import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/features/exercises/domain/entities/exercise.dart';
import 'package:mobile/features/exercises/domain/entities/exercise_options.dart';
import 'package:mobile/features/exercises/presentation/providers/exercise_providers.dart';
import 'package:mobile/features/exercises/presentation/screens/exercise_detail_screen.dart';
import 'package:mobile/features/exercises/presentation/widgets/create_exercise_sheet.dart';
import 'package:mobile/features/exercises/presentation/widgets/exercise_list_tile.dart';

/// The dedicated, unhurried home for browsing, filtering, favoriting, and
/// managing exercises — deliberately more thorough than the in-workout
/// picker. Phase 3 established the picker is used one-handed, mid-set,
/// fatigued; piling equipment/movement-type filters and custom-exercise
/// management onto it would fight that directly. This tab is where that
/// depth belongs instead.
class ExerciseLibraryScreen extends ConsumerStatefulWidget {
  const ExerciseLibraryScreen({super.key});

  @override
  ConsumerState<ExerciseLibraryScreen> createState() =>
      _ExerciseLibraryScreenState();
}

class _ExerciseLibraryScreenState extends ConsumerState<ExerciseLibraryScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  String? _muscle;
  String? _equipment;
  String? _movementType;
  bool _favoritesOnly = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openDetail(int exerciseId) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ExerciseDetailScreen(exerciseId: exerciseId),
      ),
    );
  }

  Future<void> _createExercise() async {
    await showModalBottomSheet<Exercise>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const CreateExerciseSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final resultsAsync = ref.watch(
      exerciseSearchProvider(
        query: _query.isEmpty ? null : _query,
        muscle: _muscle,
        equipment: _equipment,
        movementType: _movementType,
        favoritesOnly: _favoritesOnly,
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Exercises')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search exercises',
              ),
            ),
          ),
          _FilterRow(
            options: muscleGroups,
            selected: _muscle,
            onSelected: (value) => setState(() => _muscle = value),
          ),
          const SizedBox(height: AppSpacing.xs),
          _FilterRow(
            options: equipmentOptions,
            selected: _equipment,
            onSelected: (value) => setState(() => _equipment = value),
          ),
          const SizedBox(height: AppSpacing.xs),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Row(
              children: [
                Expanded(
                  child: _FilterRow(
                    options: movementTypes,
                    selected: _movementType,
                    onSelected: (value) =>
                        setState(() => _movementType = value),
                    padHorizontal: false,
                  ),
                ),
                FilterChip(
                  label: const Text('Favorites'),
                  avatar: const Icon(Icons.star, size: 18),
                  selected: _favoritesOnly,
                  onSelected: (selected) =>
                      setState(() => _favoritesOnly = selected),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          const Divider(height: 1),
          Expanded(
            child: resultsAsync.when(
              data: (exercises) => _ResultsList(
                exercises: exercises,
                onTap: (exercise) => _openDetail(exercise.id),
              ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Text(
                    "Couldn't load exercises — check your connection and "
                    'try again.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => unawaited(_createExercise()),
        tooltip: 'New exercise',
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _FilterRow extends StatelessWidget {
  const _FilterRow({
    required this.options,
    required this.selected,
    required this.onSelected,
    this.padHorizontal = true,
  });

  final List<String> options;
  final String? selected;
  final ValueChanged<String?> onSelected;
  final bool padHorizontal;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: padHorizontal
            ? const EdgeInsets.symmetric(horizontal: AppSpacing.lg)
            : EdgeInsets.zero,
        children: [
          for (final option in options)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: ChoiceChip(
                label: Text(option),
                selected: selected == option,
                onSelected: (isSelected) =>
                    onSelected(isSelected ? option : null),
              ),
            ),
        ],
      ),
    );
  }
}

class _ResultsList extends StatelessWidget {
  const _ResultsList({required this.exercises, required this.onTap});

  final List<Exercise> exercises;
  final ValueChanged<Exercise> onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    if (exercises.isEmpty) {
      return Center(
        child: Text(
          'No matching exercises',
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
        ),
      );
    }

    return ListView.builder(
      itemCount: exercises.length,
      itemBuilder: (context, index) {
        final exercise = exercises[index];
        return ExerciseListTile(
          exercise: exercise,
          onTap: () => onTap(exercise),
        );
      },
    );
  }
}
