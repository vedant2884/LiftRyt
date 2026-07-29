import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/widgets/liftryt/liftryt_card.dart';
import 'package:mobile/features/dashboard/domain/entities/weekly_progress_day.dart';

const _weekdayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
const _weekdayNames = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// The last 7 days (a rolling window, not necessarily Mon–Sun) — one dot per
/// day, exactly the 7±2 chunk Miller's Law calls comfortably scannable at a
/// glance, with no invented "goal" number behind it.
class WeeklyProgressCard extends StatelessWidget {
  const WeeklyProgressCard({required this.days, super.key});

  final List<WeeklyProgressDay> days;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final completedCount = days.where((day) => day.completed).length;

    return LiftRytCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('This week', style: textTheme.titleMedium),
              Text(
                '$completedCount of ${days.length}',
                style: textTheme.bodySmall?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [for (final day in days) _DayDot(day: day)],
          ),
        ],
      ),
    );
  }
}

class _DayDot extends StatelessWidget {
  const _DayDot({required this.day});

  final WeeklyProgressDay day;

  bool get _isToday {
    final now = DateTime.now();
    return day.date.year == now.year &&
        day.date.month == now.month &&
        day.date.day == now.day;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final letter = _weekdayLetters[day.date.weekday - 1];
    final name = _weekdayNames[day.date.weekday - 1];

    return Semantics(
      label:
          '$name${_isToday ? ', today' : ''}: '
          '${day.completed ? 'workout completed' : 'no workout'}',
      child: Column(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: day.completed ? colors.primary : Colors.transparent,
              border: Border.all(
                color: day.completed ? colors.primary : colors.border,
                width: _isToday ? 2 : 1,
              ),
            ),
            child: day.completed
                ? Icon(Icons.check, size: 14, color: colors.onPrimary)
                : null,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            letter,
            style: textTheme.labelSmall?.copyWith(color: colors.textTertiary),
          ),
        ],
      ),
    );
  }
}
