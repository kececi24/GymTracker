import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../dashboard/presentation/details/detail_scaffold.dart';
import '../../../dashboard/presentation/widgets/home_widget_detail_sheet.dart';
import '../../../dashboard/presentation/widgets/two_option_mode_switch.dart';
import '../../../profile/domain/weight_formatters.dart';
import '../../domain/exercise_records.dart';
import '../../domain/progress_models.dart';
import 'progress_charts.dart';
import '../progress_formatters.dart';
import 'progress_chart_style.dart';

class BodyWeightSheetContent extends StatelessWidget {
  const BodyWeightSheetContent({required this.metric, super.key});

  final ProgressChartMetric metric;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final accent = metric.color(colors);
    final latest = metric.latest;
    final first = metric.first;
    final delta = metric.delta;
    String display(double? value) => metric.formatValue(value);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'LAST ${metric.periodWeeks} WEEKS',
          style: progressChartLabel(colors),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
          decoration: progressChartDecoration(colors, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text('Weight history', style: progressChartLabel(colors)),
                  Text(
                    display(latest),
                    style: GymTypography.display(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: colors.text,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (metric.recorded.isEmpty)
                SizedBox(
                  height: 220,
                  child: Center(
                    child: Text(
                      latest == null
                          ? 'Add your weight in Profile to see it here.'
                          : 'No weight entries in this period. Your latest profile weight is shown above.',
                      textAlign: TextAlign.center,
                      style: GymTypography.body(color: colors.muted),
                    ),
                  ),
                )
              else
                SizedBox(
                  height: 220,
                  width: double.infinity,
                  child: Semantics(
                    image: true,
                    label:
                        'Body Weight ${metric.periodWeeks}-week progress chart, latest ${display(latest)}',
                    child: CustomPaint(
                      key: const Key('progress-body-weight-detail-chart'),
                      painter: DetailChartPainter(
                        values: metric.values,
                        weekLabels: metric.weekLabels,
                        pointDates: metric.pointDates,
                        rangeStart: metric.rangeStart,
                        rangeEnd: metric.rangeEnd,
                        showSingleValueBaseline: true,
                        color: accent,
                        card: colors.card,
                        hairline: colors.hairline,
                        muted: colors.muted,
                        textScaler: MediaQuery.textScalerOf(context),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 20,
          runSpacing: 12,
          children: [
            DetailStatCell(label: 'START', value: display(first)),
            DetailStatCell(label: 'LATEST', value: display(latest)),
            DetailStatCell(
              label: 'CHANGE',
              value: delta == null
                  ? '—'
                  : formatSignedProgressDelta(delta, metric.unit),
            ),
          ],
        ),
      ],
    );
  }
}

({ProgressChartMetric load, ProgressChartMetric reps}) exerciseRecordMetrics(
  ProgressData data,
  ExerciseMetric record, {
  required int periodWeeks,
  required bool imperial,
}) {
  final labels = [
    for (final (index, week) in data.weeks.indexed)
      if (week.startDate case final date?)
        '${date.month}/${date.day}'
      else
        'W${index + 1}',
  ];

  ProgressChartMetric metric({required bool reps}) {
    final reported = reps ? record.weeklyBestRepetitions : record.weeklyBestKg;
    double? displayValue(double? value) => value == null || reps
        ? value
        : weightForDisplay(value, imperial: imperial);
    final best = displayValue(
      reps ? record.bestRepetitions?.toDouble() : record.bestLoadKg,
    );
    final rawValues = reported.isEmpty
        ? weeklyBestFromHistory(data, record, reps: reps)
        : [for (final value in reported) value?.toDouble()];
    final values = rawValues.map(displayValue).toList();
    final hasOnlyPeriodBest =
        best != null && values.every((value) => value == null);
    return ProgressChartMetric(
      reps ? '${record.label} repetitions' : '${record.label} load',
      hasOnlyPeriodBest ? [best] : values,
      reps ? ' reps' : weightUnit(imperial: imperial),
      reps ? (c) => c.electric : (c) => c.accent,
      currentRecord: best,
      weekLabels: hasOnlyPeriodBest ? const ['Period best'] : labels,
      periodWeeks: periodWeeks,
    );
  }

  return (load: metric(reps: false), reps: metric(reps: true));
}

void showExerciseRecordSheet(
  BuildContext context, {
  required String title,
  required ({ProgressChartMetric load, ProgressChartMetric reps}) metrics,
  required bool showRepetitions,
  bool allowLoad = true,
  ValueChanged<bool>? onModeChanged,
  ({double? load, double? reps})? allTimeBest,
}) {
  showHomeWidgetDetailSheet(
    context,
    preferredHeight: 540 + MediaQuery.paddingOf(context).bottom,
    backdropKey: const Key('progress-detail-backdrop'),
    builder: (_) => HomeWidgetDetailSheetScaffold(
      screenKey: const Key('progress-exercise-record-sheet'),
      backKey: const Key('progress-exercise-record-close'),
      scrollKey: const Key('progress-exercise-record-scroll'),
      headerLabel: title,
      child: ExerciseRecordSheetContent(
        loadMetric: allowLoad ? metrics.load : null,
        repetitionsMetric: metrics.reps,
        initiallyShowRepetitions: showRepetitions,
        onModeChanged: onModeChanged,
        allTimeBest: allTimeBest,
      ),
    ),
  );
}

class ExerciseRecordSheetContent extends StatefulWidget {
  const ExerciseRecordSheetContent({
    required this.loadMetric,
    required this.repetitionsMetric,
    required this.initiallyShowRepetitions,
    this.onModeChanged,
    this.allTimeBest,
    super.key,
  });

  final ProgressChartMetric? loadMetric;
  final ProgressChartMetric repetitionsMetric;
  final bool initiallyShowRepetitions;
  final ValueChanged<bool>? onModeChanged;
  final ({double? load, double? reps})? allTimeBest;

  @override
  State<ExerciseRecordSheetContent> createState() =>
      _ExerciseRecordSheetContentState();
}

class _ExerciseRecordSheetContentState
    extends State<ExerciseRecordSheetContent> {
  late bool _showRepetitions;

  @override
  void initState() {
    super.initState();
    _showRepetitions = widget.initiallyShowRepetitions;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final loadMetric = widget.loadMetric;
    final showRepetitions = loadMetric == null || _showRepetitions;
    final metric = _showRepetitions
        ? widget.repetitionsMetric
        : loadMetric ?? widget.repetitionsMetric;
    final accent = metric.color(colors);
    final latest = metric.latest;
    final allTimeBest = widget.allTimeBest;
    final best = allTimeBest == null
        ? metric.best
        : (showRepetitions ? allTimeBest.reps : allTimeBest.load);
    final bestLabel = showRepetitions ? 'BEST REPS' : 'BEST LOAD';
    String display(double? value) => metric.formatValue(value);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            Text(
              'LAST ${metric.periodWeeks} WEEKS',
              style: progressChartLabel(colors),
            ),
            if (loadMetric != null)
              TwoOptionModeSwitch(
                secondSelected: _showRepetitions,
                firstLabel: loadMetric.unit.toUpperCase(),
                secondLabel: 'Reps',
                firstSemanticLabel: loadMetric.unit == 'lb'
                    ? 'Load in pounds'
                    : 'Load in kilograms',
                secondSemanticLabel: 'Repetitions',
                firstKey: const Key('progress-record-mode-load'),
                secondKey: const Key('progress-record-mode-reps'),
                onChanged: (showRepetitions) {
                  if (_showRepetitions == showRepetitions) return;
                  setState(() => _showRepetitions = showRepetitions);
                  widget.onModeChanged?.call(showRepetitions);
                },
              ),
          ],
        ),
        const SizedBox(height: 10),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: Container(
            key: ValueKey(showRepetitions),
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            decoration: progressChartDecoration(colors, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text(
                      allTimeBest == null ? bestLabel : 'ALL-TIME $bestLabel',
                      style: progressChartLabel(colors),
                    ),
                    Text(
                      display(best),
                      style: GymTypography.display(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: colors.text,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (metric.recorded.isEmpty)
                  SizedBox(
                    height: 220,
                    child: Center(
                      child: Text(
                        showRepetitions
                            ? 'No repetition record for this exercise in this period.'
                            : 'No weighted record for this exercise in this period.',
                        textAlign: TextAlign.center,
                        style: GymTypography.body(color: colors.muted),
                      ),
                    ),
                  )
                else
                  SizedBox(
                    height: 220,
                    width: double.infinity,
                    child: Semantics(
                      image: true,
                      label:
                          '${metric.label} ${metric.periodWeeks}-week progress chart, latest ${display(latest)}',
                      child: CustomPaint(
                        key: const Key('progress-exercise-record-chart'),
                        painter: DetailChartPainter(
                          values: metric.values,
                          weekLabels: metric.weekLabels,
                          color: accent,
                          card: colors.card,
                          hairline: colors.hairline,
                          muted: colors.muted,
                          integerAxis: showRepetitions,
                          showSingleValueBaseline: true,
                          connectAcrossGaps: true,
                          textScaler: MediaQuery.textScalerOf(context),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 20,
          runSpacing: 12,
          children: [
            DetailStatCell(label: 'START', value: display(metric.first)),
            DetailStatCell(label: 'LATEST', value: display(latest)),
            DetailStatCell(
              label: 'CHANGE',
              value: metric.delta == null
                  ? '—'
                  : formatSignedProgressDelta(metric.delta!, metric.unit),
            ),
            DetailStatCell(label: 'BEST', value: display(best)),
          ],
        ),
      ],
    );
  }
}

class ExerciseRecordCard extends StatelessWidget {
  const ExerciseRecordCard({
    required this.label,
    required this.exerciseKey,
    required this.loadBest,
    required this.loadUnit,
    required this.repsBest,
    required this.preview,
    required this.onPreviewTap,
    required this.onLoadTap,
    required this.onRepetitionsTap,
    super.key,
  });

  final String label;
  final String exerciseKey;
  final double? loadBest;
  final String loadUnit;
  final int? repsBest;
  final ProgressChartMetric preview;
  final VoidCallback onPreviewTap;
  final VoidCallback onLoadTap;
  final VoidCallback onRepetitionsTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final stackHeader =
        MediaQuery.textScalerOf(context).scale(14) >= 21 ||
        MediaQuery.sizeOf(context).width < 350;
    final loadLabel = loadBest == null
        ? '—'
        : '${formatWeightNumber(loadBest!, decimals: loadUnit == 'lb' ? 1 : 2)} $loadUnit';
    final repetitionsLabel = repsBest == null
        ? '—'
        : '$repsBest ${repsBest == 1 ? 'rep' : 'reps'}';
    final loadTile = _RecordValue(
      label: 'BEST LOAD',
      value: loadLabel,
      unavailableText: 'No weighted record',
      onTap: onLoadTap,
      accent: colors.accent,
    );
    final repsTile = _RecordValue(
      label: 'BEST REPS',
      value: repetitionsLabel,
      unavailableText: 'No repetition record',
      onTap: onRepetitionsTap,
      accent: colors.electric,
    );
    final title = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onLoadTap,
        borderRadius: BorderRadius.circular(8),
        child: Semantics(
          button: true,
          hint: 'Opens the load chart',
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GymTypography.display(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colors.text,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  preview.unit == loadUnit ? 'Weekly load' : 'Weekly reps',
                  style: progressChartLabel(colors),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final records = Wrap(
      alignment: WrapAlignment.end,
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final tile in [loadTile, repsTile])
          if (stackHeader)
            tile
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 94),
              child: tile,
            ),
      ],
    );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: progressChartDecoration(colors, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (stackHeader) ...[
            title,
            const SizedBox(height: 6),
            Align(alignment: AlignmentDirectional.centerEnd, child: records),
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: title),
                const SizedBox(width: 8),
                records,
              ],
            ),
          const SizedBox(height: 10),
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onPreviewTap,
              borderRadius: BorderRadius.circular(8),
              child: Semantics(
                label: 'Open ${preview.label} trend',
                child: SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: preview.recorded.isEmpty
                      ? Center(
                          child: Text(
                            'No trend yet',
                            style: GymTypography.body(color: colors.muted),
                          ),
                        )
                      : CustomPaint(
                          key: ValueKey(
                            'progress-exercise-preview-$exerciseKey',
                          ),
                          painter: MiniChartPainter(
                            preview.values,
                            preview.color(colors),
                            showSingleValueBaseline: true,
                            connectAcrossGaps: true,
                          ),
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecordValue extends StatelessWidget {
  const _RecordValue({
    required this.label,
    required this.value,
    required this.unavailableText,
    required this.onTap,
    required this.accent,
  });

  final String label;
  final String value;
  final String unavailableText;
  final VoidCallback onTap;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final isMissing = value == '—';
    return Material(
      color: colors.fill,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: progressChartLabel(colors)),
                const SizedBox(height: 2),
                Text(
                  isMissing ? unavailableText : value,
                  style: GymTypography.display(
                    fontSize: isMissing ? 10 : 13,
                    fontWeight: FontWeight.w700,
                    color: isMissing ? colors.muted : accent,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ProgressChartMetric {
  const ProgressChartMetric(
    this.label,
    this.values,
    this.unit,
    this.color, {
    this.currentRecord,
    this.weekLabels = const [],
    this.pointDates = const [],
    this.rangeStart,
    this.rangeEnd,
    this.periodWeeks = 8,
  });
  final String label;
  final List<double?> values;
  final String unit;
  final Color Function(GymColors) color;
  final double? currentRecord;
  final List<String> weekLabels;
  final List<DateTime> pointDates;
  final DateTime? rangeStart;
  final DateTime? rangeEnd;
  final int periodWeeks;

  String formatValue(double? value) {
    if (value == null) return '—';
    final number = unit.trim() == 'lb'
        ? formatWeightNumber(value, decimals: 1)
        : formatProgressDecimal(value);
    return '$number$unit';
  }

  List<double> get recorded => values.whereType<double>().toList();
  double? get first => recorded.isEmpty ? currentRecord : recorded.first;
  double? get latest => recorded.isEmpty ? currentRecord : recorded.last;
  double? get best {
    if (recorded.isNotEmpty) {
      final maxRecorded = recorded.reduce(math.max);
      return currentRecord == null
          ? maxRecorded
          : math.max(maxRecorded, currentRecord!);
    }
    return currentRecord;
  }

  double? get delta =>
      recorded.length < 2 ? null : recorded.last - recorded.first;
}

class MetricCard extends StatelessWidget {
  const MetricCard({super.key, required this.metric, required this.onTap});
  final ProgressChartMetric metric;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final color = metric.color(colors);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final negativeColor = isDark
        ? const Color(0xFFF87171)
        : const Color(0xFFDC2626);
    final delta = metric.delta;
    final latest = metric.latest;
    return Material(
      color: colors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.hairline),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    metric.label,
                    style: GymTypography.display(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: colors.text,
                    ),
                  ),
                  Text(
                    metric.formatValue(latest),
                    style: GymTypography.display(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (metric.recorded.isNotEmpty)
                Semantics(
                  image: true,
                  label: '${metric.label} trend chart',
                  child: SizedBox(
                    height: 58,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: MiniChartPainter(
                        metric.values,
                        color,
                        pointDates: metric.pointDates,
                        rangeStart: metric.rangeStart,
                        rangeEnd: metric.rangeEnd,
                        showSingleValueBaseline: true,
                      ),
                    ),
                  ),
                ),
              if (metric.recorded.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'No trend yet',
                    textAlign: TextAlign.center,
                    style: GymTypography.body(color: colors.muted),
                  ),
                ),
              const SizedBox(height: 6),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    '${metric.periodWeeks}-week window',
                    style: GymTypography.body(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: colors.muted,
                    ),
                  ),
                  Text(
                    delta == null
                        ? '—'
                        : formatSignedProgressDelta(delta, metric.unit),
                    style: GymTypography.body(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: delta == null || delta >= 0
                          ? color
                          : negativeColor,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
