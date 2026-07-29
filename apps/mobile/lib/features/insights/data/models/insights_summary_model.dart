import 'package:mobile/core/entities/insight_item.dart';
import 'package:mobile/features/insights/domain/entities/insights_summary.dart';

/// JSON DTO for `GET /api/v1/insights`. Cached in Hive as a raw
/// `Map<String, dynamic>` (via `toJson`/`fromJson`), matching
/// `DashboardSummaryModel`'s precedent — one aggregated, infrequently-
/// changing response doesn't warrant generated Hive adapters.
class InsightsSummaryModel {
  const InsightsSummaryModel({
    required this.hasEnoughData,
    required this.story,
    required this.consistency,
    required this.volume,
    required this.muscleBalance,
    required this.muscleBalanceInsight,
    required this.movers,
    required this.recentPrs,
  });

  factory InsightsSummaryModel.fromJson(Map<String, dynamic> json) {
    final consistencyJson = json['consistency'] as Map<String, dynamic>?;
    final volumeJson = json['volume'] as Map<String, dynamic>?;
    final muscleBalanceJson = (json['muscle_balance'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    final moversJson = json['movers'] as Map<String, dynamic>;
    final recentPrsJson = (json['recent_prs'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    final storyJson = (json['story'] as List<dynamic>)
        .cast<Map<String, dynamic>>();

    return InsightsSummaryModel(
      hasEnoughData: json['has_enough_data'] as bool,
      story: [for (final item in storyJson) _insightFromJson(item)],
      consistency: consistencyJson == null
          ? null
          : ConsistencySummary(
              weeklySessions: [
                for (final point
                    in (consistencyJson['weekly_sessions'] as List<dynamic>)
                        .cast<Map<String, dynamic>>())
                  WeeklySessionPoint(
                    weekStart: DateTime.parse(point['week_start'] as String),
                    sessionCount: point['session_count'] as int,
                  ),
              ],
              currentStreakDays: consistencyJson['current_streak_days'] as int,
              last4WeeksSessions:
                  consistencyJson['last_4_weeks_sessions'] as int,
              prior4WeeksSessions:
                  consistencyJson['prior_4_weeks_sessions'] as int,
              deltaPct: (consistencyJson['delta_pct'] as num?)?.toDouble(),
            ),
      volume: volumeJson == null
          ? null
          : VolumeSummary(
              weeklyVolumeKg: [
                for (final point
                    in (volumeJson['weekly_volume_kg'] as List<dynamic>)
                        .cast<Map<String, dynamic>>())
                  WeeklyVolumePoint(
                    weekStart: DateTime.parse(point['week_start'] as String),
                    volumeKg: (point['volume_kg'] as num).toDouble(),
                  ),
              ],
              last4WeeksVolumeKg: (volumeJson['last_4_weeks_volume_kg'] as num)
                  .toDouble(),
              prior4WeeksVolumeKg:
                  (volumeJson['prior_4_weeks_volume_kg'] as num).toDouble(),
              deltaPct: (volumeJson['delta_pct'] as num?)?.toDouble(),
            ),
      muscleBalance: [
        for (final entry in muscleBalanceJson)
          MuscleBalanceEntry(
            muscle: entry['muscle'] as String,
            volumeKg: (entry['volume_kg'] as num).toDouble(),
            sessionCount: entry['session_count'] as int,
            sharePct: (entry['share_pct'] as num).toDouble(),
          ),
      ],
      muscleBalanceInsight: json['muscle_balance_insight'] as String?,
      movers: Movers(
        improving: [
          for (final entry
              in (moversJson['improving'] as List<dynamic>)
                  .cast<Map<String, dynamic>>())
            MoverExercise(
              exerciseId: entry['exercise_id'] as int,
              exerciseName: entry['exercise_name'] as String,
              changePct: (entry['change_pct'] as num).toDouble(),
              currentOneRmKg: (entry['current_one_rm_kg'] as num).toDouble(),
            ),
        ],
        plateaued: [
          for (final entry
              in (moversJson['plateaued'] as List<dynamic>)
                  .cast<Map<String, dynamic>>())
            PlateauedExercise(
              exerciseId: entry['exercise_id'] as int,
              exerciseName: entry['exercise_name'] as String,
              weeksPlateaued: entry['weeks_plateaued'] as int,
            ),
        ],
      ),
      recentPrs: [
        for (final entry in recentPrsJson)
          RecentPr(
            exerciseId: entry['exercise_id'] as int,
            exerciseName: entry['exercise_name'] as String,
            achievedAt: DateTime.parse(entry['achieved_at'] as String),
            estimatedOneRmKg: (entry['estimated_one_rm_kg'] as num).toDouble(),
            weightKg: (entry['weight_kg'] as num).toDouble(),
            reps: entry['reps'] as int,
          ),
      ],
    );
  }

  static InsightItem _insightFromJson(Map<String, dynamic> json) {
    return InsightItem(
      type: json['type'] as String,
      message: json['message'] as String,
    );
  }

  final bool hasEnoughData;
  final List<InsightItem> story;
  final ConsistencySummary? consistency;
  final VolumeSummary? volume;
  final List<MuscleBalanceEntry> muscleBalance;
  final String? muscleBalanceInsight;
  final Movers movers;
  final List<RecentPr> recentPrs;

  Map<String, dynamic> toJson() {
    return {
      'has_enough_data': hasEnoughData,
      'story': [
        for (final item in story) {'type': item.type, 'message': item.message},
      ],
      'consistency': consistency == null
          ? null
          : {
              'weekly_sessions': [
                for (final point in consistency!.weeklySessions)
                  {
                    'week_start': point.weekStart.toIso8601String(),
                    'session_count': point.sessionCount,
                  },
              ],
              'current_streak_days': consistency!.currentStreakDays,
              'last_4_weeks_sessions': consistency!.last4WeeksSessions,
              'prior_4_weeks_sessions': consistency!.prior4WeeksSessions,
              'delta_pct': consistency!.deltaPct,
            },
      'volume': volume == null
          ? null
          : {
              'weekly_volume_kg': [
                for (final point in volume!.weeklyVolumeKg)
                  {
                    'week_start': point.weekStart.toIso8601String(),
                    'volume_kg': point.volumeKg,
                  },
              ],
              'last_4_weeks_volume_kg': volume!.last4WeeksVolumeKg,
              'prior_4_weeks_volume_kg': volume!.prior4WeeksVolumeKg,
              'delta_pct': volume!.deltaPct,
            },
      'muscle_balance': [
        for (final entry in muscleBalance)
          {
            'muscle': entry.muscle,
            'volume_kg': entry.volumeKg,
            'session_count': entry.sessionCount,
            'share_pct': entry.sharePct,
          },
      ],
      'muscle_balance_insight': muscleBalanceInsight,
      'movers': {
        'improving': [
          for (final entry in movers.improving)
            {
              'exercise_id': entry.exerciseId,
              'exercise_name': entry.exerciseName,
              'change_pct': entry.changePct,
              'current_one_rm_kg': entry.currentOneRmKg,
            },
        ],
        'plateaued': [
          for (final entry in movers.plateaued)
            {
              'exercise_id': entry.exerciseId,
              'exercise_name': entry.exerciseName,
              'weeks_plateaued': entry.weeksPlateaued,
            },
        ],
      },
      'recent_prs': [
        for (final pr in recentPrs)
          {
            'exercise_id': pr.exerciseId,
            'exercise_name': pr.exerciseName,
            'achieved_at': pr.achievedAt.toIso8601String(),
            'estimated_one_rm_kg': pr.estimatedOneRmKg,
            'weight_kg': pr.weightKg,
            'reps': pr.reps,
          },
      ],
    };
  }

  InsightsSummary toEntity() => InsightsSummary(
    hasEnoughData: hasEnoughData,
    story: story,
    consistency: consistency,
    volume: volume,
    muscleBalance: muscleBalance,
    muscleBalanceInsight: muscleBalanceInsight,
    movers: movers,
    recentPrs: recentPrs,
  );
}
