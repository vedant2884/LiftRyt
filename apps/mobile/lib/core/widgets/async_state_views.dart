import 'package:flutter/material.dart';
import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_spacing.dart';

/// The shared "fetching, please wait" view for every top-level async
/// screen that loads once per visit (Dashboard, Insights, Weight History,
/// Profile) — previously four byte-identical private widget copies, one
/// per screen.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: AppSpacing.xxl),
      child: Center(child: CircularProgressIndicator()),
    );
  }
}

/// The shared "couldn't load this, here's why, try again" view for the
/// same set of screens. [fallbackMessage] is the only thing that
/// differed across the four previous copies — shown only when [failure]
/// doesn't already carry a more specific message.
class ErrorView extends StatelessWidget {
  const ErrorView({
    required this.onRetry,
    required this.fallbackMessage,
    this.failure,
    super.key,
  });

  final Failure? failure;
  final VoidCallback onRetry;
  final String fallbackMessage;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
      child: Center(
        child: Column(
          children: [
            Icon(
              Icons.cloud_off_outlined,
              size: 32,
              color: colors.textTertiary,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              failure?.message ?? fallbackMessage,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
