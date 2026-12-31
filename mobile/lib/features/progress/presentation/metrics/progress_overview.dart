import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/detail_scaffold.dart';
import '../../../../shared/widgets/gymvia/gymvia_ui.dart';
import '../../../../core/widgets/detail_sheet.dart';
import '../../../../core/widgets/exercise_record_selector_button.dart';
import '../../../../core/widgets/two_option_mode_switch.dart';
import '../../../profile/domain/weight_formatters.dart';
import '../../domain/progress_models.dart';
import '../exercise_record_selection.dart';
import '../progress_controller.dart';
import 'progress_chart_style.dart';
import 'progress_muscle_radar.dart';
import 'progress_record_widgets.dart';
import 'progress_trend_widgets.dart';
import 'progress_studio_cards.dart';

class ProgressOverview extends StatelessWidget {
  const ProgressOverview({
    required this.controller,
    required this.imperial,
    required this.detailedRadar,
    required this.onRadarModeChanged,
    required this.onOpenMuscleMap,
    required this.showWeightedReps,
    required this.onRepetitionModeChanged,
    required this.recordModeOverrides,
    required this.defaultRecordReps,
    required this.onDefaultModeChanged,
    required this.recordsOnly,
    required this.onExerciseModeChanged,
    required this.onRetry,
    this.selectedExerciseIds = const [],
    this.catalogue = const [],
    this.onSelectExercises,
    this.selectionError,
    super.key,
  });

  final ProgressController controller;
  final bool imperial;
  final bool detailedRadar;
  final ValueChanged<bool> onRadarModeChanged;
  final VoidCallback onOpenMuscleMap;
  final bool showWeightedReps;
  final ValueChanged<bool> onRepetitionModeChanged;
  final Map<String, bool> recordModeOverrides;
  final bool defaultRecordReps;
  final ValueChanged<bool> onDefaultModeChanged;
  final bool recordsOnly;
  final void Function(String, bool) onExerciseModeChanged;
  final VoidCallback onRetry;
  final List<String> selectedExerciseIds;
  final List<Map<String, dynamic>> catalogue;
  final VoidCallback? onSelectExercises;
  final String? selectionError;

  int get selectedWeeks => controller.selectedWeeks;
  bool get isLoading => controller.isLoading;
  String? get error => controller.error;
  ProgressData? get _selectedPeriodData =>
      controller.loadedWeeks == selectedWeeks ? controller.data : null;

  ProgressChartMetric _bodyWeightMetric(ProgressData data) {
    return ProgressChartMetric(
      'Body Weight',
      [
        for (final point in data.weightPoints)
          weightForDisplay(point.weightKg, imperial: imperial),
      ],
      ' ${weightUnit(imperial: imperial)}',
      (c) => c.green,
      currentRecord: data.currentWeightKg == null
          ? null
          : weightForDisplay(data.currentWeightKg!, imperial: imperial),
      weekLabels: [
        for (final point in data.weightPoints)
          '${point.date.month}/${point.date.day}',
      ],
      pointDates: [for (final point in data.weightPoints) point.date],
      rangeStart: data.weightPoints.firstOrNull?.date,
      rangeEnd: data.weightPoints.lastOrNull?.date,
      periodWeeks: controller.loadedWeeks ?? selectedWeeks,
    );
  }

  void _openTrendDetails(
    BuildContext context, {
    required String id,
    required String title,
    required double? Function(ProgressWeek) valueOf,
    required String unitLabel,
    required Color color,
    required String emptyMessage,
    required double preferredHeight,
    bool bars = false,
    bool integerAxis = false,
    bool compactValue = false,
  }) {
    showHomeWidgetDetailSheet(
      context,
      // The bottom safe-area inset is added so gesture-nav devices keep the
      // same tight gap under the chart.
      preferredHeight: preferredHeight + MediaQuery.paddingOf(context).bottom,
      backdropKey: const Key('progress-detail-backdrop'),
      builder: (_) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final periodData = _selectedPeriodData;
          return HomeWidgetDetailSheetScaffold(
            screenKey: Key('progress-$id-detail-sheet'),
            backKey: Key('progress-$id-detail-close'),
            scrollKey: Key('progress-$id-detail-scroll'),
            headerLabel: title,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'LAST $selectedWeeks WEEKS',
                  style: progressChartLabel(context.gym),
                ),
                const SizedBox(height: 10),
                WeeklyChartCard(
                  key: Key('progress-$id-detail-chart'),
                  title: title,
                  weeks: periodData?.weeks ?? const [],
                  valueOf: valueOf,
                  unitLabel: unitLabel,
                  color: color,
                  isLoading: isLoading,
                  errorMessage: error,
                  hasWorkoutHistory: periodData?.history.isNotEmpty ?? false,
                  emptyMessage: emptyMessage,
                  bars: bars,
                  integerAxis: integerAxis,
                  compactValue: compactValue,
                  chartHeight: 220,
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _openRepetitionsDetails(BuildContext context) {
    var weighted = showWeightedReps;
    showHomeWidgetDetailSheet(
      context,
      preferredHeight: 485 + MediaQuery.paddingOf(context).bottom,
      backdropKey: const Key('progress-detail-backdrop'),
      builder: (_) => StatefulBuilder(
        builder: (context, setSheetState) => ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final period = _selectedPeriodData;
            final weeks = period?.weeks ?? const <ProgressWeek>[];
            final colors = context.gym;
            final title = weighted
                ? 'WEIGHTED REPETITIONS'
                : 'BODYWEIGHT REPETITIONS';
            int? repetitionsOf(ProgressWeek week) => weighted
                ? week.weightedRepetitions
                : week.bodyweightRepetitions;
            final totals = weeks.map(repetitionsOf).whereType<int>();
            return HomeWidgetDetailSheetScaffold(
              screenKey: const Key('progress-bodyweight-detail-sheet'),
              backKey: const Key('progress-bodyweight-detail-close'),
              scrollKey: const Key('progress-bodyweight-detail-scroll'),
              headerLabel: 'Repetitions',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      Text(
                        'LAST $selectedWeeks WEEKS',
                        style: progressChartLabel(colors),
                      ),
                      TwoOptionModeSwitch(
                        secondSelected: weighted,
                        firstLabel: 'Bodyweight',
                        secondLabel: 'Weighted',
                        firstSemanticLabel: 'Bodyweight repetitions',
                        secondSemanticLabel: 'Weighted repetitions',
                        firstKey: const Key('progress-reps-mode-bodyweight'),
                        secondKey: const Key('progress-reps-mode-weighted'),
                        onChanged: (value) {
                          if (weighted == value) return;
                          setSheetState(() => weighted = value);
                          onRepetitionModeChanged(value);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  WeeklyChartCard(
                    key: const Key('progress-bodyweight-detail-chart'),
                    title: title,
                    weeks: weeks,
                    valueOf: (week) => repetitionsOf(week)?.toDouble(),
                    unitLabel: 'reps',
                    color: weighted ? colors.accent : colors.peach,
                    isLoading: isLoading,
                    errorMessage: error,
                    hasWorkoutHistory: period?.history.isNotEmpty ?? false,
                    emptyMessage: weighted
                        ? 'Log a weighted exercise to see repetitions.'
                        : 'Log a bodyweight exercise to see repetitions.',
                    integerAxis: true,
                    chartHeight: 220,
                  ),
                  if (totals.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      '${totals.fold<int>(0, (sum, value) => sum + value)} reps in this period',
                      style: GymTypography.body(color: colors.muted),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  void _openBodyWeightDetails(
    BuildContext context,
    ProgressChartMetric metric,
  ) {
    showHomeWidgetDetailSheet(
      context,
      preferredHeight: 510 + MediaQuery.paddingOf(context).bottom,
      backdropKey: const Key('progress-detail-backdrop'),
      builder: (_) => HomeWidgetDetailSheetScaffold(
        screenKey: const Key('progress-body-weight-detail-sheet'),
        backKey: const Key('progress-body-weight-detail-close'),
        scrollKey: const Key('progress-body-weight-detail-scroll'),
        headerLabel: metric.label,
        child: BodyWeightSheetContent(metric: metric),
      ),
    );
  }

  Widget _exerciseRecordCard(
    BuildContext context,
    ProgressData data,
    ExerciseMetric record,
  ) {
    final metrics = exerciseRecordMetrics(
      data,
      record,
      periodWeeks: controller.loadedWeeks ?? selectedWeeks,
      imperial: imperial,
    );
    final id = record.exerciseId ?? record.label;
    final showRepetitions = recordModeOverrides[id] ?? defaultRecordReps;
    void selectMode(bool reps) => onExerciseModeChanged(id, reps);
    void open(bool reps) {
      selectMode(reps);
      showExerciseRecordSheet(
        context,
        title: record.label,
        metrics: metrics,
        showRepetitions: reps,
        onModeChanged: selectMode,
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ExerciseRecordCard(
        label: record.label,
        exerciseKey: id,
        loadBest: metrics.load.best,
        loadUnit: metrics.load.unit,
        repsBest: metrics.reps.best?.toInt(),
        preview: showRepetitions ? metrics.reps : metrics.load,
        onPreviewTap: () => open(showRepetitions),
        onLoadTap: () => open(false),
        onRepetitionsTap: () => open(true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final periodData = _selectedPeriodData;
    final trendWeeks = periodData?.weeks ?? const <ProgressWeek>[];
    final empty = periodData != null && periodData.history.isEmpty;
    final status = error != null
        ? 'Unavailable'
        : isLoading && trendWeeks.isEmpty
        ? 'Loading…'
        : null;
    final resistanceUnit = volumeUnit(imperial: imperial);
    double? resistanceVolume(ProgressWeek week) {
      final kg = week.volumeKg;
      return kg == null ? null : weightForDisplay(kg, imperial: imperial);
    }

    final volumeCard = ProgressVolumeHero(
      key: const Key('progress-volume-chart'),
      weeks: selectedWeeks,
      values: [for (final week in trendWeeks) resistanceVolume(week)],
      unit: resistanceUnit,
      message:
          status ??
          (empty ? 'Log a workout to see weekly resistance volume.' : null),
      onTap: () => _openTrendDetails(
        context,
        id: 'volume',
        title: 'RESISTANCE VOLUME',
        valueOf: resistanceVolume,
        unitLabel: resistanceUnit,
        color: colors.accent,
        emptyMessage: 'Log a workout to see weekly resistance volume.',
        preferredHeight: 470,
        compactValue: true,
      ),
    );
    final sessionsCard = StudioSessionsCard(
      key: const Key('progress-sessions-chart'),
      values: [for (final week in trendWeeks) week.sessions],
      message:
          status ??
          (empty ? 'Log a workout to see weekly session frequency.' : null),
      onTap: () => _openTrendDetails(
        context,
        id: 'sessions',
        title: 'SESSIONS PER WEEK',
        valueOf: (week) => week.sessions?.toDouble(),
        unitLabel: 'sessions',
        color: colors.electric,
        bars: true,
        integerAxis: true,
        emptyMessage: 'Log a workout to see weekly session frequency.',
        preferredHeight: 420,
      ),
    );
    final repCard = StudioRepCard(
      weighted: showWeightedReps,
      onChanged: onRepetitionModeChanged,
      values: [
        for (final week in trendWeeks)
          showWeightedReps
              ? week.weightedRepetitions
              : week.bodyweightRepetitions,
      ],
      message:
          status ??
          (empty
              ? (showWeightedReps
                    ? 'Log a weighted exercise to see repetitions.'
                    : 'Log a bodyweight exercise to see repetitions.')
              : null),
      onTap: () => _openRepetitionsDetails(context),
    );
    final weight = periodData == null ? null : _bodyWeightMetric(periodData);
    final weightCard = weight == null
        ? GymViaCard(child: Text(status ?? 'Body weight unavailable'))
        : MetricCard(
            key: const Key('progress-body-weight-card'),
            metric: weight,
            onTap: () => _openBodyWeightDetails(context, weight),
          );
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) >= 1.5 ||
        MediaQuery.sizeOf(context).width < 350;
    final displayedRecords = !recordsOnly || periodData == null
        ? const <ExerciseMetric>[]
        : resolveProgressExerciseRecords(
            metrics: periodData.metrics,
            selectedIds: selectedExerciseIds,
            catalogue: catalogue,
            periodWeeks: selectedWeeks,
          );
    final previewModes = {
      for (final record in displayedRecords)
        recordModeOverrides[record.exerciseId ?? record.label] ??
            defaultRecordReps,
    };
    // An individual sheet can change its own card's preview. When the wall is
    // mixed, keep both global actions available rather than selecting a lie.
    final wallMode = previewModes.isEmpty
        ? defaultRecordReps
        : previewModes.length == 1
        ? previewModes.single
        : null;
    return SliverList.list(
      children: [
        if (isLoading) const LinearProgressIndicator(),
        if (error != null) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: progressChartDecoration(colors, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(error!, style: GymTypography.body(color: colors.muted)),
                TextButton(
                  onPressed: onRetry,
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (!recordsOnly) ...[
          volumeCard,
          const SizedBox(height: 10),
          if (stacked) ...[
            sessionsCard,
            const SizedBox(height: 8),
            repCard,
            const SizedBox(height: 8),
            weightCard,
          ] else
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: sessionsCard),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      children: [
                        repCard,
                        const SizedBox(height: 8),
                        weightCard,
                      ],
                    ),
                  ),
                ],
              ),
            ),
          if (periodData != null) ...[
            const SizedBox(height: 10),
            ProgressMuscleRadar(
              muscles: periodData.muscles,
              detailed: detailedRadar,
              onModeChanged: onRadarModeChanged,
              onOpen: onOpenMuscleMap,
            ),
            const SizedBox(height: 10),
            ConsistencyMilestone(data: periodData, weeks: selectedWeeks),
          ],
        ] else ...[
          Row(
            children: [
              Icon(Icons.emoji_events_rounded, color: colors.amber),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'PR TROPHY WALL',
                  style: GymTypography.display(
                    fontSize: 20,
                    color: colors.text,
                  ),
                ),
              ),
              if (onSelectExercises != null)
                ExerciseRecordSelectorButton(
                  key: const Key('progress-exercise-records-select'),
                  tooltip: 'Select exercises for records',
                  onPressed: onSelectExercises,
                ),
            ],
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: SizedBox(
              width: 150,
              child: GymViaSegmentedPill<bool?>(
                height: 58,
                expand: true,
                horizontalPadding: 2,
                options: [
                  GymViaPillOption(
                    value: false,
                    label: weightUnit(imperial: imperial),
                    semanticLabel: 'Preview records by load',
                    key: const Key('progress-pr-mode-load'),
                  ),
                  const GymViaPillOption(
                    value: true,
                    label: 'reps',
                    semanticLabel: 'Preview records by repetitions',
                    key: Key('progress-pr-mode-reps'),
                  ),
                ],
                selected: wallMode,
                onSelected: (value) {
                  if (value != null) onDefaultModeChanged(value);
                },
              ),
            ),
          ),
          if (selectionError != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                selectionError!,
                style: GymTypography.body(fontSize: 12, color: colors.accent),
              ),
            ),
          const SizedBox(height: 8),
          if (periodData == null && error != null)
            Text(
              'Exercise records are unavailable.',
              style: GymTypography.body(color: colors.muted),
            )
          else if (periodData case final loadedData?)
            if (displayedRecords.isEmpty)
              Text(
                'No exercise records for this period.',
                style: GymTypography.body(color: colors.muted),
              )
            else
              for (final record in displayedRecords)
                _exerciseRecordCard(context, loadedData, record),
        ],
        const SizedBox(height: 8),
      ],
    );
  }
}
