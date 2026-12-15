import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../history/progress_repository.dart';
import '../../domain/home_metrics.dart';
import '../widgets/dashboard_components.dart';
import 'detail_scaffold.dart';

/// Enlarged "This Week" detailed sets screen with exact set numbers per day.
class ThisWeekSetsDetailScreen extends StatelessWidget {
  const ThisWeekSetsDetailScreen({
    required this.summary,
    required this.unavailable,
    required this.now,
    super.key,
  });

  final HomeWeeklySummary? summary;
  final bool unavailable;
  final DateTime now;

  static const _fullWeekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final data = summary;
    final bars = buildWeekActivityBars(data);
    final highlightIndex = resolveWeekHighlightIndex(data, now);
    final daily = data?.dailyActivity ?? const <HomeDailyActivity>[];
    final hasDaily = daily.length == 7;
    final maxSets = hasDaily
        ? daily.fold<int>(0, (best, d) => math.max(best, d.sets))
        : 0;
    final activeDays = hasDaily ? daily.where((d) => d.sets > 0).length : 0;
    final setsDelta = data == null
        ? null
        : computeSignedIntDelta(data.totalSets - data.previousTotalSets);

    return HomeWidgetDetailScaffold(
      screenKey: const Key('week-activity-detail-screen'),
      backKey: const Key('week-activity-detail-back'),
      headerLabel: 'This Week Sets',
      child: DashboardCard(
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
                        color:
                            (setsDelta.positive ? colors.green : colors.muted)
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
                          color: setsDelta.positive
                              ? colors.green
                              : colors.muted,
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
            const SizedBox(height: 18),
            Divider(height: 1, color: colors.hairline),
            const SizedBox(height: 14),
            Text(
              'DAILY SET BREAKDOWN',
              style: GymTypography.display(
                fontSize: 11,
                color: colors.muted,
                letterSpacing: 1.4,
              ),
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < 7; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              _DaySetBreakdownRow(
                dayName: _fullWeekdays[i],
                sets: hasDaily ? daily[i].sets : 0,
                reps: hasDaily ? daily[i].reps : 0,
                sessions: hasDaily ? daily[i].sessions : 0,
                maxSets: maxSets,
                isToday: i == highlightIndex,
              ),
            ],
            const SizedBox(height: 16),
            Divider(height: 1, color: colors.hairline),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DetailStatCell(
                    label: 'ACTIVE DAYS',
                    value: '$activeDays / 7',
                  ),
                ),
                Expanded(
                  child: DetailStatCell(
                    label: 'PEAK DAY',
                    value: '$maxSets sets',
                  ),
                ),
                Expanded(
                  child: DetailStatCell(
                    label: 'LAST WEEK',
                    value: data == null
                        ? '—'
                        : '${data.previousTotalSets} sets',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DaySetBreakdownRow extends StatelessWidget {
  const _DaySetBreakdownRow({
    required this.dayName,
    required this.sets,
    required this.reps,
    required this.sessions,
    required this.maxSets,
    required this.isToday,
  });

  final String dayName;
  final int sets;
  final int reps;
  final int sessions;
  final int maxSets;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final hasSets = sets > 0;
    final ratio = maxSets > 0 ? sets / maxSets : 0.0;
    final detailCopy = hasSets || sessions > 0
        ? '$reps reps · $sessions ${sessions == 1 ? 'workout' : 'workouts'}'
        : 'Rest day';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: isToday ? colors.accent.withValues(alpha: 0.08) : colors.fill,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isToday
              ? colors.accent.withValues(alpha: 0.45)
              : colors.hairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        dayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GymTypography.body(
                          fontSize: 13,
                          fontWeight: isToday
                              ? FontWeight.w700
                              : FontWeight.w600,
                          color: isToday ? colors.accent : colors.text,
                        ),
                      ),
                    ),
                    if (isToday) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colors.accent.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'TODAY',
                          style: GymTypography.display(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: colors.accent,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$sets ${sets == 1 ? 'set' : 'sets'}',
                style: GymTypography.display(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: hasSets ? colors.text : colors.muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 5,
                    color: isToday
                        ? colors.accent
                        : colors.accent.withValues(alpha: 0.7),
                    backgroundColor: colors.track,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  detailCopy,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: GymTypography.body(fontSize: 11, color: colors.muted),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
