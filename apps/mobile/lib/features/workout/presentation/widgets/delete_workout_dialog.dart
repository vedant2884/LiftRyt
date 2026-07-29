import 'package:flutter/material.dart';

/// Shared confirmation dialog for deleting a workout — used both by the
/// swipe gesture on the history list and the overflow menu on the detail
/// screen, so the two entry points to the same destructive action always
/// show identical copy. Resolves `true` only if "Delete" was tapped.
Future<bool> showDeleteWorkoutDialog(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Delete Workout?'),
      content: const Text('This action cannot be undone.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
