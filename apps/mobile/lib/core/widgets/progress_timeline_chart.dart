import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_colors.dart';

/// A single-series trend line with a soft area fill, a faint grid, and an
/// emphasized endpoint (the most recent reading — the number a user
/// checking their progress actually came to see). Deliberately never plots
/// two series (e.g. weight *and* volume) on one chart with two scales —
/// that's the classic dual-axis mistake; the caller instead switches which
/// single series this renders via [values]. Shared by Exercise
/// Intelligence's progress timeline and the Weight History trend chart.
class ProgressTimelineChart extends StatelessWidget {
  const ProgressTimelineChart({
    required this.dates,
    required this.values,
    required this.valueLabel,
    this.goalValue,
    super.key,
  });

  final List<DateTime> dates;
  final List<double> values;
  final String Function(double value) valueLabel;

  /// An optional target reference line (e.g. a weight goal) — rendered as
  /// a muted dashed horizontal line, never the same hue as the trend
  /// series, so "where I am" and "where I'm going" stay visually distinct.
  final double? goalValue;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final goal = goalValue;
    final minCandidate = goal == null
        ? values.reduce((a, b) => a < b ? a : b)
        : [...values, goal].reduce((a, b) => a < b ? a : b);
    final maxCandidate = goal == null
        ? values.reduce((a, b) => a > b ? a : b)
        : [...values, goal].reduce((a, b) => a > b ? a : b);
    final padding = (maxCandidate - minCandidate) * 0.15;
    final chartMin = (minCandidate - padding)
        .clamp(0, double.infinity)
        .toDouble();
    final chartMax =
        maxCandidate + (padding <= 0 ? maxCandidate * 0.1 : padding);
    final lastIndex = values.length - 1;

    return Semantics(
      label: _accessibleSummary(),
      image: true,
      child: ExcludeSemantics(
        child: _chart(colors, chartMin, chartMax, goal, lastIndex),
      ),
    );
  }

  /// `fl_chart` renders as a single opaque canvas with no built-in
  /// semantics, so without this a screen reader announces nothing at all
  /// for what is otherwise the headline number on this card — this one
  /// sentence is what a VoiceOver/TalkBack user gets instead of the shape
  /// of the line.
  String _accessibleSummary() {
    if (values.length < 2) {
      return 'Chart. Only one reading: ${valueLabel(values.first)}.';
    }
    final change = values.last - values.first;
    final direction = change == 0 ? 'unchanged' : (change > 0 ? 'up' : 'down');
    return 'Chart from ${valueLabel(values.first)} to '
        '${valueLabel(values.last)}, $direction overall.';
  }

  Widget _chart(
    AppColors colors,
    double chartMin,
    double chartMax,
    double? goal,
    int lastIndex,
  ) {
    return SizedBox(
      height: 160,
      child: LineChart(
        LineChartData(
          minY: chartMin,
          maxY: chartMax == chartMin ? chartMin + 1 : chartMax,
          gridData: FlGridData(
            drawVerticalLine: false,
            horizontalInterval: (chartMax - chartMin) / 3,
            getDrawingHorizontalLine: (_) =>
                FlLine(color: colors.border, strokeWidth: 1),
          ),
          titlesData: const FlTitlesData(show: false),
          borderData: FlBorderData(show: false),
          extraLinesData: goal == null
              ? const ExtraLinesData()
              : ExtraLinesData(
                  horizontalLines: [
                    HorizontalLine(
                      y: goal,
                      color: colors.textTertiary,
                      strokeWidth: 1,
                      dashArray: [4, 4],
                    ),
                  ],
                ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => colors.surfaceElevated,
              getTooltipItems: (touchedSpots) {
                return [
                  for (final spot in touchedSpots)
                    LineTooltipItem(
                      '${valueLabel(spot.y)}\n',
                      TextStyle(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                      children: [
                        TextSpan(
                          text: _formatDate(dates[spot.x.toInt()]),
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontWeight: FontWeight.normal,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                ];
              },
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: [
                for (var i = 0; i < values.length; i++)
                  FlSpot(i.toDouble(), values[i]),
              ],
              isCurved: true,
              curveSmoothness: 0.25,
              color: colors.primary,
              belowBarData: BarAreaData(
                show: true,
                color: colors.primary.withValues(alpha: 0.12),
              ),
              dotData: FlDotData(
                getDotPainter: (spot, percent, bar, index) =>
                    FlDotCirclePainter(
                      radius: index == lastIndex ? 4 : 0,
                      color: colors.primary,
                      strokeColor: colors.surface,
                      strokeWidth: 1.5,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) => '${date.month}/${date.day}';
}
