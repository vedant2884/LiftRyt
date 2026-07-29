import 'package:flutter/foundation.dart';
import 'package:mobile/features/dashboard/domain/entities/recent_pr.dart';
import 'package:mobile/features/dashboard/domain/entities/today_workout.dart';
import 'package:mobile/features/dashboard/domain/entities/weekly_progress_day.dart';

@immutable
class DashboardSummary {
  const DashboardSummary({
    required this.todayWorkout,
    required this.streakDays,
    required this.currentWeightKg,
    required this.currentWeightLoggedAt,
    required this.recentPr,
    required this.weeklyProgress,
  });

  final TodayWorkout? todayWorkout;
  final int streakDays;
  final double? currentWeightKg;
  final DateTime? currentWeightLoggedAt;
  final RecentPr? recentPr;
  final List<WeeklyProgressDay> weeklyProgress;
}
