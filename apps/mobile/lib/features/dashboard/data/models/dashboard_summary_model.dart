import 'package:mobile/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:mobile/features/dashboard/domain/entities/recent_pr.dart';
import 'package:mobile/features/dashboard/domain/entities/today_workout.dart';
import 'package:mobile/features/dashboard/domain/entities/weekly_progress_day.dart';

/// JSON DTO for `GET /api/v1/dashboard`. Cached in Hive as a raw
/// `Map<String, dynamic>` (via `toJson`/`fromJson`) rather than a typed Hive
/// object — one aggregated, infrequently-changing response doesn't warrant
/// generated Hive adapters.
class DashboardSummaryModel {
  const DashboardSummaryModel({
    required this.todayWorkout,
    required this.streakDays,
    required this.currentWeightKg,
    required this.currentWeightLoggedAt,
    required this.recentPr,
    required this.weeklyProgress,
  });

  factory DashboardSummaryModel.fromJson(Map<String, dynamic> json) {
    final today = json['today_workout'] as Map<String, dynamic>?;
    final pr = json['recent_pr'] as Map<String, dynamic>?;
    final weekly = (json['weekly_progress'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    final loggedAt = json['current_weight_logged_at'] as String?;

    return DashboardSummaryModel(
      todayWorkout: today == null
          ? null
          : TodayWorkout(
              id: today['id'] as int,
              name: today['name'] as String,
              performedAt: DateTime.parse(today['performed_at'] as String),
            ),
      streakDays: json['streak_days'] as int,
      currentWeightKg: (json['current_weight_kg'] as num?)?.toDouble(),
      currentWeightLoggedAt: loggedAt == null ? null : DateTime.parse(loggedAt),
      recentPr: pr == null
          ? null
          : RecentPr(
              exerciseName: pr['exercise_name'] as String,
              weightKg: (pr['weight_kg'] as num).toDouble(),
              reps: pr['reps'] as int,
              estimatedOneRepMaxKg: (pr['estimated_one_rm_kg'] as num)
                  .toDouble(),
              achievedAt: DateTime.parse(pr['achieved_at'] as String),
            ),
      weeklyProgress: [
        for (final day in weekly)
          WeeklyProgressDay(
            date: DateTime.parse(day['date'] as String),
            completed: day['completed'] as bool,
          ),
      ],
    );
  }

  final TodayWorkout? todayWorkout;
  final int streakDays;
  final double? currentWeightKg;
  final DateTime? currentWeightLoggedAt;
  final RecentPr? recentPr;
  final List<WeeklyProgressDay> weeklyProgress;

  Map<String, dynamic> toJson() {
    return {
      'today_workout': todayWorkout == null
          ? null
          : {
              'id': todayWorkout!.id,
              'name': todayWorkout!.name,
              'performed_at': todayWorkout!.performedAt.toIso8601String(),
            },
      'streak_days': streakDays,
      'current_weight_kg': currentWeightKg,
      'current_weight_logged_at': currentWeightLoggedAt?.toIso8601String(),
      'recent_pr': recentPr == null
          ? null
          : {
              'exercise_name': recentPr!.exerciseName,
              'weight_kg': recentPr!.weightKg,
              'reps': recentPr!.reps,
              'estimated_one_rm_kg': recentPr!.estimatedOneRepMaxKg,
              'achieved_at': recentPr!.achievedAt.toIso8601String(),
            },
      'weekly_progress': [
        for (final day in weeklyProgress)
          {'date': day.date.toIso8601String(), 'completed': day.completed},
      ],
    };
  }

  DashboardSummary toEntity() => DashboardSummary(
    todayWorkout: todayWorkout,
    streakDays: streakDays,
    currentWeightKg: currentWeightKg,
    currentWeightLoggedAt: currentWeightLoggedAt,
    recentPr: recentPr,
    weeklyProgress: weeklyProgress,
  );
}
