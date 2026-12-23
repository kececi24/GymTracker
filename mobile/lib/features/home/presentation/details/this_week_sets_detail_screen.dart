import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/dashboard_components.dart';
import '../../../../core/widgets/detail_scaffold.dart';
import '../../../progress/domain/home_summary_models.dart';
import '../../domain/home_metrics.dart';
import '../widgets/week_activity_chart.dart';

/// Enlarged "This Week" detailed sets screen with exact set numbers per day.
class ThisWeekSetsDetailScreen extends StatelessWidget {
  const ThisWeekSetsDetailScreen({
    required this.summary,
    required this.unavailable,
    required this.now,
    this.asSheet = false,
    super.key,
  });

  final HomeWeeklySummary? summary;
  final bool unavailable;
  final DateTime now;
  final bool asSheet;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final data = summary;
    final bars = buildWeekActivityBars(data);
    final highlightIndex = resolveWeekHighlightIndex(data, now);
    final daily = data?.dailyActivity ?? const <HomeDailyActivity>[];
    final hasDaily = daily.length == 7;
    final setsDelta = data == null
        ? null
        : computeSignedIntDelta(data.totalSets - data.previousTotalSets);

    final content = DashboardCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DashboardSectionLabel(
            label: 'This Week',
            trailing: Flexible(
              child: Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(
                  data == null
                      ? (unavailable ? 'Unavailable' : 'Loading…')
                      : '${data.totalSets} sets · ${data.totalReps} reps',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: GymTypography.body(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.muted,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        data == null ? '—' : '${data.totalSets}',
                        style: GymTypography.display(
                          fontSize: 38,
                          fontWeight: FontWeight.w700,
                          color: colors.text,
                          height: 1,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'total sets',
                        style: GymTypography.body(
                          fontSize: 14,
                          color: colors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (setsDelta != null) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: (setsDelta.positive ? colors.green : colors.muted)
                          .withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${setsDelta.text} vs last wk',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GymTypography.display(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: setsDelta.positive ? colors.green : colors.muted,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 18),
          WeekActivityChart(
            activity: bars,
            highlightIndex: highlightIndex,
            height: 185,
            showValues: true,
            valueLabels: hasDaily
                ? [for (final d in daily) '${d.sets}']
                : const ['0', '0', '0', '0', '0', '0', '0'],
            labelFontSize: 12,
            barHorizontalMargin: 5,
          ),
        ],
      ),
    );
    if (asSheet) {
      return HomeWidgetDetailSheetScaffold(
        screenKey: const Key('week-activity-detail-screen'),
        backKey: const Key('week-activity-detail-back'),
        scrollKey: const Key('week-activity-detail-scroll'),
        headerLabel: 'This Week Sets',
        child: content,
      );
    }
    return HomeWidgetDetailScaffold(
      screenKey: const Key('week-activity-detail-screen'),
      backKey: const Key('week-activity-detail-back'),
      headerLabel: 'This Week Sets',
      child: content,
    );
  }
}
