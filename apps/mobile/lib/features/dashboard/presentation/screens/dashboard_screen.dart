import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/motion/liftryt_fade_switcher.dart';
import 'package:mobile/core/router/route_paths.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/widgets/async_state_views.dart';
import 'package:mobile/core/widgets/liftryt/liftryt_loading_indicator.dart';
import 'package:mobile/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:mobile/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:mobile/features/dashboard/presentation/widgets/current_weight_card.dart';
import 'package:mobile/features/dashboard/presentation/widgets/quick_actions_row.dart';
import 'package:mobile/features/dashboard/presentation/widgets/recent_pr_card.dart';
import 'package:mobile/features/dashboard/presentation/widgets/weekly_progress_card.dart';
import 'package:mobile/features/weight/presentation/screens/weight_history_screen.dart';
import 'package:mobile/features/weight/presentation/widgets/log_weight_sheet.dart';

/// The Dashboard is a control center, not an analytics page: every card
/// answers one glanceable question, and the whole screen loads as a single
/// unit (one request, one loading state) rather than six independently
/// popping-in skeletons — calmer, and there's nothing to stagger since it's
/// all one API call anyway.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  Future<void> _openLogWeightSheet(BuildContext context, WidgetRef ref) async {
    final logged = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => const LogWeightSheet(),
    );
    if (logged == true) {
      ref.invalidate(dashboardProvider);
    }
  }

  Future<void> _openWeightHistory(BuildContext context, WidgetRef ref) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const WeightHistoryScreen()),
    );
    ref.invalidate(dashboardProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboardAsync = ref.watch(dashboardProvider);

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => ref.refresh(dashboardProvider.future),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              const _DashboardHeader(),
              const SizedBox(height: AppSpacing.lg),
              LiftRytFadeSwitcher(
                child: dashboardAsync.when(
                  data: (summary) => _DashboardBody(
                    key: const ValueKey('data'),
                    summary: summary,
                    onLogWorkout: () => context.go(RoutePaths.log),
                    onTrackWeight: () => _openLogWeightSheet(context, ref),
                    onViewWeightHistory: () =>
                        unawaited(_openWeightHistory(context, ref)),
                    onViewAnalytics: () => context.go(RoutePaths.insights),
                  ),
                  loading: () => const Padding(
                    key: ValueKey('loading'),
                    padding: EdgeInsets.symmetric(vertical: AppSpacing.xxl),
                    child: Center(
                      child: LiftRytLoadingIndicator(
                        label: 'Loading your dashboard',
                      ),
                    ),
                  ),
                  error: (error, _) => ErrorView(
                    key: const ValueKey('error'),
                    failure: error is Failure ? error : null,
                    fallbackMessage: "Couldn't load your dashboard",
                    onRetry: () => ref.invalidate(dashboardProvider),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'Good morning'
        : hour < 18
        ? 'Good afternoon'
        : 'Good evening';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(greeting, style: textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.xs),
        Text(
          _formatFullDate(DateTime.now()),
          style: textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
        ),
      ],
    );
  }

  String _formatFullDate(DateTime date) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${months[date.month - 1]} ${date.day}';
  }
}

class _DashboardBody extends StatelessWidget {
  const _DashboardBody({
    required this.summary,
    required this.onLogWorkout,
    required this.onTrackWeight,
    required this.onViewWeightHistory,
    required this.onViewAnalytics,
    super.key,
  });

  final DashboardSummary summary;
  final VoidCallback onLogWorkout;
  final VoidCallback onTrackWeight;
  final VoidCallback onViewWeightHistory;
  final VoidCallback onViewAnalytics;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        QuickActionsRow(
          onLogWorkout: onLogWorkout,
          onTrackWeight: onTrackWeight,
          onViewAnalytics: onViewAnalytics,
        ),
        const SizedBox(height: AppSpacing.lg),
        WeeklyProgressCard(days: summary.weeklyProgress),
        const SizedBox(height: AppSpacing.lg),
        CurrentWeightCard(
          weightKg: summary.currentWeightKg,
          loggedAt: summary.currentWeightLoggedAt,
          // Nothing logged yet: the tap's only useful destination is the
          // log sheet itself. Once there's real data, the same tap drills
          // into history instead — Quick Actions still covers fast
          // logging, so the card's job becomes "show me more."
          onTap: summary.currentWeightKg == null
              ? onTrackWeight
              : onViewWeightHistory,
        ),
        const SizedBox(height: AppSpacing.sm),
        RecentPrCard(pr: summary.recentPr),
      ],
    );
  }
}
