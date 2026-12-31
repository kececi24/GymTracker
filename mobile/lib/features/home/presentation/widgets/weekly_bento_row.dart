import 'package:flutter/material.dart';

import '../../../../shared/widgets/gymvia/gymvia_card.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../progress/domain/home_summary_models.dart';
import '../../domain/home_metrics.dart';
import 'home_widget_zoom_route.dart';
import 'volume_trend_painter.dart';

/// Two side-by-side half-width Bento cards inspired by the reference layout:
/// Left: 8-week Volume trend with smooth area curve.
/// Right: This week's Workouts, Total Sets, and Reps with vs.-last-week deltas.
class WeeklyBentoRow extends StatelessWidget {
  const WeeklyBentoRow({
    required this.summary,
    required this.unavailable,
    this.imperial = false,
    this.onOpenVolume,
    this.onOpenTrainingOutput,
    this.onOpenProgress,
    super.key,
  });

  final HomeWeeklySummary? summary;
  final bool unavailable;
  final bool imperial;
  final ValueChanged<Rect?>? onOpenVolume;
  final ValueChanged<Rect?>? onOpenTrainingOutput;
  final VoidCallback? onOpenProgress;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final data = summary;
    final volume = VolumeTrendMetrics.fromSummary(data, imperial: imperial);

    final sessionsDelta = data == null
        ? null
        : computeSignedIntDelta(data.sessions - data.previousSessions);
    final setsDelta = data == null
        ? null
        : computeSignedIntDelta(data.totalSets - data.previousTotalSets);

    final stacked = MediaQuery.textScalerOf(context).scale(1) >= 1.5;

    final volumeCard = Builder(
      builder: (cardContext) => GymViaCard(
        key: const Key('home-volume-card'),
        onTap: () {
          if (onOpenVolume != null) {
            onOpenVolume!(captureWidgetRect(cardContext));
          } else {
            onOpenProgress?.call();
          }
        },
        semanticLabel: 'Open volume trend details',
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.fitness_center_rounded,
                  size: 14,
                  color: colors.muted,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    volume.title,
                    overflow: TextOverflow.ellipsis,
                    style: GymTypography.body(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colors.text,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              volume.hasOnlyBodyweightActivity
                  ? 'No weighted sets · ${volume.bodyweightRepsThisWeek} bw reps'
                  : '8-week trend',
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
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          volume.valueText,
                          style: GymTypography.display(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: colors.text,
                            height: 1,
                          ),
                        ),
                        if (volume.unit.isNotEmpty) ...[
                          const SizedBox(width: 3),
                          Text(
                            volume.unit,
                            style: GymTypography.body(
                              fontSize: 11,
                              color: colors.muted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (volume.delta != null) ...[
                  const SizedBox(width: 4),
                  Text(
                    volume.delta!.text,
                    style: GymTypography.body(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: volume.delta!.positive
                          ? colors.green
                          : colors.accent,
                    ),
                  ),
                ],
              ],
            ),
            if (!stacked) const Spacer(),
            const SizedBox(height: 8),
            SizedBox(
              height: 54,
              width: double.infinity,
              child: CustomPaint(
                painter: VolumeTrendPainter(
                  values: volume.trendValues,
                  lineColor: colors.accent,
                  fillTop: colors.accent.withValues(alpha: .28),
                  fillBottom: colors.accent.withValues(alpha: .02),
                  baselineColor: colors.hairline,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    final kpiCard = Builder(
      builder: (cardContext) => GymViaCard(
        key: const Key('home-kpi-card'),
        onTap: () {
          if (onOpenTrainingOutput != null) {
            onOpenTrainingOutput!(captureWidgetRect(cardContext));
          } else {
            onOpenProgress?.call();
          }
        },
        semanticLabel: 'Open weekly training output details',
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.bolt_rounded, size: 14, color: colors.accent),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'This week',
                    overflow: TextOverflow.ellipsis,
                    style: GymTypography.body(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colors.text,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              'Training output',
              style: GymTypography.body(fontSize: 10, color: colors.muted),
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  data == null ? '—' : '${data.sessions}',
                  style: GymTypography.display(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: colors.text,
                    height: 1,
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    data?.sessions == 1 ? 'workout' : 'workouts',
                    overflow: TextOverflow.ellipsis,
                    style: GymTypography.body(
                      fontSize: 11,
                      color: colors.muted,
                    ),
                  ),
                ),
                if (sessionsDelta != null)
                  Text(
                    sessionsDelta.text,
                    style: GymTypography.body(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: sessionsDelta.positive
                          ? colors.green
                          : colors.muted,
                    ),
                  ),
              ],
            ),
            if (!stacked) const Spacer(),
            if (data != null && data.dailyActivity.length == 7) ...[
              const SizedBox(height: 6),
              Semantics(
                label:
                    'Weekly sets: ${data.dailyActivity.map((d) => "${d.label}: ${d.sets}").join(", ")}',
                child: SizedBox(
                  height: 15,
                  child: Row(
                    key: const Key('home-bento-week-bars'),
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final bar in buildWeekActivityBars(data))
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Container(
                              height: bar.percent == 0
                                  ? 1
                                  : 15 * bar.percent / 100,
                              decoration: BoxDecoration(
                                color: bar.percent == 0
                                    ? colors.hairline
                                    : colors.accent,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            _CompactKpiRow(
              label: 'Sets',
              value: data == null ? '—' : '${data.totalSets}',
              delta: setsDelta,
            ),
            const SizedBox(height: 6),
            _CompactKpiRow(
              label: 'Reps',
              value: data == null ? '—' : '${data.totalReps}',
              delta: data == null
                  ? null
                  : computePercentDelta(
                      data.totalReps.toDouble(),
                      data.previousTotalReps.toDouble(),
                    ),
            ),
            if (data == null && unavailable) ...[
              const SizedBox(height: 4),
              Text(
                'Unavailable',
                style: GymTypography.body(fontSize: 10, color: colors.muted),
              ),
            ],
          ],
        ),
      ),
    );

    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [volumeCard, const SizedBox(height: 12), kpiCard],
      );
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: volumeCard),
          const SizedBox(width: 12),
          Expanded(child: kpiCard),
        ],
      ),
    );
  }
}

class _CompactKpiRow extends StatelessWidget {
  const _CompactKpiRow({required this.label, required this.value, this.delta});

  final String label;
  final String value;
  final HomeMetricDelta? delta;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Row(
      children: [
        Text(
          label,
          style: GymTypography.body(fontSize: 11, color: colors.muted),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  value,
                  style: GymTypography.display(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: colors.text,
                  ),
                ),
                if (delta != null) ...[
                  const SizedBox(width: 5),
                  Text(
                    delta!.text,
                    style: GymTypography.body(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: delta!.positive ? colors.green : colors.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
