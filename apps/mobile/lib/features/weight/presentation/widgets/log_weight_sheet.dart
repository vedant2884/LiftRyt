import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/utils/weight_units.dart';
import 'package:mobile/features/auth/presentation/providers/auth_providers.dart';
import 'package:mobile/features/weight/domain/entities/weight_entry.dart';
import 'package:mobile/features/weight/presentation/providers/weight_providers.dart';

/// Log *and* edit a weight reading share this one form — [existing] null
/// means log a fresh reading (opened from the Dashboard's Quick Actions or
/// the Weight History screen's "add" button), non-null means edit an
/// existing entry, prefilled. Mirrors `CreateExerciseSheet`'s create/edit
/// shape. The date defaults to today and stays a single tap away rather
/// than a required field, so the fast "log today's weight" path a user
/// reaches for daily stays exactly as quick as before.
class LogWeightSheet extends ConsumerStatefulWidget {
  const LogWeightSheet({this.existing, super.key});

  final WeightEntry? existing;

  @override
  ConsumerState<LogWeightSheet> createState() => _LogWeightSheetState();
}

class _LogWeightSheetState extends ConsumerState<LogWeightSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _weightController;
  late DateTime _loggedAt;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    final unit = ref.read(unitPreferenceProvider);
    _weightController = TextEditingController(
      text: existing == null
          ? ''
          : _trimTrailingZero(unit.displayValue(existing.weightKg)),
    );
    _loggedAt = existing?.loggedAt ?? DateTime.now();
  }

  @override
  void dispose() {
    _weightController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _loggedAt,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _loggedAt = picked);
  }

  Future<void> _submit(WeightUnit unit) async {
    if (!_formKey.currentState!.validate()) return;

    final typed = double.parse(_weightController.text);
    final success = await ref
        .read(logWeightControllerProvider.notifier)
        .submit(
          entryId: widget.existing?.id,
          weightKg: unit.toKg(typed),
          loggedAt: _loggedAt,
        );

    if (success && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final controllerState = ref.watch(logWeightControllerProvider);
    final isLoading = controllerState.isLoading;
    final isEditing = widget.existing != null;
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
            Text(
              isEditing ? 'Edit weight' : 'Log weight',
              style: textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              controller: _weightController,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(labelText: 'Weight (${unit.suffix})'),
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
            const SizedBox(height: AppSpacing.md),
            InkWell(
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                child: Row(
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 18,
                      color: colors.textSecondary,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(_formatDate(_loggedAt), style: textTheme.bodyMedium),
                  ],
                ),
              ),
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
                onPressed: isLoading ? null : () => unawaited(_submit(unit)),
                child: isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Save'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _trimTrailingZero(double value) {
    final text = value.toStringAsFixed(1);
    return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
  }

  String _formatDate(DateTime date) {
    final today = DateTime.now();
    final isToday =
        date.year == today.year &&
        date.month == today.month &&
        date.day == today.day;
    if (isToday) return 'Today';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }
}
