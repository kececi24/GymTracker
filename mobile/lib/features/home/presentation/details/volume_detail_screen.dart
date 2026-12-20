import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/formatters/compact_volume.dart';
import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/dashboard_components.dart';
import '../../../../core/widgets/detail_scaffold.dart';
import '../../../progress/domain/home_summary_models.dart';
import '../../domain/home_metrics.dart';
import '../widgets/volume_trend_painter.dart';

/// Enlarged Training Volume / Bodyweight 8-week trend screen.
///
/// Features a zero-anchored baseline with Y-axis value labels, real
/// Monday–Sunday week ranges, interactive week selection updating the hero
/// metric and breakdown (volume, workouts, sets + open workouts), and an
/// explicit toggle between training volume and bodyweight repetitions.
class VolumeDetailScreen extends StatefulWidget {
  const VolumeDetailScreen({
    required this.summary,
    required this.unavailable,
    this.now,
    this.onOpenWorkouts,
    this.asSheet = false,
    this.imperial = false,
    super.key,
  });

  final HomeWeeklySummary? summary;
  final bool unavailable;
  final DateTime? now;
  final VoidCallback? onOpenWorkouts;
  final bool asSheet;
  final bool imperial;

  @override
  State<VolumeDetailScreen> createState() => _VolumeDetailScreenState();
}

class _VolumeDetailScreenState extends State<VolumeDetailScreen> {
  int? _selectedIndex;
  VolumeMetricMode _mode = VolumeMetricMode.resistance;

  String _formatValue(double value, VolumeMetricMode mode) {
    if (mode == VolumeMetricMode.bodyweight) return '${value.round()}';
    return formatCompactVolume(value);
  }

  Widget _modeChip(
    BuildContext context, {
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final colors = context.gym;
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: key,
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected
                    ? colors.accent.withValues(alpha: 0.16)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                border: selected
                    ? Border.all(color: colors.accent.withValues(alpha: 0.5))
                    : null,
              ),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: GymTypography.display(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: selected ? colors.accent : colors.muted,
                  letterSpacing: 0.4,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final data = widget.summary;
    final metrics = VolumeTrendMetrics.fromSummary(
      data,
      mode: _mode,
      imperial: widget.imperial,
    );
    final weeks = resolveWeeklyTrendPoints(data, now: widget.now);
    final trend = [
      for (final week in weeks) week.valueFor(_mode, imperial: widget.imperial),
    ];
    final hasTrend = trend.isNotEmpty && trend.any((v) => v > 0);
    final selectedIdx = weeks.isEmpty
        ? null
        : (_selectedIndex ?? (weeks.length - 1)).clamp(0, weeks.length - 1);
    final selectedWeek = selectedIdx == null ? null : weeks[selectedIdx];
    final isCurrentWeekSelected =
        selectedIdx != null && selectedIdx == weeks.length - 1;
    final selectedRaw = selectedIdx == null
        ? metrics.currentRaw
        : trend[selectedIdx];
    final selectedRangeLabel = selectedWeek == null
        ? null
        : formatWeekRange(selectedWeek.startDate);
    final maxVal = hasTrend ? trend.reduce(math.max) : 0.0;

    // Pick 4 evenly spaced real start-date tick labels so 8 weeks fit cleanly.
    final axisIndices = weeks.length >= 4
        ? [0, 2, 5, weeks.length - 1]
        : [for (var i = 0; i < weeks.length; i++) i];

    final content = DashboardCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: colors.fill,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: colors.hairline),
            ),
            child: Row(
              children: [
                _modeChip(
                  context,
                  key: const Key('volume-mode-resistance'),
                  label: 'Volume',
                  selected: _mode == VolumeMetricMode.resistance,
                  onTap: () =>
                      setState(() => _mode = VolumeMetricMode.resistance),
                ),
                const SizedBox(width: 4),
                _modeChip(
                  context,
                  key: const Key('volume-mode-bodyweight'),
                  label: 'Bodyweight',
                  selected: _mode == VolumeMetricMode.bodyweight,
                  onTap: () =>
                      setState(() => _mode = VolumeMetricMode.bodyweight),
                ),
              ],
            ),
          ),
          if (_mode == VolumeMetricMode.resistance &&
              metrics.hasOnlyBodyweightActivity) ...[
            const SizedBox(height: 10),
            Container(
              key: const Key('volume-bodyweight-notice'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: colors.electric.withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: colors.electric.withValues(alpha: 0.3),
                ),
              ),
              child: Text(
                'No weighted sets. Try Bodyweight.',
                style: GymTypography.body(fontSize: 11.5, color: colors.text),
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (selectedRangeLabel != null) ...[
            Text(
              isCurrentWeekSelected
                  ? 'THIS WEEK · ${selectedRangeLabel.toUpperCase()}'
                  : selectedRangeLabel.toUpperCase(),
              key: const Key('volume-selected-week-range'),
              style: GymTypography.display(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: colors.accent,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 4),
          ],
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
                        data == null ? '—' : _formatValue(selectedRaw, _mode),
                        key: const Key('volume-hero-value'),
                        style: GymTypography.display(
                          fontSize: 40,
                          fontWeight: FontWeight.w700,
                          color: colors.text,
                          height: 1,
                        ),
                      ),
                      if (data != null) ...[
                        const SizedBox(width: 6),
                        Text(
                          metrics.unit,
                          style: GymTypography.body(
                            fontSize: 15,
                            color: colors.muted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (data == null && widget.unavailable)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text(
                  'Training volume trend unavailable.',
                  style: GymTypography.body(fontSize: 13, color: colors.muted),
                ),
              ),
            )
          else ...[
            SizedBox(
              height: 205,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 42,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10, bottom: 6),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            hasTrend ? _formatValue(maxVal, _mode) : '—',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GymTypography.body(
                              fontSize: 10,
                              color: colors.muted,
                            ),
                          ),
                          Text(
                            hasTrend ? _formatValue(maxVal / 2, _mode) : '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GymTypography.body(
                              fontSize: 10,
                              color: colors.muted,
                            ),
                          ),
                          Text(
                            '0',
                            key: const Key('volume-y-axis-zero'),
                            style: GymTypography.body(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: colors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) => GestureDetector(
                        key: const Key('volume-chart-gesture'),
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (details) {
                          if (trend.length <= 1 || constraints.maxWidth <= 0) {
                            return;
                          }
                          const pad = 10.0;
                          final usable = math.max(
                            1.0,
                            constraints.maxWidth - pad * 2,
                          );
                          final rel =
                              ((details.localPosition.dx - pad) / usable).clamp(
                                0.0,
                                1.0,
                              );
                          final idx = (rel * (trend.length - 1)).round();
                          setState(() => _selectedIndex = idx);
                        },
                        child: CustomPaint(
                          painter: VolumeTrendPainter(
                            values: trend,
                            lineColor: colors.accent,
                            fillTop: colors.accent.withValues(alpha: .30),
                            fillBottom: colors.accent.withValues(alpha: .02),
                            baselineColor: colors.hairline,
                            strokeWidth: 3,
                            showGrid: true,
                            showPoints: true,
                            pointFillColor: colors.card,
                            selectedIndex: selectedIdx,
                            topPadding: 16,
                            bottomPadding: 12,
                            horizontalPadding: 10,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (weeks.isNotEmpty) ...[
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(left: 50),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var i = 0; i < axisIndices.length; i++)
                      Flexible(
                        child: Text(
                          formatShortWeekDate(weeks[axisIndices[i]].startDate),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: i == 0
                              ? TextAlign.left
                              : i == axisIndices.length - 1
                              ? TextAlign.right
                              : TextAlign.center,
                          style: GymTypography.body(
                            fontSize: 10,
                            fontWeight: axisIndices[i] == selectedIdx
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: axisIndices[i] == selectedIdx
                                ? colors.accent
                                : colors.muted,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
          if (selectedWeek != null) ...[
            const SizedBox(height: 16),
            Column(
              key: const Key('volume-selected-week-breakdown'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (selectedWeek.sessions != null || selectedWeek.sets != null)
                  Text(
                    '${selectedWeek.sessions ?? '-'} '
                    '${selectedWeek.sessions == 1 ? 'workout' : 'workouts'}, '
                    '${selectedWeek.sets ?? '-'} sets',
                    style: GymTypography.body(
                      fontSize: 12,
                      color: colors.muted,
                    ),
                  ),
                if (widget.onOpenWorkouts != null) ...[
                  const SizedBox(height: 12),
                  FilledButton(
                    key: const Key('volume-detail-open-workouts'),
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onOpenWorkouts?.call();
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.accent,
                      foregroundColor: Colors.white,
                      shape: const StadiumBorder(),
                      elevation: 0,
                      minimumSize: const Size(48, 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                    ),
                    child: Text(
                      'VIEW WORKOUTS',
                      textAlign: TextAlign.center,
                      style: GymTypography.display(
                        fontSize: 13,
                        color: Colors.white,
                        letterSpacing: .6,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
    if (widget.asSheet) {
      return HomeWidgetDetailSheetScaffold(
        screenKey: const Key('volume-detail-screen'),
        backKey: const Key('volume-detail-back'),
        scrollKey: const Key('volume-detail-scroll'),
        headerLabel: metrics.title,
        child: content,
      );
    }
    return HomeWidgetDetailScaffold(
      screenKey: const Key('volume-detail-screen'),
      backKey: const Key('volume-detail-back'),
      headerLabel: metrics.title,
      child: content,
    );
  }
}
