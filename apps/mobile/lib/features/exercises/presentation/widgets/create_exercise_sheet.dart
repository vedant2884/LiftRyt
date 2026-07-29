import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/features/exercises/domain/entities/exercise.dart';
import 'package:mobile/features/exercises/domain/entities/exercise_options.dart';
import 'package:mobile/features/exercises/presentation/providers/exercise_providers.dart';

/// Create *and* edit share this one form — [existing] null means create,
/// non-null means update, prefilled. Opened as a modal bottom sheet
/// (matching `LogWeightSheet`'s precedent) rather than a pushed screen: a
/// four-field form doesn't need its own place in the navigation stack.
class CreateExerciseSheet extends ConsumerStatefulWidget {
  const CreateExerciseSheet({this.existing, this.initialName, super.key});

  final Exercise? existing;

  /// Prefills the name field when creating fresh (ignored when [existing]
  /// is set) — used by the picker's "create custom exercise" fallback to
  /// carry over whatever the user already typed into search.
  final String? initialName;

  @override
  ConsumerState<CreateExerciseSheet> createState() =>
      _CreateExerciseSheetState();
}

class _CreateExerciseSheetState extends ConsumerState<CreateExerciseSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  String? _muscle;
  String? _equipment;
  String? _movementType;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    if (existing != null) {
      _nameController.text = existing.name;
      _muscle = existing.primaryMuscle;
      _equipment = existing.equipment;
      _movementType = existing.movementType;
    } else if (widget.initialName != null) {
      _nameController.text = widget.initialName!;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final formValid = _formKey.currentState?.validate() ?? false;
    if (!formValid ||
        _muscle == null ||
        _equipment == null ||
        _movementType == null) {
      return;
    }

    final saved = await ref
        .read(saveCustomExerciseControllerProvider.notifier)
        .save(
          exerciseId: widget.existing?.id,
          name: _nameController.text.trim(),
          primaryMuscle: _muscle!,
          equipment: _equipment!,
          movementType: _movementType!,
        );

    if (saved != null && mounted) {
      Navigator.of(context).pop(saved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final controllerState = ref.watch(saveCustomExerciseControllerProvider);
    final isLoading = controllerState.isLoading;
    final isEditing = widget.existing != null;
    final missingSelection =
        _muscle == null || _equipment == null || _movementType == null;

    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        top: AppSpacing.lg,
        bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.lg,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isEditing ? 'Edit exercise' : 'New exercise',
                style: textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _nameController,
                autofocus: !isEditing,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (value) => (value == null || value.trim().isEmpty)
                    ? 'Enter a name'
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              _OptionSection(
                label: 'Muscle group',
                options: muscleGroups,
                selected: _muscle,
                onSelected: (value) => setState(() => _muscle = value),
              ),
              const SizedBox(height: AppSpacing.md),
              _OptionSection(
                label: 'Equipment',
                options: equipmentOptions,
                selected: _equipment,
                onSelected: (value) => setState(() => _equipment = value),
              ),
              const SizedBox(height: AppSpacing.md),
              _OptionSection(
                label: 'Type',
                options: movementTypes,
                selected: _movementType,
                onSelected: (value) => setState(() => _movementType = value),
              ),
              if (controllerState.hasError) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  _errorMessage(controllerState.error),
                  style: textTheme.bodySmall?.copyWith(color: colors.error),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: (isLoading || missingSelection)
                      ? null
                      : () => unawaited(_submit()),
                  child: isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(isEditing ? 'Save Changes' : 'Create Exercise'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _errorMessage(Object? error) {
    if (error is ConflictFailure) return error.message;
    return "Couldn't save — check your connection and try again.";
  }
}

class _OptionSection extends StatelessWidget {
  const _OptionSection({
    required this.label,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final List<String> options;
  final String? selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final option in options)
              ChoiceChip(
                label: Text(option),
                selected: selected == option,
                onSelected: (isSelected) {
                  if (isSelected) onSelected(option);
                },
              ),
          ],
        ),
      ],
    );
  }
}
