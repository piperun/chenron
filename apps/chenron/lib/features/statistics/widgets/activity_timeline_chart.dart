import "package:fl_chart/fl_chart.dart";
import "package:material_ui/material_ui.dart";
import "package:database/features.dart";
import "package:intl/intl.dart";
import "package:vibe/vibe.dart";
import "package:chenron/features/statistics/widgets/chart_card.dart";
import "package:chenron/features/statistics/widgets/time_range_selector.dart";
import "package:chenron/features/statistics/widgets/aggregation_counter.dart";
import "package:chenron/shared/theme/theme_corners.dart";

class ActivityTimelineChart extends StatefulWidget {
  final List<DailyActivityCount> dailyCounts;
  final TimeRange timeRange;
  final ValueChanged<TimeRange> onTimeRangeChanged;

  const ActivityTimelineChart({
    super.key,
    required this.dailyCounts,
    required this.timeRange,
    required this.onTimeRangeChanged,
  });

  @override
  State<ActivityTimelineChart> createState() => _ActivityTimelineChartState();
}

class _ActivityTimelineChartState extends State<ActivityTimelineChart>
    implements AggregationCounter {
  // Grouping dailyCounts by day is pure with respect to the input list,
  // so the grouped map + sorted day list are cached here and recomputed
  // only when the list changes — not on every repaint (theme change,
  // tooltip hover, swap animation tick, parent rebuild).
  late _TimelineData _data;

  @override
  int aggregationCount = 0;

  @override
  void initState() {
    super.initState();
    _data = _group(widget.dailyCounts);
  }

  @override
  void didUpdateWidget(ActivityTimelineChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.dailyCounts, widget.dailyCounts)) {
      _data = _group(widget.dailyCounts);
    }
  }

  /// Group dailyCounts by calendar day into a per-day type map plus the
  /// ascending list of days.
  _TimelineData _group(List<DailyActivityCount> dailyCounts) {
    aggregationCount++;
    final grouped = <DateTime, Map<String, int>>{};
    for (final entry in dailyCounts) {
      final day = DateTime(entry.date.year, entry.date.month, entry.date.day);
      grouped.putIfAbsent(day, () => {});
      grouped[day]![entry.entityType] = entry.count;
    }
    final sortedDays = grouped.keys.toList()..sort();
    return _TimelineData(grouped: grouped, sortedDays: sortedDays);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = ChartPalette.of(context);

    return ChartCard(
      title: "Activity Timeline",
      trailing: TimeRangeSelector(
        selected: widget.timeRange,
        onChanged: widget.onTimeRangeChanged,
      ),
      child: SizedBox(
        height: 200,
        child: widget.dailyCounts.isEmpty
            ? Center(
                child: Text(
                  "No activity recorded yet.",
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.textTheme.bodyMedium?.color
                        ?.withValues(alpha: 0.5),
                  ),
                ),
              )
            // ClipRect contains a swap-animation artifact: when time
            // range changes, BarChartData.maxY and each bar's `toY`
            // tween at different rates, so for a few frames a bar's
            // value temporarily exceeds the chart's current maxY. fl_chart
            // doesn't clip its own paint (BarChartData's constructor
            // doesn't forward AxisChartData.clipData), so those frames
            // would draw the bar outside the SizedBox — visibly bleeding
            // up into the Growth Trend chart above. ClipRect at the
            // widget layer forces that overshoot to stay inside the
            // chart card.
            : ClipRect(
                child: BarChart(
                  _buildChartData(theme, palette),
                  // Default is 150 ms / Curves.linear, which "snaps"
                  // sharply when switching time ranges that have very
                  // different maxY. easeOutCubic decelerates the
                  // settle and keeps the new heights from looking
                  // twitchy now that they are clipped to the chart.
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                ),
              ),
      ),
    );
  }

  BarChartData _buildChartData(ThemeData theme, ChartPalette palette) {
    // ChartPalette is a theme-attached extension so each theme picks
    // its own per-entity hues. Default themes get the vivid Material
    // palette via ChartPalette.material; themes like Nier override
    // with their in-palette colors.
    final entityColors = <String, Color>{
      "link": palette.links,
      "document": palette.documents,
      "folder": palette.folders,
      "tag": palette.tags,
    };
    // Grouping is precomputed in _group and cached; reuse it here so a
    // repaint (theme/hover/animation) doesn't rebuild the map.
    final grouped = _data.grouped;
    final sortedDays = _data.sortedDays;
    final dateFormat = DateFormat.MMMd();

    return BarChartData(
      gridData: FlGridData(
        show: true,
        drawVerticalLine: false,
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
            getTitlesWidget: (value, meta) {
              final index = value.toInt();
              if (index < 0 || index >= sortedDays.length) {
                return const SizedBox.shrink();
              }
              if (sortedDays.length > 7 && index % 2 != 0) {
                return const SizedBox.shrink();
              }
              return Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  dateFormat.format(sortedDays[index]),
                  style: theme.textTheme.labelSmall,
                ),
              );
            },
          ),
        ),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 30,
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
      // Custom tooltip mirroring the GrowthTrendChart styling so all
      // three statistics charts feel coherent. Without this we got
      // fl_chart's default (slate-blue bg, white-or-rod-color text) —
      // and because rod.color is Colors.transparent (for the cyan-flash
      // fix) the default text was invisible.
      barTouchData: BarTouchData(
        touchTooltipData: BarTouchTooltipData(
          fitInsideHorizontally: true,
          fitInsideVertically: true,
          getTooltipColor: (_) {
            final hsl = HSLColor.fromColor(theme.colorScheme.primary);
            return hsl.withSaturation(0.40).withLightness(0.20).toColor();
          },
          tooltipBorderRadius: context.buttonRadius,
          tooltipPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          getTooltipItem: (group, groupIndex, rod, rodIndex) {
            final outline = palette.tooltipShadows;
            const labels = <String, String>{
              "link": "Links",
              "document": "Documents",
              "folder": "Folders",
              "tag": "Tags",
            };
            final day = sortedDays[groupIndex];
            final dayData = grouped[day]!;
            final spans = <TextSpan>[];
            for (final entityType in entityColors.keys) {
              final count = dayData[entityType] ?? 0;
              if (count == 0) continue;
              spans.add(TextSpan(
                text: "${labels[entityType]}: $count\n",
                style: TextStyle(
                  color: entityColors[entityType],
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  shadows: outline,
                ),
              ));
            }
            return BarTooltipItem(
              "${dateFormat.format(day)}\n",
              TextStyle(
                color: theme.colorScheme.onPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 11,
                shadows: outline,
              ),
              children: spans,
            );
          },
        ),
      ),
      barGroups: sortedDays.asMap().entries.map((entry) {
        final dayData = grouped[entry.value]!;
        final rodStacks = <BarChartRodStackItem>[];
        double cumulative = 0;

        for (final entityType in entityColors.keys) {
          final count = (dayData[entityType] ?? 0).toDouble();
          if (count > 0) {
            rodStacks.add(BarChartRodStackItem(
              cumulative,
              cumulative + count,
              entityColors[entityType]!,
            ));
            cumulative += count;
          }
        }

        return BarChartGroupData(
          x: entry.key,
          barRods: [
            BarChartRodData(
              toY: cumulative,
              rodStackItems: rodStacks,
              // fl_chart's default rod color is Colors.cyan. The stacks
              // normally cover the full rod, but during swap animation
              // the rod's `toY` and the stack items' `toY` values
              // interpolate at slightly different rates — for a few
              // frames a sliver of the underlying rod is exposed and
              // flashes cyan. Force the rod itself to transparent so any
              // animation gap is invisible.
              color: Colors.transparent,
              width: sortedDays.length > 14 ? 8 : 16,
              borderRadius: context.barRadius,
            ),
          ],
        );
      }).toList(),
    );
  }
}

/// Cached grouping of daily activity counts: the per-day type map and the
/// ascending list of days it was built from.
class _TimelineData {
  final Map<DateTime, Map<String, int>> grouped;
  final List<DateTime> sortedDays;

  const _TimelineData({required this.grouped, required this.sortedDays});
}
