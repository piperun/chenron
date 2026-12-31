import "package:fl_chart/fl_chart.dart";
import "package:material_ui/material_ui.dart";
import "package:database/database.dart";
import "package:intl/intl.dart";
import "package:vibe/vibe.dart";
import "package:chenron/features/statistics/widgets/chart_card.dart";
import "package:chenron/features/statistics/widgets/chart_tooltip.dart";
import "package:chenron/features/statistics/widgets/time_range_selector.dart";

class GrowthTrendChart extends StatelessWidget {
  static const _labels = ["Links", "Documents", "Folders", "Tags"];

  final List<Statistic> history;
  final TimeRange timeRange;
  final ValueChanged<TimeRange> onTimeRangeChanged;

  const GrowthTrendChart({
    super.key,
    required this.history,
    required this.timeRange,
    required this.onTimeRangeChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = ChartPalette.of(context);

    return ChartCard(
      title: "Growth Trend",
      trailing: TimeRangeSelector(
        selected: timeRange,
        onChanged: onTimeRangeChanged,
      ),
      child: SizedBox(
        height: 250,
        child: history.isEmpty
            ? Center(
                child: Text(
                  "No data yet. Statistics snapshots will appear as you use the app.",
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.textTheme.bodyMedium?.color
                        ?.withValues(alpha: 0.5),
                  ),
                ),
              )
            : LineChart(_buildChartData(context, theme, palette)),
      ),
    );
  }

  LineChartData _buildChartData(
    BuildContext context,
    ThemeData theme,
    ChartPalette palette,
  ) {
    final sorted = List<Statistic>.from(history)
      ..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));

    final dateFormat = DateFormat.MMMd();
    final tooltip = ChartTooltipStyle.of(context);

    return LineChartData(
      gridData: FlGridData(
        show: true,
        drawVerticalLine: false,
        horizontalInterval: _calculateInterval(sorted),
        getDrawingHorizontalLine: (value) => FlLine(
          color: theme.dividerColor,
          strokeWidth: 1,
        ),
      ),
      titlesData: FlTitlesData(
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 30,
            interval: _xInterval(sorted),
            getTitlesWidget: (value, meta) {
              final index = value.toInt();
              if (index < 0 || index >= sorted.length) {
                return const SizedBox.shrink();
              }
              return Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  dateFormat.format(sorted[index].recordedAt),
                  style: theme.textTheme.labelSmall,
                ),
              );
            },
          ),
        ),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 40,
            getTitlesWidget: (value, meta) => Text(
              value.toInt().toString(),
              style: theme.textTheme.labelSmall,
            ),
          ),
        ),
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles:
            const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      ),
      borderData: FlBorderData(show: false),
      lineBarsData: [
        _buildLine(sorted, (s) => s.totalLinks.toDouble(), palette.links),
        _buildLine(sorted, (s) => s.totalDocuments.toDouble(), palette.documents),
        _buildLine(sorted, (s) => s.totalFolders.toDouble(), palette.folders),
        _buildLine(sorted, (s) => s.totalTags.toDouble(), palette.tags),
      ],
      lineTouchData: LineTouchData(
        // Generous threshold so the tooltip appears anywhere you sweep
        // along the line, not only when the cursor is pixel-perfect on a
        // data-point x-coordinate. fl_chart still snaps to the nearest
        // point — this just widens the catchment area.
        touchSpotThreshold: 24,
        touchTooltipData: LineTouchTooltipData(
          // Re-position the tooltip when it would otherwise overflow the
          // chart bounds (e.g. for data points near the top edge, where
          // the default "above the point" placement gets clipped by the
          // ChartCard border).
          fitInsideHorizontally: true,
          fitInsideVertically: true,
          getTooltipColor: (_) => tooltip.background,
          tooltipBorder: tooltip.border,
          tooltipBorderRadius: tooltip.borderRadius,
          tooltipPadding: ChartTooltipStyle.padding,
          getTooltipItems: (touchedSpots) => [
            for (final spot in touchedSpots)
              LineTooltipItem(
                "",
                tooltip.title,
                textAlign: TextAlign.start,
                children: [
                  tooltip.entry(
                    "${_labels[spot.barIndex]}: ${spot.y.toInt()}",
                    color: spot.bar.color,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  static LineChartBarData _buildLine(
    List<Statistic> sorted,
    double Function(Statistic) getValue,
    Color color,
  ) {
    return LineChartBarData(
      spots: sorted
          .asMap()
          .entries
          .map((e) => FlSpot(e.key.toDouble(), getValue(e.value)))
          .toList(),
      isCurved: true,
      color: color,
      barWidth: 2,
      dotData: const FlDotData(show: false),
      belowBarData: BarAreaData(
        show: true,
        color: color.withValues(alpha: 0.1),
      ),
    );
  }

  static double _calculateInterval(List<Statistic> sorted) {
    if (sorted.isEmpty) return 1;
    double maxVal = 0;
    for (final s in sorted) {
      final vals = [
        s.totalLinks,
        s.totalDocuments,
        s.totalFolders,
        s.totalTags
      ];
      for (final v in vals) {
        if (v > maxVal) maxVal = v.toDouble();
      }
    }
    if (maxVal <= 10) return 1;
    return (maxVal / 5).ceilToDouble();
  }

  static double _xInterval(List<Statistic> sorted) {
    if (sorted.length <= 7) return 1;
    return (sorted.length / 6).ceilToDouble();
  }
}
