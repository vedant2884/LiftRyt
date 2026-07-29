import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_radius.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/utils/weight_units.dart';
import 'package:mobile/core/widgets/insight_row.dart';
import 'package:mobile/core/widgets/liftryt/liftryt_card.dart';
import 'package:mobile/core/widgets/progress_timeline_chart.dart';
import 'package:mobile/features/auth/presentation/providers/auth_providers.dart';
import 'package:mobile/features/exercises/domain/entities/exercise.dart';
import 'package:mobile/features/exercises/domain/entities/exercise_intelligence.dart';
import 'package:mobile/features/exercises/domain/entities/exercise_stats.dart';
import 'package:mobile/features/exercises/presentation/providers/exercise_providers.dart';
import 'package:mobile/features/exercises/presentation/widgets/create_exercise_sheet.dart';
import 'package:mobile/features/exercises/presentation/widgets/favorite_star_button.dart';
import 'package:mobile/features/workout/presentation/screens/workout_detail_screen.dart';

/// LiftRyt's signature screen: metadata, a favorite toggle, and — once the
/// exercise has been performed — Exercise Intelligence: typed insight
/// sentences, a progress timeline, lifetime averages, recent sessions, and
/// a personal note. Everything below "Your stats" is derived entirely
/// from real workout history computed server-side; nothing here is
/// invented. Custom exercises additionally get Edit and Remove; global
/// (admin-curated) ones are view-only.
class ExerciseDetailScreen extends ConsumerWidget {
  const ExerciseDetailScreen({required this.exerciseId, super.key});

  final int exerciseId;

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    Exercise exercise,
  ) async {
    final saved = await showModalBottomSheet<Exercise>(
      context: context,
      isScrollControlled: true,
      builder: (_) => CreateExerciseSheet(existing: exercise),
    );
    if (saved != null) {
      ref.invalidate(exerciseDetailProvider(exerciseId));
    }
  }

  Future<void> _archive(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove this exercise?'),
        content: const Text(
          "It'll disappear from search, but any past workouts that used it "
          'stay exactly as they are.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final result = await ref
        .read(archiveCustomExerciseUseCaseProvider)
        .call(exerciseId);
    result.when(
      ok: (_) {
        ref
          ..invalidate(exerciseSearchProvider)
          ..invalidate(recentExercisesProvider);
        if (context.mounted) Navigator.of(context).pop();
      },
      err: (_) {},
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(exerciseDetailProvider(exerciseId));
    final colors = context.colors;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Exercise'),
        actions: [
          detailAsync.maybeWhen(
            data: (detail) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                FavoriteStarButton(
                  exerciseId: exerciseId,
                  isFavorite: detail.exercise.isFavorite,
                ),
                if (detail.exercise.isCustom)
                  PopupMenuButton<String>(
                    onSelected: (value) {
                      if (value == 'edit') {
                        unawaited(_edit(context, ref, detail.exercise));
                      }
                      if (value == 'archive') {
                        unawaited(_archive(context, ref));
                      }
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(value: 'edit', child: Text('Edit')),
                      PopupMenuItem(value: 'archive', child: Text('Remove')),
                    ],
                  ),
              ],
            ),
            orElse: SizedBox.shrink,
          ),
        ],
      ),
      body: detailAsync.when(
        data: (detail) => _DetailBody(detail: detail),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Text(
            "Couldn't load this exercise",
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
          ),
        ),
      ),
    );
  }
}

class _DetailBody extends StatelessWidget {
  const _DetailBody({required this.detail});

  final ExerciseDetail detail;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final exercise = detail.exercise;
    final stats = detail.stats;
    final intelligence = detail.intelligence;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Text(exercise.name, style: textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            Chip(label: Text(exercise.primaryMuscle)),
            Chip(label: Text(exercise.equipment)),
            Chip(label: Text(exercise.movementType)),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        Text('Your stats', style: textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        LiftRytCard(child: _StatsBody(stats: stats)),
        if (intelligence != null && intelligence.insights.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          LiftRytCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final item in intelligence.insights)
                  InsightRow(item: item),
              ],
            ),
          ),
        ],
        if (intelligence != null) ...[
          const SizedBox(height: AppSpacing.lg),
          _ProgressTimelineSection(timeline: intelligence.progressTimeline),
          const SizedBox(height: AppSpacing.sm),
          _AveragesRow(intelligence: intelligence),
          const SizedBox(height: AppSpacing.sm),
          _SessionsList(timeline: intelligence.progressTimeline),
        ],
        const SizedBox(height: AppSpacing.lg),
        _NotesEditor(exerciseId: exercise.id, notes: detail.notes),
      ],
    );
  }
}

class _StatsBody extends ConsumerWidget {
  const _StatsBody({required this.stats});

  final ExerciseStats stats;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;

    if (stats.timesPerformed == 0) {
      return Text(
        "You haven't logged this exercise yet.",
        style: textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
      );
    }

    final best = stats.personalBest;
    final lastPerformedAt = stats.lastPerformedAt;
    final unit = ref.watch(unitPreferenceProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Performed ${stats.timesPerformed} '
          '${stats.timesPerformed == 1 ? 'time' : 'times'}',
          style: textTheme.bodyMedium,
        ),
        if (lastPerformedAt != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Last on ${_formatDate(lastPerformedAt)}',
            style: textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
          ),
        ],
        if (best != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Best: ${unit.format(best.weightKg)} × ${best.reps}',
            style: textTheme.bodyMedium,
          ),
        ],
      ],
    );
  }

  String _formatDate(DateTime date) => '${date.month}/${date.day}/${date.year}';
}

class _ProgressTimelineSection extends ConsumerStatefulWidget {
  const _ProgressTimelineSection({required this.timeline});

  final List<ProgressPoint> timeline;

  @override
  ConsumerState<_ProgressTimelineSection> createState() =>
      _ProgressTimelineSectionState();
}

class _ProgressTimelineSectionState
    extends ConsumerState<_ProgressTimelineSection> {
  bool _showVolume = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final points = widget.timeline;
    final unit = ref.watch(unitPreferenceProvider);

    return LiftRytCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Progress', style: textTheme.titleMedium),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Est. 1RM')),
                  ButtonSegment(value: true, label: Text('Volume')),
                ],
                selected: {_showVolume},
                showSelectedIcon: false,
                onSelectionChanged: (selection) =>
                    setState(() => _showVolume = selection.first),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (points.length < 2)
            Text(
              'Log a couple more sessions to see a trend.',
              style: textTheme.bodySmall?.copyWith(color: colors.textSecondary),
            )
          else
            ProgressTimelineChart(
              dates: [for (final p in points) p.performedAt],
              values: _showVolume
                  ? [
                      for (final p in points)
                        unit.displayValue(p.sessionVolumeKg),
                    ]
                  : [
                      for (final p in points)
                        unit.displayValue(p.estimatedOneRmKg),
                    ],
              valueLabel: _showVolume
                  ? (v) => '${v.toStringAsFixed(0)} ${unit.suffix}'
                  : (v) => '${v.toStringAsFixed(1)} ${unit.suffix} e1RM',
            ),
        ],
      ),
    );
  }
}

class _AveragesRow extends ConsumerWidget {
  const _AveragesRow({required this.intelligence});

  final ExerciseIntelligence intelligence;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unit = ref.watch(unitPreferenceProvider);

    return LiftRytCard(
      child: Row(
        children: [
          Expanded(
            child: _StatColumn(
              label: 'Avg Weight',
              value: unit.format(intelligence.averageWeightKg),
            ),
          ),
          Expanded(
            child: _StatColumn(
              label: 'Avg Reps',
              value: intelligence.averageReps.toStringAsFixed(1),
            ),
          ),
          Expanded(
            child: _StatColumn(
              label: 'Avg Sets',
              value: intelligence.averageSetsPerSession.toStringAsFixed(1),
            ),
          ),
          Expanded(
            child: _StatColumn(
              label: 'Freq / wk',
              value: intelligence.trainingFrequencyPerWeek.toStringAsFixed(1),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  const _StatColumn({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      children: [
        Text(
          label,
          style: textTheme.labelSmall?.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(value, style: textTheme.titleMedium),
      ],
    );
  }
}

class _SessionsList extends StatelessWidget {
  const _SessionsList({required this.timeline});

  final List<ProgressPoint> timeline;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final recent = timeline.reversed.take(10).toList();

    return LiftRytCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Last ${recent.length} Session${recent.length == 1 ? '' : 's'}',
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final point in recent) _SessionRow(point: point),
        ],
      ),
    );
  }
}

class _SessionRow extends ConsumerWidget {
  const _SessionRow({required this.point});

  final ProgressPoint point;

  Future<void> _openWorkout(BuildContext context) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WorkoutDetailScreen(workoutId: point.workoutId),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final radius = BorderRadius.circular(AppRadius.sm);
    final unit = ref.watch(unitPreferenceProvider);

    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: () => unawaited(_openWorkout(context)),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _formatDate(point.performedAt),
                      style: textTheme.bodyMedium,
                    ),
                    Text(
                      '${unit.format(point.bestWeightKg)} × '
                      '${point.bestReps} · '
                      '${unit.format(point.sessionVolumeKg, decimals: 0)} '
                      'volume',
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, size: 18, color: colors.textTertiary),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) => '${date.month}/${date.day}/${date.year}';
}

class _NotesEditor extends ConsumerStatefulWidget {
  const _NotesEditor({required this.exerciseId, required this.notes});

  final int exerciseId;
  final String? notes;

  @override
  ConsumerState<_NotesEditor> createState() => _NotesEditorState();
}

class _NotesEditorState extends ConsumerState<_NotesEditor> {
  late final TextEditingController _controller;
  String? _lastSaved;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.notes ?? '');
    _lastSaved = widget.notes;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final text = _controller.text.trim();
    final normalized = text.isEmpty ? null : text;
    if (normalized == _lastSaved) return;

    final saved = await ref
        .read(saveNotesControllerProvider.notifier)
        .save(widget.exerciseId, notes: normalized);
    if (saved) {
      _lastSaved = normalized;
    } else if (mounted) {
      _controller.text = _lastSaved ?? '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = context.colors;
    final controllerState = ref.watch(saveNotesControllerProvider);

    return LiftRytCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Notes', style: textTheme.titleMedium),
              if (controllerState.isLoading)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _controller,
            maxLines: null,
            minLines: 2,
            style: textTheme.bodyMedium,
            decoration: const InputDecoration(
              hintText: 'Form cues, training notes…',
              border: InputBorder.none,
              isDense: true,
              contentPadding: EdgeInsets.zero,
            ),
            onSubmitted: (_) => unawaited(_save()),
            onTapOutside: (_) {
              FocusManager.instance.primaryFocus?.unfocus();
              unawaited(_save());
            },
          ),
          if (controllerState.hasError)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(
                "Couldn't save — check your connection.",
                style: textTheme.bodySmall?.copyWith(color: colors.error),
              ),
            ),
        ],
      ),
    );
  }
}
