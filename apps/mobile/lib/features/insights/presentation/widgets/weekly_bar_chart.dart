import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_colors.dart';

/// A minimal weekly trend bar chart — one hue, no legend (a single series
/// needs none — the section header above it already names it), a faint
/// grid, and a tap tooltip carrying the exact value. Reused by Consistency
/// and Volume so scrolling between the two sections reads as one visual
/// language, not two (Jakob's Law). The current week's bar is emphasized
/// (full opacity vs. muted for prior weeks) — the one point a user
/// glancing at a trend actually wants to find first.
class WeeklyBarChart extends StatelessWidget {
  const WeeklyBarChart({
    required this.weekStarts,
    required this.values,
    required this.valueLabel,
    super.key,
  });

  final List<DateTime> weekStarts;
  final List<double> values;
  final String Function(double value) valueLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final maxValue = values.isEmpty
        ? 0.0
        : values.reduce((a, b) => a > b ? a : b);
    final chartMax = maxValue <= 0 ? 1.0 : maxValue * 1.2;

    return Semantics(
      label: _accessibleSummary(),
      image: true,
      child: ExcludeSemantics(child: _chart(colors, chartMax)),
    );
  }

  /// `fl_chart` has no built-in semantics — this sentence is what a
  /// screen reader announces in place of the bars themselves.
  String _accessibleSummary() {
    if (values.isEmpty) return 'Chart. No data yet.';
    return 'Chart. Most recent week: ${valueLabel(values.last)}.';
  }

  Widget _chart(AppColors colors, double chartMax) {
    return SizedBox(
      height: 120,
      child: BarChart(
        BarChartData(
          maxY: chartMax,
          minY: 0,
          alignment: BarChartAlignment.spaceAround,
          gridData: FlGridData(
            drawVerticalLine: false,
            horizontalInterval: chartMax / 3,
            getDrawingHorizontalLine: (_) =>
                FlLine(color: colors.border, strokeWidth: 1),
          ),
          titlesData: const FlTitlesData(show: false),
          borderData: FlBorderData(show: false),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => colors.surfaceElevated,
              getTooltipItem: (group, groupIndex, rod, rodIndex) {
                final week = weekStarts[group.x];
                return BarTooltipItem(
                  '${valueLabel(rod.toY)}\n',
                  TextStyle(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                  children: [
                    TextSpan(
                      text: _formatWeek(week),
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontWeight: FontWeight.normal,
                        fontSize: 11,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          barGroups: [
            for (var i = 0; i < values.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: values[i],
                    color: i == values.length - 1
                        ? colors.primary
                        : colors.primary.withValues(alpha: 0.4),
                    width: 14,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(4),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  String _formatWeek(DateTime date) => '${date.month}/${date.day}';
}
