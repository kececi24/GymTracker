import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../dashboard/domain/home_metrics.dart';
import '../../../dashboard/presentation/widgets/dashboard_components.dart';
import '../../domain/progress_models.dart';
import 'progress_charts.dart';
import '../progress_formatters.dart';
import 'progress_chart_style.dart';

class ProgressTrendSummaryCard extends StatelessWidget {
  const ProgressTrendSummaryCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.unit,
    required this.values,
    this.emptyMessage,
    this.compactValue = false,
    required this.onTap,
    super.key,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final String unit;
  final List<double?> values;
  final String? emptyMessage;
  final bool compactValue;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final latest = values.isEmpty ? null : values.last;
    final valueText = latest == null
        ? '—'
        : compactValue
        ? formatCompactVolume(latest)
        : latest.round().toString();
    return DashboardCard(
      onTap: onTap,
      semanticLabel: 'Open $title details',
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GymTypography.body(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.text,
                  ),
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 16, color: colors.muted),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GymTypography.body(fontSize: 10, color: colors.muted),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    valueText,
                    style: GymTypography.display(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: colors.text,
                      height: 1,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  unit,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GymTypography.body(fontSize: 10, color: colors.muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 54,
            width: double.infinity,
            child: emptyMessage != null
                ? Center(
                    child: Text(
                      emptyMessage!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: GymTypography.body(
                        fontSize: 10,
                        color: colors.muted,
                      ),
                    ),
                  )
                : values.any((value) => value != null)
                ? CustomPaint(painter: MiniChartPainter(values, color))
                : Center(
                    child: Text(
                      'No data yet',
                      style: GymTypography.body(
                        fontSize: 11,
                        color: colors.muted,
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class WeeklyChartCard extends StatelessWidget {
  const WeeklyChartCard({
    required this.title,
    required this.weeks,
    required this.valueOf,
    required this.unitLabel,
    required this.color,
    required this.isLoading,
    required this.errorMessage,
    required this.hasWorkoutHistory,
    required this.emptyMessage,
    this.bars = false,
    this.integerAxis = false,
    this.compactValue = false,
    this.chartHeight = 154,
    super.key,
  });

  final String title;
  final List<ProgressWeek> weeks;
  final double? Function(ProgressWeek) valueOf;
  final String unitLabel;
  final Color color;
  final bool isLoading;
  final String? errorMessage;
  final bool hasWorkoutHistory;
  final String emptyMessage;
  final bool bars;
  final bool integerAxis;
  final bool compactValue;
  final double chartHeight;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final textScaler = MediaQuery.textScalerOf(context);
    final values = [for (final week in weeks) valueOf(week)];
    final dates = [
      for (final (index, week) in weeks.indexed)
        week.startDate == null
            ? 'W${index + 1}'
            : '${week.startDate!.month}/${week.startDate!.day}',
    ];
    final latest = values.isEmpty ? null : values.last;
    final String latestLabel;
    if (errorMessage != null) {
      latestLabel = 'Unavailable';
    } else if (latest == null) {
      latestLabel = 'No current week data';
    } else if (integerAxis) {
      final count = latest.round();
      final unit = unitLabel == 'sessions' && count == 1
          ? 'session'
          : unitLabel;
      latestLabel = '$count $unit this week';
    } else {
      final value = compactValue
          ? formatCompactVolume(latest)
          : formatProgressDecimal(latest);
      latestLabel = '$value $unitLabel this week';
    }

    String? message;
    if (errorMessage != null) {
      message = 'Chart data is unavailable. Retry to load progress.';
    } else if (isLoading && weeks.isEmpty) {
      message = 'Loading chart data…';
    } else if (!hasWorkoutHistory) {
      message = emptyMessage;
    } else if (values.isEmpty || values.every((value) => value == null)) {
      message = 'No weekly $unitLabel data was returned for this period.';
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      decoration: progressChartDecoration(colors, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(title, style: progressChartLabel(colors)),
                Text(
                  latestLabel,
                  style: GymTypography.display(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: colors.text,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (message != null)
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: chartHeight),
              child: Center(
                child: Text(
                  message,
                  textAlign: TextAlign.center,
                  style: GymTypography.body(color: colors.muted),
                ),
              ),
            )
          else ...[
            SizedBox(
              height: chartHeight,
              width: double.infinity,
              child: Semantics(
                image: true,
                label:
                    '$title chart for the selected ${weeks.length}-week period',
                child: CustomPaint(
                  painter: WeeklyTrendPainter(
                    values: values,
                    labels: dates,
                    color: color,
                    gridColor: colors.hairline,
                    labelColor: colors.muted,
                    bars: bars,
                    integerAxis: integerAxis,
                    textScaler: textScaler,
                  ),
                ),
              ),
            ),
            if (values.any((value) => value == null))
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  'Gaps show weeks without a reported value.',
                  style: GymTypography.body(fontSize: 10, color: colors.muted),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
