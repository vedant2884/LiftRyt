import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/utils/weight_units.dart';
import 'package:mobile/features/auth/presentation/providers/auth_providers.dart';
import 'package:mobile/features/weight/presentation/providers/weight_providers.dart';

/// Sets or clears the target body weight. A single numeric field, same
/// shell as `LogWeightSheet` — "Clear goal" only appears once one exists,
/// so a brand-new user isn't shown a destructive action for something
/// they haven't set yet.
class SetGoalSheet extends ConsumerStatefulWidget {
  const SetGoalSheet({this.currentGoalKg, super.key});

  final double? currentGoalKg;

  @override
  ConsumerState<SetGoalSheet> createState() => _SetGoalSheetState();
}

class _SetGoalSheetState extends ConsumerState<SetGoalSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _goalController;

  @override
  void initState() {
    super.initState();
    final goal = widget.currentGoalKg;
    final unit = ref.read(unitPreferenceProvider);
    _goalController = TextEditingController(
      text: goal == null ? '' : _trimTrailingZero(unit.displayValue(goal)),
    );
  }

  @override
  void dispose() {
    _goalController.dispose();
    super.dispose();
  }

  Future<void> _save(double? goalKg) async {
    final success = await ref
        .read(setWeightGoalControllerProvider.notifier)
        .save(goalKg);
    if (success && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _submit(WeightUnit unit) async {
    if (!_formKey.currentState!.validate()) return;
    await _save(unit.toKg(double.parse(_goalController.text)));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final controllerState = ref.watch(setWeightGoalControllerProvider);
    final isLoading = controllerState.isLoading;
    final unit = ref.watch(unitPreferenceProvider);
    final maxDisplayValue = unit.displayValue(500);

    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        top: AppSpacing.lg,
        bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.lg,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Goal weight', style: textTheme.titleLarge),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              controller: _goalController,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(labelText: 'Target (${unit.suffix})'),
              validator: (value) {
                final parsed = double.tryParse(value ?? '');
                if (parsed == null ||
                    parsed <= 0 ||
                    parsed >= maxDisplayValue) {
                  return 'Enter a valid weight in ${unit.suffix}';
                }
                return null;
              },
            ),
            if (controllerState.hasError) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Could not save — check your connection and try again.',
                style: textTheme.bodySmall?.copyWith(color: colors.error),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: isLoading ? null : () => _submit(unit),
                child: isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Save Goal'),
              ),
            ),
            if (widget.currentGoalKg != null) ...[
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: isLoading ? null : () => _save(null),
                  child: const Text('Clear goal'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _trimTrailingZero(double value) {
    final text = value.toStringAsFixed(1);
    return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
  }
}
