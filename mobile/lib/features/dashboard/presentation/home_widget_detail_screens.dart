import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/gym_theme.dart';
import '../../../core/theme/gym_typography.dart';
import '../../history/progress_repository.dart';
import '../../onboarding/data/onboarding_options.dart';
import '../domain/home_models.dart';
import 'widgets/body_map_visual.dart';
import 'widgets/dashboard_components.dart';
import 'widgets/home_bento_cards.dart';

/// Shared scaffold for all four enlarged Home widget detail screens.
///
/// Uses the app's default scaffold background (`Theme.of(context).scaffoldBackgroundColor`),
/// a top-left back button (`>= 48x48`), and a vertically & horizontally centered
/// scrollable container so compact screens and large text scales never overflow.
class _HomeWidgetDetailScaffold extends StatelessWidget {
  const _HomeWidgetDetailScaffold({
    required this.screenKey,
    required this.backKey,
    required this.headerLabel,
    required this.child,
  });

  final Key screenKey;
  final Key backKey;
  final String headerLabel;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Scaffold(
      key: screenKey,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 4),
              child: Row(
                children: [
                  IconButton(
                    key: backKey,
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: 'Back to home',
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    icon: const Icon(Icons.chevron_left),
                    color: colors.text,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      headerLabel.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GymTypography.display(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: colors.muted,
                        letterSpacing: 1.6,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: math.max(0, constraints.maxHeight - 36),
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: child,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 1. Enlarged Training Volume / Bodyweight 8-week trend screen.
///
/// Features a zero-anchored baseline with Y-axis value labels, real
/// Monday–Sunday week ranges, interactive week selection updating the hero
/// metric and breakdown (volume, workouts, sets + open workouts), and an
/// explicit toggle between Training volume (kg-reps) and Bodyweight (reps).
class VolumeDetailScreen extends StatefulWidget {
  const VolumeDetailScreen({
    required this.summary,
    required this.unavailable,
    this.now,
    this.onOpenWorkouts,
    super.key,
  });

  final HomeWeeklySummary? summary;
  final bool unavailable;
  final DateTime? now;
  final VoidCallback? onOpenWorkouts;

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

  String _unitFor(VolumeMetricMode mode) =>
      mode == VolumeMetricMode.bodyweight ? 'bw reps' : 'kg-reps';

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
    final metrics = VolumeTrendMetrics.fromSummary(data, mode: _mode);
    final weeks = resolveWeeklyTrendPoints(data, now: widget.now);
    final trend = [for (final w in weeks) w.valueFor(_mode)];
    final hasTrend = trend.isNotEmpty && trend.any((v) => v > 0);
    final selectedIdx = weeks.isEmpty
        ? null
        : (_selectedIndex ?? (weeks.length - 1)).clamp(0, weeks.length - 1);
    final selectedWeek = selectedIdx == null ? null : weeks[selectedIdx];
    final isCurrentWeekSelected =
        selectedIdx != null && selectedIdx == weeks.length - 1;
    final selectedRaw = selectedWeek?.valueFor(_mode) ?? metrics.currentRaw;
    final selectedRangeLabel = selectedWeek == null
        ? null
        : formatWeekRange(selectedWeek.startDate);
    final maxVal = hasTrend ? trend.reduce(math.max) : 0.0;

    // Pick 4 evenly spaced real start-date tick labels so 8 weeks fit cleanly.
    final axisIndices = weeks.length >= 4
        ? [0, 2, 5, weeks.length - 1]
        : [for (var i = 0; i < weeks.length; i++) i];

    return _HomeWidgetDetailScaffold(
      screenKey: const Key('volume-detail-screen'),
      backKey: const Key('volume-detail-back'),
      headerLabel: metrics.title,
      child: DashboardCard(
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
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
                            _unitFor(_mode),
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
                    style: GymTypography.body(
                      fontSize: 13,
                      color: colors.muted,
                    ),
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
                            if (trend.length <= 1 ||
                                constraints.maxWidth <= 0) {
                              return;
                            }
                            const pad = 10.0;
                            final usable = math.max(
                              1.0,
                              constraints.maxWidth - pad * 2,
                            );
                            final rel =
                                ((details.localPosition.dx - pad) / usable)
                                    .clamp(0.0, 1.0);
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
                            formatShortWeekDate(
                              weeks[axisIndices[i]].startDate,
                            ),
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
                  if (selectedWeek.sessions != null ||
                      selectedWeek.sets != null)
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
                    OutlinedButton.icon(
                      key: const Key('volume-detail-open-workouts'),
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.onOpenWorkouts?.call();
                      },
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        foregroundColor: colors.accent,
                        side: BorderSide(
                          color: colors.accent.withValues(alpha: 0.45),
                        ),
                      ),
                      icon: const Icon(Icons.history_rounded, size: 17),
                      label: const Text('VIEW WORKOUTS'),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 2. Enlarged "This week — Training output" detail screen.
class TrainingOutputDetailScreen extends StatelessWidget {
  const TrainingOutputDetailScreen({
    required this.summary,
    required this.unavailable,
    super.key,
  });

  final HomeWeeklySummary? summary;
  final bool unavailable;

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

    return _HomeWidgetDetailScaffold(
      screenKey: const Key('training-output-detail-screen'),
      backKey: const Key('training-output-detail-back'),
      headerLabel: 'Training Output',
      child: DashboardCard(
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
                    style: GymTypography.body(
                      fontSize: 16,
                      color: colors.muted,
                    ),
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
                    child: _DetailStatCell(
                      label: 'AVG SETS / WORKOUT',
                      value: avgSetsPerWorkout,
                    ),
                  ),
                  Expanded(
                    child: _DetailStatCell(
                      label: 'AVG REPS / SET',
                      value: avgRepsPerSet,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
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

/// 3. Enlarged "This Week" detailed sets screen with exact set numbers per day.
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

    return _HomeWidgetDetailScaffold(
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
                  child: _DetailStatCell(
                    label: 'ACTIVE DAYS',
                    value: '$activeDays / 7',
                  ),
                ),
                Expanded(
                  child: _DetailStatCell(
                    label: 'PEAK DAY',
                    value: '$maxSets sets',
                  ),
                ),
                Expanded(
                  child: _DetailStatCell(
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

/// 4. Enlarged "Day N of 30" / "Last 30 Days" consistency detail screen.
class Last30DaysDetailScreen extends StatelessWidget {
  const Last30DaysDetailScreen({
    required this.consistency,
    required this.unavailable,
    this.accountCreatedAtUtc,
    this.now,
    super.key,
  });

  final HomeConsistency? consistency;
  final bool unavailable;
  final DateTime? accountCreatedAtUtc;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final data = consistency;
    final window = resolveConsistencyWindow(
      data,
      accountCreatedAtUtc: accountCreatedAtUtc,
      now: now,
    );

    return _HomeWidgetDetailScaffold(
      screenKey: const Key('consistency-detail-screen'),
      backKey: const Key('consistency-detail-back'),
      headerLabel: window.headerLabel,
      child: DashboardCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    window.headerLabel,
                    key: const Key('consistency-detail-header-label'),
                    style: GymTypography.display(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: colors.text,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
                Text(
                  data == null
                      ? (unavailable ? 'Unavailable' : 'Loading…')
                      : '${window.activeDays}/${window.days.length} active · ${data.sessionsThisWeek}/wk',
                  style: GymTypography.body(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.muted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              window.isColdStart
                  ? 'Day ${window.daysSinceStart} of your first 30 days — building from Day 1.'
                  : 'Rolling 30-day workout consistency.',
              style: GymTypography.body(fontSize: 12, color: colors.muted),
            ),
            const SizedBox(height: 18),
            ConsistencyPillGrid(
              window: window,
              pillHeight: 34,
              rowSpacing: 10,
              colSpacing: 6,
              showDayLabels: true,
              now: now,
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                _LegendDot(color: colors.accent, label: 'Trained'),
                _LegendDot(
                  color: colors.fill,
                  borderColor: colors.hairline,
                  label: 'Rest',
                ),
                _LegendDot(
                  color: colors.fill,
                  borderColor: colors.electric,
                  label: 'Today',
                ),
              ],
            ),
            const SizedBox(height: 18),
            Divider(height: 1, color: colors.hairline),
            const SizedBox(height: 16),
            Row(
              children: [
                Icon(
                  Icons.local_fire_department_rounded,
                  color: colors.accent,
                  size: 36,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        data == null
                            ? '—'
                            : '${data.currentStreakDays} day streak',
                        style: GymTypography.display(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: colors.text,
                        ),
                      ),
                      Text(
                        data == null
                            ? 'Workout streak & weekly consistency'
                            : 'This week: ${data.sessionsThisWeek} · Last week: ${data.sessionsLastWeek}',
                        style: GymTypography.body(
                          fontSize: 12,
                          color: colors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (data != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: colors.accent.withValues(alpha: .14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'BEST: ${data.bestStreakDays}',
                      style: GymTypography.display(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: colors.accent,
                        letterSpacing: .6,
                      ),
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

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.color,
    required this.label,
    this.borderColor,
  });

  final Color color;
  final Color? borderColor;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: borderColor == null
                ? null
                : Border.all(color: borderColor!, width: 1.5),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: GymTypography.body(fontSize: 11, color: colors.muted),
        ),
      ],
    );
  }
}

class _DetailStatCell extends StatelessWidget {
  const _DetailStatCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GymTypography.display(
            fontSize: 10,
            color: colors.muted,
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GymTypography.display(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: colors.text,
          ),
        ),
      ],
    );
  }
}

double? _computeBmi(num? heightCm, num? weightKg) {
  if (heightCm == null || weightKg == null) return null;
  final meters = heightCm.toDouble() / 100.0;
  final kg = weightKg.toDouble();
  if (meters <= 0 || kg <= 0) return null;
  return kg / (meters * meters);
}

String _bmiCategory(double bmi) {
  if (bmi < 18.5) return 'Underweight';
  if (bmi < 25.0) return 'Normal';
  if (bmi < 30.0) return 'Overweight';
  return 'Obese';
}

/// 5. Enlarged Height measurement detail screen opened from `MuscleMapScreen`.
class HeightDetailScreen extends StatelessWidget {
  const HeightDetailScreen({
    required this.heightCm,
    required this.imperial,
    this.weightKg,
    this.profileName,
    super.key,
  });

  final num? heightCm;
  final num? weightKg;
  final bool imperial;
  final String? profileName;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final hasHeight = heightCm != null && heightCm! > 0;
    final bmi = _computeBmi(heightCm, weightKg);
    final minCm = hasHeight
        ? math.min(140.0, heightCm!.toDouble() - 10)
        : 140.0;
    final maxCm = hasHeight
        ? math.max(210.0, heightCm!.toDouble() + 10)
        : 210.0;
    final normalized = hasHeight
        ? ((heightCm!.toDouble() - minCm) / math.max(1.0, maxCm - minCm)).clamp(
            0.0,
            1.0,
          )
        : null;
    final scaleLabels = imperial
        ? const ["4'7\"", "5'3\"", "5'11\"", "6'7\"", "6'11\""]
        : const ['140', '158', '175', '193', '210 cm'];

    return _HomeWidgetDetailScaffold(
      screenKey: const Key('height-detail-screen'),
      backKey: const Key('height-detail-back'),
      headerLabel: 'Height',
      child: DashboardCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.height_rounded, size: 18, color: colors.accent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Height',
                    style: GymTypography.body(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: colors.text,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    imperial ? 'IMPERIAL' : 'METRIC',
                    style: GymTypography.display(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: colors.accent,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              profileName?.trim().isNotEmpty == true
                  ? '${profileName!.trim()} · Body measurement'
                  : 'Body measurement',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GymTypography.body(fontSize: 12, color: colors.muted),
            ),
            const SizedBox(height: 22),
            Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  displayHeight(heightCm, imperial: imperial),
                  key: const Key('height-detail-value'),
                  style: GymTypography.display(
                    fontSize: 44,
                    fontWeight: FontWeight.w700,
                    color: colors.text,
                    height: 1.05,
                  ),
                ),
              ),
            ),
            if (!hasHeight) ...[
              const SizedBox(height: 6),
              Center(
                child: Text(
                  'Add your height in Profile to see your scale marker.',
                  textAlign: TextAlign.center,
                  style: GymTypography.body(fontSize: 12, color: colors.muted),
                ),
              ),
            ],
            const SizedBox(height: 22),
            SizedBox(
              height: 76,
              width: double.infinity,
              child: CustomPaint(
                painter: _MeasurementScalePainter(
                  normalizedValue: normalized,
                  accentColor: colors.accent,
                  tickColor: colors.muted.withValues(alpha: 0.4),
                  trackColor: colors.fill,
                  borderColor: colors.hairline,
                  cardColor: colors.card,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                for (var i = 0; i < scaleLabels.length; i++)
                  Expanded(
                    child: Text(
                      scaleLabels[i],
                      textAlign: i == 0
                          ? TextAlign.left
                          : i == scaleLabels.length - 1
                          ? TextAlign.right
                          : TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GymTypography.body(
                        fontSize: 10,
                        color: colors.muted,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Divider(height: 1, color: colors.hairline),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _DetailStatCell(
                    label: 'METRIC',
                    value: hasHeight
                        ? displayHeight(heightCm, imperial: false)
                        : '—',
                  ),
                ),
                Expanded(
                  child: _DetailStatCell(
                    label: 'IMPERIAL',
                    value: hasHeight
                        ? displayHeight(heightCm, imperial: true)
                        : '—',
                  ),
                ),
                Expanded(
                  child: _DetailStatCell(
                    label: 'BMI',
                    value: bmi == null ? '—' : bmi.toStringAsFixed(1),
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

/// 6. Enlarged Weight measurement detail screen opened from `MuscleMapScreen`.
class WeightDetailScreen extends StatelessWidget {
  const WeightDetailScreen({
    required this.weightKg,
    required this.imperial,
    this.heightCm,
    this.profileName,
    super.key,
  });

  final num? weightKg;
  final num? heightCm;
  final bool imperial;
  final String? profileName;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final hasWeight = weightKg != null && weightKg! > 0;
    final bmi = _computeBmi(heightCm, weightKg);
    final minKg = hasWeight ? math.min(40.0, weightKg!.toDouble() - 10) : 40.0;
    final maxKg = hasWeight
        ? math.max(140.0, weightKg!.toDouble() + 10)
        : 140.0;
    final normalized = hasWeight
        ? ((weightKg!.toDouble() - minKg) / math.max(1.0, maxKg - minKg)).clamp(
            0.0,
            1.0,
          )
        : null;
    final scaleLabels = imperial
        ? const ['90', '145', '200', '255', '310 lb']
        : const ['40', '65', '90', '115', '140 kg'];

    return _HomeWidgetDetailScaffold(
      screenKey: const Key('weight-detail-screen'),
      backKey: const Key('weight-detail-back'),
      headerLabel: 'Weight',
      child: DashboardCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.monitor_weight_outlined,
                  size: 18,
                  color: colors.accent,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Weight',
                    style: GymTypography.body(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: colors.text,
                    ),
                  ),
                ),
                if (bmi != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: colors.accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _bmiCategory(bmi).toUpperCase(),
                      style: GymTypography.display(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: colors.accent,
                        letterSpacing: 0.8,
                      ),
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: colors.accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      imperial ? 'IMPERIAL' : 'METRIC',
                      style: GymTypography.display(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: colors.accent,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              profileName?.trim().isNotEmpty == true
                  ? '${profileName!.trim()} · Body measurement'
                  : 'Body measurement',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GymTypography.body(fontSize: 12, color: colors.muted),
            ),
            const SizedBox(height: 22),
            Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  displayWeight(weightKg, imperial: imperial),
                  key: const Key('weight-detail-value'),
                  style: GymTypography.display(
                    fontSize: 44,
                    fontWeight: FontWeight.w700,
                    color: colors.text,
                    height: 1.05,
                  ),
                ),
              ),
            ),
            if (!hasWeight) ...[
              const SizedBox(height: 6),
              Center(
                child: Text(
                  'Add your weight in Profile to see your scale marker.',
                  textAlign: TextAlign.center,
                  style: GymTypography.body(fontSize: 12, color: colors.muted),
                ),
              ),
            ],
            const SizedBox(height: 22),
            SizedBox(
              height: 76,
              width: double.infinity,
              child: CustomPaint(
                painter: _MeasurementScalePainter(
                  normalizedValue: normalized,
                  accentColor: colors.accent,
                  tickColor: colors.muted.withValues(alpha: 0.4),
                  trackColor: colors.fill,
                  borderColor: colors.hairline,
                  cardColor: colors.card,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                for (var i = 0; i < scaleLabels.length; i++)
                  Expanded(
                    child: Text(
                      scaleLabels[i],
                      textAlign: i == 0
                          ? TextAlign.left
                          : i == scaleLabels.length - 1
                          ? TextAlign.right
                          : TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GymTypography.body(
                        fontSize: 10,
                        color: colors.muted,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Divider(height: 1, color: colors.hairline),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _DetailStatCell(
                    label: 'METRIC',
                    value: hasWeight
                        ? displayWeight(weightKg, imperial: false)
                        : '—',
                  ),
                ),
                Expanded(
                  child: _DetailStatCell(
                    label: 'IMPERIAL',
                    value: hasWeight
                        ? displayWeight(weightKg, imperial: true)
                        : '—',
                  ),
                ),
                Expanded(
                  child: _DetailStatCell(
                    label: 'BMI',
                    value: bmi == null ? '—' : bmi.toStringAsFixed(1),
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

class _MeasurementScalePainter extends CustomPainter {
  const _MeasurementScalePainter({
    required this.normalizedValue,
    required this.accentColor,
    required this.tickColor,
    required this.trackColor,
    required this.borderColor,
    required this.cardColor,
  });

  final double? normalizedValue;
  final Color accentColor;
  final Color tickColor;
  final Color trackColor;
  final Color borderColor;
  final Color cardColor;

  @override
  void paint(Canvas canvas, Size size) {
    const padX = 8.0;
    final left = padX;
    final right = math.max(left + 1, size.width - padX);
    final usableW = right - left;
    final trackRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 12, size.width, size.height - 20),
      const Radius.circular(12),
    );

    canvas.drawRRect(trackRect, Paint()..color = trackColor);
    canvas.drawRRect(
      trackRect,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    const totalTicks = 28;
    final bottomY = size.height - 14;
    for (var i = 0; i <= totalTicks; i++) {
      final frac = i / totalTicks;
      final x = left + usableW * frac;
      final isMajor = i % 7 == 0;
      final isMedium = !isMajor && i % 2 == 0;
      final tickH = isMajor ? 24.0 : (isMedium ? 16.0 : 10.0);
      final paint = Paint()
        ..color = isMajor ? tickColor.withValues(alpha: 0.85) : tickColor
        ..strokeWidth = isMajor ? 1.8 : 1.1
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(x, bottomY), Offset(x, bottomY - tickH), paint);
    }

    final norm = normalizedValue;
    if (norm == null) return;

    final markerX = left + usableW * norm.clamp(0.0, 1.0);
    final fillRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 12, math.max(12.0, markerX), size.height - 20),
      const Radius.circular(12),
    );
    canvas.save();
    canvas.clipRRect(trackRect);
    canvas.drawRRect(
      fillRect,
      Paint()
        ..shader =
            LinearGradient(
              colors: [
                accentColor.withValues(alpha: 0.04),
                accentColor.withValues(alpha: 0.22),
              ],
            ).createShader(
              Rect.fromLTWH(0, 12, math.max(12.0, markerX), size.height),
            ),
    );
    canvas.restore();

    canvas.drawLine(
      Offset(markerX, 8),
      Offset(markerX, bottomY + 2),
      Paint()
        ..color = accentColor
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      Offset(markerX, 12),
      8,
      Paint()..color = accentColor.withValues(alpha: 0.22),
    );
    canvas.drawCircle(Offset(markerX, 12), 4.8, Paint()..color = accentColor);
    canvas.drawCircle(Offset(markerX, 12), 2.1, Paint()..color = cardColor);
  }

  @override
  bool shouldRepaint(covariant _MeasurementScalePainter old) =>
      old.normalizedValue != normalizedValue ||
      old.accentColor != accentColor ||
      old.tickColor != tickColor ||
      old.trackColor != trackColor;
}

/// Shared interactive Radar Chart + 2×3 percentage legend + glowing tap
/// callout + 6 colorful ordered single rows.
///
/// Used by both [MuscleFocusDetailScreen] (from Home) and the expanded radar
/// view in `MuscleMapScreen` (from Progress).
class InteractiveMuscleRadarBody extends StatefulWidget {
  const InteractiveMuscleRadarBody({
    required this.groups,
    this.previousSets,
    this.ghostLabel = 'Last week',
    this.weeklyTargetSets = 12,
    this.subtitle,
    this.unavailable = false,
    this.dataLoaded = true,
    this.centerLabel = 'VOLUME',
    this.sectionTitle = 'Muscle Group Volume',
    this.rowsTitle = 'Weekly Sets Breakdown',
    super.key,
  });

  final List<BodyMapGroup> groups;
  final List<int>? previousSets;
  final String ghostLabel;

  /// When non-null (e.g. `12` on weekly Home view), percentages measure weekly
  /// target attainment (`12 sets = Strong`) and the callout shows sets needed
  /// to reach Strong. When `null` (multi-week Progress periods), percentages
  /// scale against the period's max muscle group.
  final int? weeklyTargetSets;
  final String? subtitle;
  final bool unavailable;
  final bool dataLoaded;
  final String centerLabel;
  final String sectionTitle;
  final String rowsTitle;

  @override
  State<InteractiveMuscleRadarBody> createState() =>
      _InteractiveMuscleRadarBodyState();
}

class _InteractiveMuscleRadarBodyState
    extends State<InteractiveMuscleRadarBody> {
  int? _selectedIndex;

  void _toggleSelection(int index) {
    setState(() {
      _selectedIndex = _selectedIndex == index ? null : index;
    });
  }

  String _tipFor({
    required BodyMapGroup group,
    required int maxSets,
    required int? previousGroupSets,
  }) {
    final target = widget.weeklyTargetSets;
    if (target != null) {
      if (group.sets >= target) {
        return 'Weekly Strong target reached — great work!';
      }
      final remaining = target - group.sets;
      if (group.sets == 0) {
        return 'Log 6 sets to reach Building or $target for Strong.';
      }
      return '$remaining more ${remaining == 1 ? 'set' : 'sets'} to reach Strong.';
    }
    if (group.sets == 0) {
      return 'No sets logged for ${group.label} in this period yet.';
    }
    if (group.sets >= maxSets && maxSets > 0) {
      return 'Top trained muscle group in this period.';
    }
    final gap = maxSets - group.sets;
    final prevSuffix = previousGroupSets != null && previousGroupSets > 0
        ? ' · ${widget.ghostLabel}: $previousGroupSets'
        : '';
    return '$gap fewer ${gap == 1 ? 'set' : 'sets'} than your leading group$prevSuffix.';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final brightness = Theme.of(context).brightness;
    final groups = widget.groups;
    final totalSets = groups.fold<int>(0, (sum, g) => sum + g.sets);
    final maxSets = groups.fold<int>(0, (best, g) => math.max(best, g.sets));
    final prev = widget.previousSets;
    final hasGhost =
        prev != null && prev.length == groups.length && prev.any((s) => s > 0);
    final maxPrev = hasGhost ? prev.fold<int>(0, math.max) : 0;

    final targetScale = widget.weeklyTargetSets != null
        ? math.max(widget.weeklyTargetSets!, math.max(maxSets, maxPrev))
        : math.max(maxSets, maxPrev);

    final pointColors = [
      for (final g in groups) BodyMapVisual.muscleColor(g.label, brightness),
    ];
    final percents = [
      for (final g in groups)
        targetScale == 0
            ? 0
            : ((g.sets / targetScale) * 100).round().clamp(0, 100),
    ];
    final ghostValues = hasGhost
        ? [
            for (final s in prev)
              targetScale == 0
                  ? 0.0
                  : ((s / targetScale) * 100).clamp(0.0, 100.0),
          ]
        : null;

    const fallbackRoles = [
      MuscleColorRole.electric,
      MuscleColorRole.accent,
      MuscleColorRole.amber,
      MuscleColorRole.purple,
      MuscleColorRole.green,
      MuscleColorRole.peach,
    ];
    final radarValues = [
      for (var i = 0; i < groups.length; i++)
        MuscleFocusValue(
          label: groups[i].label.toUpperCase(),
          sets: groups[i].sets,
          value: percents[i].toDouble(),
          colorRole: fallbackRoles[i % fallbackRoles.length],
        ),
    ];
    final radarSummary = [
      for (var i = 0; i < groups.length; i++)
        '${groups[i].label} ${percents[i]}% (${groups[i].sets} sets)',
    ].join(', ');

    final selectedIdx =
        _selectedIndex != null &&
            _selectedIndex! >= 0 &&
            _selectedIndex! < groups.length
        ? _selectedIndex
        : null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DashboardCard(
          key: const Key('muscle-focus-detail-radar-card'),
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DashboardSectionLabel(
                label: widget.sectionTitle,
                trailing: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    !widget.dataLoaded
                        ? (widget.unavailable ? 'UNAVAILABLE' : 'LOADING')
                        : '$totalSets ${totalSets == 1 ? 'SET' : 'SETS'}',
                    style: GymTypography.display(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: colors.accent,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ),
              if (hasGhost) ...[
                const SizedBox(height: 6),
                Row(
                  key: const Key('muscle-focus-ghost-legend'),
                  children: [
                    Container(width: 14, height: 2, color: colors.accent),
                    const SizedBox(width: 5),
                    Text(
                      'Current',
                      style: GymTypography.body(
                        fontSize: 10.5,
                        color: colors.muted,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '---',
                      style: GymTypography.display(
                        fontSize: 11,
                        color: colors.muted,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      widget.ghostLabel,
                      style: GymTypography.body(
                        fontSize: 10.5,
                        color: colors.muted,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  final chartSize = constraints.maxWidth
                      .clamp(220.0, 320.0)
                      .toDouble();
                  return Center(
                    child: RadarChart(
                      key: const Key('muscle-focus-detail-radar'),
                      data: radarValues,
                      pointColors: pointColors,
                      ghostValues: ghostValues,
                      size: chartSize,
                      radiusFraction: 0.34,
                      minVisualFraction: 0.18,
                      smoothCurve: true,
                      selectedIndex: selectedIdx,
                      onSelectIndex: _toggleSelection,
                      centerLabel: widget.centerLabel,
                      semanticLabel:
                          'Muscle group volume radar chart: $radarSummary',
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final largeText =
                      MediaQuery.textScalerOf(context).scale(1) >= 1.5;
                  final columns = largeText
                      ? (constraints.maxWidth < 290 ? 1 : 2)
                      : (constraints.maxWidth < 260 ? 2 : 3);
                  const spacing = 10.0;
                  final cellWidth =
                      (constraints.maxWidth - spacing * (columns - 1)) /
                      columns;
                  return Wrap(
                    spacing: spacing,
                    runSpacing: 8,
                    children: [
                      for (var i = 0; i < groups.length; i++)
                        SizedBox(
                          key: Key(
                            'muscle-focus-radar-legend-${groups[i].label.toLowerCase()}',
                          ),
                          width: cellWidth,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => _toggleSelection(i),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: selectedIdx == i
                                    ? pointColors[i].withValues(alpha: 0.14)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                                border: selectedIdx == i
                                    ? Border.all(
                                        color: pointColors[i].withValues(
                                          alpha: 0.5,
                                        ),
                                      )
                                    : null,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: pointColors[i],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            groups[i].label.toUpperCase(),
                                            style: GymTypography.display(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: colors.text,
                                            ),
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            '${percents[i]}%',
                                            style: GymTypography.display(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: pointColors[i],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: selectedIdx == null
                    ? Padding(
                        key: const ValueKey('tap-hint'),
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          'Tap any muscle on the radar or below to inspect sets and progress.',
                          style: GymTypography.body(
                            fontSize: 11,
                            color: colors.muted,
                          ),
                        ),
                      )
                    : Padding(
                        key: ValueKey('callout-$selectedIdx'),
                        padding: const EdgeInsets.only(top: 14),
                        child: _MuscleSelectionCallout(
                          group: groups[selectedIdx],
                          color: pointColors[selectedIdx],
                          percent: percents[selectedIdx],
                          weeklyTargetSets: widget.weeklyTargetSets,
                          previousSets: hasGhost ? prev[selectedIdx] : null,
                          ghostLabel: widget.ghostLabel,
                          tip: _tipFor(
                            group: groups[selectedIdx],
                            maxSets: maxSets,
                            previousGroupSets: hasGhost
                                ? prev[selectedIdx]
                                : null,
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        DashboardCard(
          key: const Key('muscle-focus-detail-rows-card'),
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DashboardSectionLabel(label: widget.rowsTitle),
              if (widget.subtitle != null) ...[
                const SizedBox(height: 6),
                Text(
                  widget.subtitle!,
                  style: GymTypography.body(fontSize: 12, color: colors.muted),
                ),
              ],
              const SizedBox(height: 14),
              for (var i = 0; i < groups.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                _MuscleFocusDetailRow(
                  key: Key(
                    'muscle-focus-detail-row-${groups[i].label.toLowerCase()}',
                  ),
                  group: groups[i],
                  color: pointColors[i],
                  targetScale: targetScale,
                  percent: percents[i],
                  selected: selectedIdx == i,
                  onTap: () => _toggleSelection(i),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _MuscleSelectionCallout extends StatelessWidget {
  const _MuscleSelectionCallout({
    required this.group,
    required this.color,
    required this.percent,
    required this.weeklyTargetSets,
    required this.previousSets,
    required this.ghostLabel,
    required this.tip,
  });

  final BodyMapGroup group;
  final Color color;
  final int percent;
  final int? weeklyTargetSets;
  final int? previousSets;
  final String ghostLabel;
  final String tip;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final statusTitle = weeklyTargetSets != null
        ? BodyMapVisual.statusLabel(group.status)
        : '$percent% of peak';
    final headline = weeklyTargetSets != null
        ? '${group.label} · ${group.sets} / $weeklyTargetSets sets · $statusTitle'
        : '${group.label} · ${group.sets} ${group.sets == 1 ? 'set' : 'sets'} · $statusTitle';

    return Container(
      key: const Key('muscle-focus-selection-callout'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.55), width: 1.4),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.18),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(shape: BoxShape.circle, color: color),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  headline,
                  style: GymTypography.display(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: colors.text,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            tip,
            style: GymTypography.body(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: colors.text.withValues(alpha: 0.85),
            ),
          ),
          if (previousSets != null && weeklyTargetSets != null) ...[
            const SizedBox(height: 4),
            Text(
              '$ghostLabel: $previousSets ${previousSets == 1 ? 'set' : 'sets'}',
              style: GymTypography.body(fontSize: 11, color: colors.muted),
            ),
          ],
        ],
      ),
    );
  }
}

/// 7. Dedicated "Muscle Focus This Week" detail screen showing the enlarged
/// smooth-curved RadarChart (with optional last-week ghost outline and 2×3
/// percentage legend directly below) FIRST, interactive tap-to-highlight
/// callout, and all 6 colorful muscle groups as single rows in order below.
class MuscleFocusDetailScreen extends StatelessWidget {
  const MuscleFocusDetailScreen({
    required this.data,
    required this.unavailable,
    super.key,
  });

  final BodyMapData? data;
  final bool unavailable;

  /// Weekly "Strong" set target (matches backend `BodyMapResponse` >= 12 sets).
  static const int weeklyTargetSets = 12;

  static const _orderedLabels = [
    'Back',
    'Chest',
    'Shoulders',
    'Arms',
    'Core',
    'Legs',
  ];

  List<BodyMapGroup> _orderedGroups(List<BodyMapGroup> source) {
    final byLower = {for (final g in source) g.label.trim().toLowerCase(): g};
    return [
      for (final label in _orderedLabels)
        byLower[label.toLowerCase()] ?? BodyMapGroup(label, 0, 'starting'),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final bodyMap = data;
    final groups = _orderedGroups(bodyMap?.groups ?? const <BodyMapGroup>[]);
    final prevGroups = bodyMap?.previousWeekGroups ?? const <BodyMapGroup>[];
    final previousSets = prevGroups.isEmpty
        ? null
        : [for (final g in _orderedGroups(prevGroups)) g.sets];

    return _HomeWidgetDetailScaffold(
      screenKey: const Key('muscle-focus-detail-screen'),
      backKey: const Key('muscle-focus-detail-back'),
      headerLabel: 'Muscle Focus This Week',
      child: InteractiveMuscleRadarBody(
        groups: groups,
        previousSets: previousSets,
        ghostLabel: 'Last week',
        weeklyTargetSets: weeklyTargetSets,
        dataLoaded: bodyMap != null,
        unavailable: unavailable,
        subtitle: bodyMap == null
            ? (unavailable
                  ? 'Could not load weekly muscle focus.'
                  : 'Loading weekly muscle focus…')
            : muscleFocusNudge(bodyMap),
      ),
    );
  }
}

class _MuscleFocusDetailRow extends StatelessWidget {
  const _MuscleFocusDetailRow({
    required this.group,
    required this.color,
    required this.targetScale,
    required this.percent,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final BodyMapGroup group;
  final Color color;
  final int targetScale;
  final int percent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final ratio = targetScale == 0
        ? 0.0
        : (group.sets / targetScale).clamp(0.0, 1.0);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: color.withValues(alpha: selected ? 0.16 : 0.09),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: color.withValues(alpha: selected ? 0.85 : 0.28),
              width: selected ? 1.6 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      group.label.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GymTypography.display(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: colors.text,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ),
                  Text(
                    '$percent%',
                    style: GymTypography.body(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colors.muted,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '${group.sets} ${group.sets == 1 ? 'set' : 'sets'}',
                    style: GymTypography.display(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: group.sets > 0
                          ? color
                          : color.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 7,
                  color: color,
                  backgroundColor: color.withValues(alpha: 0.18),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
