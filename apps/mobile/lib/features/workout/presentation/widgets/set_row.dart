import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_radius.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/utils/weight_units.dart';
import 'package:mobile/features/auth/presentation/providers/auth_providers.dart';
import 'package:mobile/features/workout/domain/entities/active_set.dart';
import 'package:mobile/features/workout/presentation/providers/active_workout_providers.dart';

/// One set: weight and reps are always-editable inline fields (large text,
/// generous tap area — sweaty/imprecise touches shouldn't miss), and the
/// checkmark is the single biggest target in the row since it's the action
/// taken after *every* set, by far the most frequent tap on this screen.
/// Auto-prefill (see `ActiveWorkout.addSet`) means most new sets need no
/// typing at all — just confirm.
class SetRow extends ConsumerStatefulWidget {
  const SetRow({
    required this.exerciseIndex,
    required this.setIndex,
    required this.set,
    required this.setNumber,
    super.key,
  });

  final int exerciseIndex;
  final int setIndex;
  final ActiveSet set;
  final int setNumber;

  @override
  ConsumerState<SetRow> createState() => _SetRowState();
}

class _SetRowState extends ConsumerState<SetRow> {
  late final TextEditingController _weightController;
  late final TextEditingController _repsController;

  @override
  void initState() {
    super.initState();
    final unit = ref.read(unitPreferenceProvider);
    _weightController = TextEditingController(
      text: _formatWeight(widget.set.weightKg, unit),
    );
    _repsController = TextEditingController(text: _formatReps(widget.set.reps));
  }

  @override
  void didUpdateWidget(covariant SetRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.set.weightKg != widget.set.weightKg) {
      _weightController.text = _formatWeight(
        widget.set.weightKg,
        ref.read(unitPreferenceProvider),
      );
    }
    if (oldWidget.set.reps != widget.set.reps) {
      _repsController.text = _formatReps(widget.set.reps);
    }
  }

  @override
  void dispose() {
    _weightController.dispose();
    _repsController.dispose();
    super.dispose();
  }

  String _formatWeight(double kg, WeightUnit unit) {
    if (kg <= 0) return '';
    final value = unit.displayValue(kg);
    return value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(1);
  }

  String _formatReps(int reps) => reps <= 0 ? '' : '$reps';

  void _toggleComplete() {
    unawaited(HapticFeedback.lightImpact());
    unawaited(
      ref
          .read(activeWorkoutProvider.notifier)
          .setCompletion(
            widget.exerciseIndex,
            widget.setIndex,
            isCompleted: !widget.set.isCompleted,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isCompleted = widget.set.isCompleted;
    final unit = ref.watch(unitPreferenceProvider);

    return Container(
      color: isCompleted ? colors.primary.withValues(alpha: 0.06) : null,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 20,
            child: Text(
              '${widget.setNumber}',
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: _ValueField(
              controller: _weightController,
              suffix: unit.suffix,
              enabled: !isCompleted,
              onChanged: (value) {
                final typed = double.tryParse(value) ?? 0;
                unawaited(
                  ref
                      .read(activeWorkoutProvider.notifier)
                      .updateSet(
                        widget.exerciseIndex,
                        widget.setIndex,
                        weightKg: unit.toKg(typed),
                      ),
                );
              },
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: _ValueField(
              controller: _repsController,
              suffix: 'reps',
              enabled: !isCompleted,
              onChanged: (value) {
                unawaited(
                  ref
                      .read(activeWorkoutProvider.notifier)
                      .updateSet(
                        widget.exerciseIndex,
                        widget.setIndex,
                        reps: int.tryParse(value) ?? 0,
                      ),
                );
              },
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          _CompleteButton(isCompleted: isCompleted, onTap: _toggleComplete),
        ],
      ),
    );
  }
}

class _ValueField extends StatelessWidget {
  const _ValueField({
    required this.controller,
    required this.suffix,
    required this.enabled,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String suffix;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return TextField(
      controller: controller,
      enabled: enabled,
      onChanged: onChanged,
      textAlign: TextAlign.center,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      style: Theme.of(context).textTheme.titleMedium,
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: colors.surfaceElevated,
        hintText: '0',
        suffixText: suffix,
        contentPadding: const EdgeInsets.symmetric(
          vertical: AppSpacing.sm,
          horizontal: AppSpacing.sm,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

class _CompleteButton extends StatelessWidget {
  const _CompleteButton({required this.isCompleted, required this.onTap});

  final bool isCompleted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Semantics(
      button: true,
      label: isCompleted ? 'Completed set. Tap to undo.' : 'Mark set complete',
      child: Material(
        color: isCompleted ? colors.primary : Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: isCompleted
                  ? null
                  : Border.all(color: colors.border, width: 1.5),
            ),
            child: Icon(
              Icons.check,
              color: isCompleted ? colors.onPrimary : colors.textTertiary,
            ),
          ),
        ),
      ),
    );
  }
}
