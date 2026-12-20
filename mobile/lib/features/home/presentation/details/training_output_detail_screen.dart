import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/dashboard_components.dart';
import '../../../../core/widgets/detail_scaffold.dart';
import '../../../progress/domain/home_summary_models.dart';
import '../../domain/home_metrics.dart';

/// Enlarged "This week — Training output" detail screen.
class TrainingOutputDetailScreen extends StatelessWidget {
  const TrainingOutputDetailScreen({
    required this.summary,
    required this.unavailable,
    this.asSheet = false,
    super.key,
  });

  final HomeWeeklySummary? summary;
  final bool unavailable;
  final bool asSheet;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final data = summary;
    final sessionsDelta = data == null
        ? null
        : computeSignedIntDelta(data.sessions - data.previousSessions);
    final setsDelta = data == null
        ? null
        : computeSignedIntDelta(data.totalSets - data.previousTotalSets);
    final repsDelta = data == null
        ? null
        : computePercentDelta(
            data.totalReps.toDouble(),
            data.previousTotalReps.toDouble(),
          );
    final avgSetsPerWorkout = data != null && data.sessions > 0
        ? (data.totalSets / data.sessions).toStringAsFixed(1)
        : '—';
    final avgRepsPerSet = data != null && data.totalSets > 0
        ? (data.totalReps / data.totalSets).toStringAsFixed(1)
        : '—';

    final content = DashboardCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.bolt_rounded, size: 18, color: colors.accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'This week',
                  style: GymTypography.body(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: colors.text,
                  ),
                ),
              ),
              if (sessionsDelta != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color:
                        (sessionsDelta.positive ? colors.green : colors.muted)
                            .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    sessionsDelta.text,
                    style: GymTypography.display(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: sessionsDelta.positive
                          ? colors.green
                          : colors.muted,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'Training output',
            style: GymTypography.body(fontSize: 12, color: colors.muted),
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                data == null ? '—' : '${data.sessions}',
                style: GymTypography.display(
                  fontSize: 46,
                  fontWeight: FontWeight.w700,
                  color: colors.text,
                  height: 1,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  data?.sessions == 1 ? 'workout' : 'workouts',
                  style: GymTypography.body(fontSize: 16, color: colors.muted),
                ),
              ),
            ],
          ),
          if (data == null && unavailable) ...[
            const SizedBox(height: 16),
            Text(
              'Weekly training output is currently unavailable.',
              style: GymTypography.body(fontSize: 13, color: colors.muted),
            ),
          ] else ...[
            const SizedBox(height: 22),
            _OutputComparisonMetric(
              label: 'Workouts',
              current: data?.sessions ?? 0,
              previous: data?.previousSessions ?? 0,
              delta: sessionsDelta,
              barColor: colors.accent,
            ),
            const SizedBox(height: 16),
            _OutputComparisonMetric(
              label: 'Sets',
              current: data?.totalSets ?? 0,
              previous: data?.previousTotalSets ?? 0,
              delta: setsDelta,
              barColor: colors.electric,
            ),
            const SizedBox(height: 16),
            _OutputComparisonMetric(
              label: 'Reps',
              current: data?.totalReps ?? 0,
              previous: data?.previousTotalReps ?? 0,
              delta: repsDelta,
              barColor: colors.green,
            ),
            const SizedBox(height: 20),
            Divider(height: 1, color: colors.hairline),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: DetailStatCell(
                    label: 'AVG SETS / WORKOUT',
                    value: avgSetsPerWorkout,
                  ),
                ),
                Expanded(
                  child: DetailStatCell(
                    label: 'AVG REPS / SET',
                    value: avgRepsPerSet,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
    if (asSheet) {
      return HomeWidgetDetailSheetScaffold(
        screenKey: const Key('training-output-detail-screen'),
        backKey: const Key('training-output-detail-back'),
        scrollKey: const Key('training-output-detail-scroll'),
        headerLabel: 'Training Output',
        child: content,
      );
    }
    return HomeWidgetDetailScaffold(
      screenKey: const Key('training-output-detail-screen'),
      backKey: const Key('training-output-detail-back'),
      headerLabel: 'Training Output',
      child: content,
    );
  }
}

class _OutputComparisonMetric extends StatelessWidget {
  const _OutputComparisonMetric({
    required this.label,
    required this.current,
    required this.previous,
    required this.delta,
    required this.barColor,
  });

  final String label;
  final int current;
  final int previous;
  final HomeMetricDelta? delta;
  final Color barColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final maxValue = math.max(1, math.max(current, previous));
    final currentFrac = current / maxValue;
    final previousFrac = previous / maxValue;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: GymTypography.body(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colors.text,
              ),
            ),
            const Spacer(),
            Text(
              '$current',
              style: GymTypography.display(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: colors.text,
              ),
            ),
            if (delta != null) ...[
              const SizedBox(width: 6),
              Text(
                delta!.text,
                style: GymTypography.body(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: delta!.positive ? colors.green : colors.muted,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: currentFrac,
            minHeight: 7,
            color: barColor,
            backgroundColor: colors.track,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: previousFrac,
                  minHeight: 4,
                  color: colors.muted.withValues(alpha: 0.45),
                  backgroundColor: colors.track,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                'Last week: $previous',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GymTypography.body(fontSize: 11, color: colors.muted),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
