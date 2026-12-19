import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/local_workout_repository.dart';
import '../../core/sync/workout_sync_service.dart';
import '../../core/theme/gym_theme.dart';
import '../../core/theme/gym_typography.dart';
import '../dashboard/domain/home_models.dart';
import '../dashboard/presentation/muscle_map_screen.dart';
import '../dashboard/presentation/details/detail_scaffold.dart';
import '../dashboard/presentation/widgets/dashboard_components.dart';
import '../dashboard/presentation/widgets/home_widget_detail_sheet.dart';
import '../dashboard/presentation/widgets/radar_chart.dart';
import '../dashboard/presentation/widgets/body_map_visual.dart';
import '../dashboard/presentation/widgets/muscle_radar_mode_switch.dart';
import '../dashboard/presentation/widgets/muscle_radar_regions.dart';
import '../workouts/workout_move_card.dart';
import '../workouts/workout_repository.dart';
import 'progress_charts.dart';
import 'progress_formatters.dart';
import 'progress_repository.dart';
import 'transformation_view.dart';
import 'workout_sharing_dialog.dart';

class ProgressScreen extends ConsumerStatefulWidget {
  const ProgressScreen({this.onOpenWorkouts, super.key});

  final VoidCallback? onOpenWorkouts;

  @override
  ProgressScreenState createState() => ProgressScreenState();
}

class ProgressScreenState extends ConsumerState<ProgressScreen> {
  bool transformation = false;
  bool _showMuscleMap = false;
  bool _detailedRadar = false;
  _Metric? _selectedMetric;
  WorkoutHistory? _selectedWorkout;
  ProgressData? _data;
  int? _loadedWeeks;
  int _selectedWeeks = 8;
  int _refreshGeneration = 0;
  bool _loading = true;
  bool _actionInFlight = false;
  String? _error;
  String? _historyNotice;
  List<QueuedWorkoutOperation> _pendingWorkouts = [];

  Map<String, String> get _exerciseLabelsById => {
    for (final item in _data?.metrics ?? const <ExerciseMetric>[])
      if (item.exerciseId != null && item.exerciseId!.isNotEmpty)
        item.exerciseId!: item.label,
  };

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh({int? weeks, String? preserveNotice}) async {
    final nextWeeks = weeks ?? _selectedWeeks;
    final requestGeneration = ++_refreshGeneration;
    setState(() {
      _loading = true;
      _error = null;
      _historyNotice = preserveNotice;
      _selectedWeeks = nextWeeks;
    });
    final repository = ref.read(workoutRepositoryProvider);
    try {
      await repository.sync();
    } catch (_) {
      /* Progress still offers its own retry state and local queue. */
    }
    try {
      final pending = await repository.pending();
      if (mounted && requestGeneration == _refreshGeneration) {
        setState(() => _pendingWorkouts = pending);
      }
    } catch (_) {
      /* Keep current pending list if local store is unavailable. */
    }
    try {
      final data = await ref
          .read(progressRepositoryProvider)
          .load(weeks: nextWeeks);
      if (mounted && requestGeneration == _refreshGeneration) {
        setState(() {
          _data = data;
          _loadedWeeks = nextWeeks;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted && requestGeneration == _refreshGeneration) {
        setState(() {
          _loading = false;
          _error =
              'Could not load progress. Check your connection and try again.';
        });
      }
    }
  }

  List<_Metric> get _metrics {
    final data = _data;
    if (data == null) return const [];
    final labels = [
      for (final (index, week) in data.weeks.indexed) _weekLabel(week, index),
    ];
    final periodWeeks = _loadedWeeks ?? _selectedWeeks;
    final today = DateTime.now();
    final thisMonday = DateTime(
      today.year,
      today.month,
      today.day - (today.weekday - 1),
    );
    final firstWeek = data.weeks.isNotEmpty
        ? (data.weeks.first.startDate ??
              thisMonday.subtract(Duration(days: 7 * (periodWeeks - 1))))
        : thisMonday.subtract(Duration(days: 7 * (periodWeeks - 1)));
    final lastWeek = data.weeks.isNotEmpty
        ? (data.weeks.last.startDate ?? thisMonday)
        : thisMonday;
    return [
      for (final item in data.metrics) ...[
        _Metric(
          item.label,
          item.weeklyBestKg,
          'kg',
          null,
          'Exercise weight record',
          (c) => c.accent,
          exerciseId: item.exerciseId,
          kind: 'load',
          currentRecord: item.bestLoadKg,
          weekLabels: labels,
          periodWeeks: periodWeeks,
        ),
        _Metric(
          '${item.label} repetitions',
          [for (final value in item.weeklyBestRepetitions) value?.toDouble()],
          ' reps',
          null,
          'Exercise repetition record',
          (c) => c.electric,
          exerciseId: item.exerciseId,
          kind: 'repetitions',
          currentRecord: item.bestRepetitions?.toDouble(),
          weekLabels: labels,
          periodWeeks: periodWeeks,
        ),
      ],
      _Metric(
        'Body Weight',
        [for (final point in data.weightPoints) point.weightKg],
        'kg',
        null,
        'Body composition',
        (c) => c.green,
        kind: 'bodyweight',
        currentRecord: data.currentWeightKg,
        weekLabels: [
          for (final point in data.weightPoints)
            '${point.date.month}/${point.date.day}',
        ],
        pointDates: [for (final point in data.weightPoints) point.date],
        rangeStart: firstWeek,
        rangeEnd: lastWeek.add(const Duration(days: 7)),
        periodWeeks: periodWeeks,
      ),
    ];
  }

  String _weekLabel(ProgressWeek week, int index) {
    final date = week.startDate;
    if (date == null) return 'W${index + 1}';
    return '${date.month}/${date.day}';
  }

  List<MuscleFocusValue> get _radarValues {
    const roles = [
      MuscleColorRole.accent,
      MuscleColorRole.peach,
      MuscleColorRole.electric,
      MuscleColorRole.purple,
      MuscleColorRole.green,
      MuscleColorRole.amber,
    ];
    final muscles = _data?.muscles ?? const <MuscleCount>[];
    final maxSets = muscles.fold<int>(
      0,
      (best, item) => math.max(best, item.sets),
    );
    return [
      for (final (index, item) in muscles.indexed)
        MuscleFocusValue(
          label: item.label,
          targetId: item.targetId,
          sets: item.sets,
          value: maxSets == 0 ? 0 : item.sets / maxSets * 100,
          colorRole: roles[index % roles.length],
        ),
    ];
  }

  List<MuscleFocusValue> get _simpleRadarValues {
    final regions = MuscleRadarRegions.aggregate([
      for (final item in _data?.muscles ?? const <MuscleCount>[])
        BodyMapGroup(item.label, item.sets, 'rest', targetId: item.targetId),
    ]);
    const roles = [
      MuscleColorRole.accent,
      MuscleColorRole.peach,
      MuscleColorRole.electric,
      MuscleColorRole.purple,
      MuscleColorRole.green,
      MuscleColorRole.amber,
    ];
    final maxSets = regions.fold<int>(
      0,
      (best, item) => math.max(best, item.sets),
    );
    return [
      for (final (index, item) in regions.indexed)
        MuscleFocusValue(
          label: item.label,
          sets: item.sets,
          value: maxSets == 0 ? 0 : item.sets / maxSets * 100,
          colorRole: roles[index],
        ),
    ];
  }

  void closeDetail() {
    if (_selectedMetric != null || _selectedWorkout != null || _showMuscleMap) {
      setState(() {
        _selectedMetric = null;
        _selectedWorkout = null;
        _showMuscleMap = false;
        _historyNotice = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<WorkoutSyncState>(workoutSyncStateProvider, (previous, next) {
      if (previous != null && next.syncedRevision > previous.syncedRevision) {
        unawaited(refresh());
      } else if (previous?.pendingCount != next.pendingCount ||
          previous?.status != next.status) {
        unawaited(_reloadPendingWorkouts());
      }
    });
    final colors = context.gym;
    if (_showMuscleMap) {
      return MuscleMapScreen(
        onBack: closeDetail,
        values: _radarValues,
        previousMuscles: _data?.previousMuscles,
        periodLabel: 'LAST ${_loadedWeeks ?? _selectedWeeks} WEEKS',
        backLabel: 'Back to progress',
        showSummary: false,
        statusMessage: _loading ? 'Loading muscle data…' : _error,
        onRetry: (!_loading && _error != null)
            ? () => unawaited(refresh())
            : null,
      );
    }
    if (_selectedMetric case final metric?) {
      final currentMetric = _metrics.firstWhere(
        (item) => item.identity == metric.identity,
        orElse: () => metric,
      );
      return _ProgressDetailView(
        metric: currentMetric,
        onBack: closeDetail,
        onOpenWorkouts: widget.onOpenWorkouts,
        isLoading: _loading,
        errorMessage: _error,
        onRetry: refresh,
      );
    }
    if (_selectedWorkout case final workout?) {
      return _WorkoutDetail(
        workout: workout,
        exerciseLabels: _exerciseLabelsById,
        notice: _historyNotice,
        onBack: closeDetail,
        onDelete: () => _deleteWorkout(workout),
        onEdit: () => _editWorkout(workout),
      );
    }
    return ColoredBox(
      color: colors.background,
      child: SafeArea(
        child: ListView(
          key: const Key('progress-screen'),
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border.all(color: colors.hairline),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Row(
                children: [
                  _switchButton(
                    'PROGRESS',
                    !transformation,
                    () => setState(() => transformation = false),
                  ),
                  _switchButton(
                    'TRANSFORMATION',
                    transformation,
                    () => setState(() => transformation = true),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (transformation)
              const TransformationView()
            else
              ..._progressContent(),
          ],
        ),
      ),
    );
  }

  Widget _periodChip(BuildContext context, int weeks) {
    final colors = context.gym;
    final selected = _selectedWeeks == weeks;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeFill = isDark ? const Color(0xFFC93000) : colors.accent;
    return Semantics(
      selected: selected,
      button: true,
      label: '$weeks weeks',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('progress-period-$weeks'),
          onTap: () => refresh(weeks: weeks),
          borderRadius: BorderRadius.circular(11),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? activeFill : Colors.transparent,
                borderRadius: BorderRadius.circular(11),
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: activeFill.withValues(alpha: .24),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
              child: Text(
                '${weeks}W',
                textAlign: TextAlign.center,
                style: GymTypography.display(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  letterSpacing: .8,
                  color: selected ? Colors.white : colors.muted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _switchButton(String label, bool active, VoidCallback onTap) {
    final colors = context.gym;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeFill = isDark ? const Color(0xFFC93000) : colors.accent;
    return Expanded(
      child: Semantics(
        selected: active,
        button: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(11),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active ? activeFill : Colors.transparent,
                borderRadius: BorderRadius.circular(11),
                boxShadow: active
                    ? [
                        BoxShadow(
                          color: activeFill.withValues(alpha: .25),
                          blurRadius: 18,
                          offset: const Offset(0, 5),
                        ),
                      ]
                    : null,
              ),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: GymTypography.display(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: .8,
                  color: active ? Colors.white : colors.muted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openTrendDetails({
    required String id,
    required String title,
    required double? Function(ProgressWeek) valueOf,
    required String unitLabel,
    required Color color,
    required String emptyMessage,
    bool bars = false,
    bool integerAxis = false,
    bool showPeriodTotal = false,
    double preferredHeight = 620,
  }) {
    final periodData = _loadedWeeks == _selectedWeeks ? _data : null;
    final weeks = periodData?.weeks ?? const <ProgressWeek>[];
    showHomeWidgetDetailSheet(
      context,
      // The bottom safe-area inset is added so gesture-nav devices keep the
      // same tight gap under the chart.
      preferredHeight: preferredHeight + MediaQuery.paddingOf(context).bottom,
      backdropKey: const Key('progress-detail-backdrop'),
      builder: (_) => HomeWidgetDetailSheetScaffold(
        screenKey: Key('progress-$id-detail-sheet'),
        backKey: Key('progress-$id-detail-close'),
        scrollKey: Key('progress-$id-detail-scroll'),
        headerLabel: title,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'LAST $_selectedWeeks WEEKS',
              style: _detailLabel(context.gym),
            ),
            const SizedBox(height: 10),
            _WeeklyChartCard(
              key: Key('progress-$id-detail-chart'),
              title: title,
              weeks: weeks,
              valueOf: valueOf,
              unitLabel: unitLabel,
              color: color,
              isLoading: _loading,
              errorMessage: _error,
              hasWorkoutHistory: periodData?.history.isNotEmpty ?? false,
              emptyMessage: emptyMessage,
              bars: bars,
              integerAxis: integerAxis,
              chartHeight: 220,
            ),
            if (showPeriodTotal && periodData != null) ...[
              const SizedBox(height: 14),
              Text(
                '${weeks.fold<int>(0, (sum, week) => sum + (week.bodyweightRepetitions ?? 0))} reps in this period',
                style: GymTypography.body(color: context.gym.muted),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _progressContent() {
    final colors = context.gym;
    final data = _data;
    final periodData = _loadedWeeks == _selectedWeeks ? data : null;
    final trendWeeks = periodData?.weeks ?? const <ProgressWeek>[];
    final trendSubtitle = _error != null
        ? 'Unavailable'
        : _loading
        ? 'Loading…'
        : '$_selectedWeeks-week trend';
    final radar = _detailedRadar ? _radarValues : _simpleRadarValues;
    final radarColors = _detailedRadar
        ? null
        : [
            for (final item in radar)
              BodyMapVisual.muscleColor(
                item.label,
                Theme.of(context).brightness,
              ),
          ];
    final radarSummary = radar
        .map((item) => '${item.label} ${item.value.round()}%')
        .join(', ');
    final volumeCard = _ProgressTrendSummaryCard(
      key: const Key('progress-volume-chart'),
      title: 'Resistance volume',
      subtitle: trendSubtitle,
      icon: Icons.fitness_center_rounded,
      color: colors.accent,
      unit: 'kg·reps',
      values: [for (final week in trendWeeks) week.volumeKg],
      emptyMessage: periodData != null && periodData.history.isEmpty
          ? 'Log a workout to see weekly resistance volume.'
          : null,
      onTap: () => _openTrendDetails(
        id: 'volume',
        title: 'RESISTANCE VOLUME',
        valueOf: (week) => week.volumeKg,
        unitLabel: 'kg·reps',
        color: colors.accent,
        emptyMessage: 'Log a workout to see weekly resistance volume.',
        preferredHeight: 470,
      ),
    );
    final sessionsCard = _ProgressTrendSummaryCard(
      key: const Key('progress-sessions-chart'),
      title: 'Sessions per week',
      subtitle: trendSubtitle,
      icon: Icons.bolt_rounded,
      color: colors.electric,
      unit: 'sessions',
      values: [for (final week in trendWeeks) week.sessions?.toDouble()],
      emptyMessage: periodData != null && periodData.history.isEmpty
          ? 'Log a workout to see weekly session frequency.'
          : null,
      onTap: () => _openTrendDetails(
        id: 'sessions',
        title: 'SESSIONS PER WEEK',
        valueOf: (week) => week.sessions?.toDouble(),
        unitLabel: 'sessions',
        color: colors.electric,
        bars: true,
        integerAxis: true,
        emptyMessage: 'Log a workout to see weekly session frequency.',
        preferredHeight: 470,
      ),
    );
    final bodyweightCard = _ProgressTrendSummaryCard(
      key: const Key('progress-bodyweight-card'),
      title: 'Bodyweight repetitions',
      subtitle: trendSubtitle,
      icon: Icons.accessibility_new_rounded,
      color: colors.peach,
      unit: 'reps',
      values: [
        for (final week in trendWeeks) week.bodyweightRepetitions?.toDouble(),
      ],
      emptyMessage: periodData != null && periodData.history.isEmpty
          ? 'Log a bodyweight exercise to see repetitions.'
          : null,
      onTap: () => _openTrendDetails(
        id: 'bodyweight',
        title: 'BODYWEIGHT REPETITIONS',
        valueOf: (week) => week.bodyweightRepetitions?.toDouble(),
        unitLabel: 'reps',
        color: colors.peach,
        integerAxis: true,
        showPeriodTotal: true,
        emptyMessage: 'Log a bodyweight exercise to see repetitions.',
      ),
    );
    final stackedTrendCards =
        MediaQuery.textScalerOf(context).scale(1) >= 1.5 ||
        MediaQuery.sizeOf(context).width < 350;
    return [
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          Text(
            'PROGRESS',
            style: GymTypography.display(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: colors.text,
              height: 1,
            ),
          ),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colors.hairline),
              boxShadow: Theme.of(context).brightness == Brightness.light
                  ? const [
                      BoxShadow(
                        color: Color(0x0A101020),
                        blurRadius: 24,
                        offset: Offset(0, 8),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (index, weeks) in const [4, 8, 12].indexed) ...[
                  if (index > 0) const SizedBox(width: 4),
                  _periodChip(context, weeks),
                ],
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      if (periodData != null) ...[
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.card,
            border: Border.all(color: colors.hairline),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                button: true,
                label: 'Open expanded muscle map',
                child: InkWell(
                  key: const Key('progress-muscle-map-preview'),
                  onTap: () => setState(() => _showMuscleMap = true),
                  borderRadius: BorderRadius.circular(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('SETS BY MUSCLE GROUP', style: _detailLabel(colors)),
                      Center(
                        child: RadarChart(
                          data: radar,
                          pointColors: radarColors,
                          size: 220,
                          minVisualFraction: 0.18,
                          semanticLabel:
                              'Sets by muscle group radar chart: $radarSummary',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              MuscleRadarModeSwitch(
                detailed: _detailedRadar,
                onChanged: (detailed) =>
                    setState(() => _detailedRadar = detailed),
              ),
              if (!_detailedRadar) ...[
                const SizedBox(height: 6),
                Text(
                  'Compared with your most trained region',
                  style: GymTypography.body(fontSize: 11, color: colors.muted),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [
                  for (final (index, item) in radar.indexed)
                    _MuscleLegendItem(item: item, color: radarColors?[index]),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
      if (_loading) const LinearProgressIndicator(),
      if (_error != null) ...[
        Container(
          padding: const EdgeInsets.all(14),
          decoration: _detailCardDecoration(colors, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_error!, style: GymTypography.body(color: colors.muted)),
              TextButton(
                onPressed: refresh,
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
      ],
      if (stackedTrendCards) ...[
        volumeCard,
        const SizedBox(height: 10),
        sessionsCard,
      ] else
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: volumeCard),
              const SizedBox(width: 10),
              Expanded(child: sessionsCard),
            ],
          ),
        ),
      const SizedBox(height: 10),
      bodyweightCard,
      // Body Weight metric card is temporarily hidden from Progress.
      // if (data != null &&
      //     (data.currentWeightKg != null || data.weightPoints.isNotEmpty)) ...[
      //   const SizedBox(height: 10),
      //   _MetricCard(
      //     metric: _metrics.last,
      //     onTap: () => _openMetric(_metrics.last),
      //   ),
      // ],
      const SizedBox(height: 16),
      Text(
        'EXERCISE RECORDS',
        style: GymTypography.display(fontSize: 20, color: colors.text),
      ),
      const SizedBox(height: 8),
      if (periodData == null && _error != null)
        Text(
          'Exercise records are unavailable.',
          style: GymTypography.body(color: colors.muted),
        )
      else if (periodData case final loadedData?)
        if (loadedData.metrics.isEmpty)
          Text(
            'No exercise records for this period.',
            style: GymTypography.body(color: colors.muted),
          )
        else
          for (final record in loadedData.metrics)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ExerciseRecordCard(
                record: record,
                onLoadTap: () => _openMetric(
                  _metrics.firstWhere(
                    (metric) =>
                        metric.identity == _recordIdentity(record, 'load'),
                  ),
                ),
                onRepetitionsTap: () => _openMetric(
                  _metrics.firstWhere(
                    (metric) =>
                        metric.identity ==
                        _recordIdentity(record, 'repetitions'),
                  ),
                ),
              ),
            ),
      const SizedBox(height: 8),
      DashboardCard(
        key: const Key('progress-workout-history-card'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'WORKOUT HISTORY',
              style: GymTypography.display(fontSize: 20, color: colors.text),
            ),
            const SizedBox(height: 12),
            for (final pending in _pendingWorkouts)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  margin: EdgeInsets.zero,
                  child: ListTile(
                    leading: const Icon(Icons.cloud_upload_outlined),
                    title: Text(
                      pending.method == 'POST'
                          ? 'Workout saved locally'
                          : 'Workout edit pending',
                    ),
                    subtitle: Text(_pendingSubtitle(pending)),
                    trailing: pending.method == 'POST'
                        ? Text(
                            'Sync to share',
                            key: Key(
                              'pending-sync-to-share-${pending.operationId}',
                            ),
                            style: GymTypography.body(
                              fontSize: 12,
                              color: colors.muted,
                            ),
                          )
                        : null,
                    onTap: _retryPending,
                  ),
                ),
              ),
            if (_historyNotice != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    _historyNotice!,
                    key: const Key('progress-history-notice'),
                    style: GymTypography.body(color: colors.accent),
                  ),
                ),
              ),
            if (_data?.history.isEmpty ?? true) ...[
              Text(
                _error != null
                    ? 'Workout history is unavailable.'
                    : _loading
                    ? 'Loading workout history…'
                    : 'No completed workouts yet. Log a workout to start tracking progress.',
                style: GymTypography.body(color: colors.muted),
              ),
              if (!_loading && _error == null && data != null) ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  key: const Key('progress-start-workout'),
                  onPressed: widget.onOpenWorkouts,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  icon: const Icon(Icons.fitness_center),
                  label: const Text('Start Workout'),
                ),
              ],
            ],
            for (final workout in _data?.history ?? const <WorkoutHistory>[])
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _buildWorkoutHistoryTile(workout),
              ),
          ],
        ),
      ),
    ];
  }

  Widget _buildWorkoutHistoryTile(WorkoutHistory workout) {
    final dateLabel = workout.performedAtUtc
        .toLocal()
        .toString()
        .split(' ')
        .first;
    final programName = workout.programName?.trim();
    final hasProgramName = programName != null && programName.isNotEmpty;
    final totalReps = workout.sets.fold<int>(
      0,
      (sum, set) => sum + set.repetitions,
    );
    final muscles = <String>[];
    for (final set in workout.sets) {
      final group = set.primaryMuscleGroup?.trim();
      if (group != null && group.isNotEmpty && !muscles.contains(group)) {
        muscles.add(group);
      }
    }
    final hasWeightedSet = workout.sets.any((set) => set.loadKg != null);
    final totalVolumeKg = workout.sets.fold<double>(
      0,
      (sum, set) =>
          sum + (set.loadKg == null ? 0 : set.loadKg! * set.repetitions),
    );
    final badgeText = !hasWeightedSet
        ? 'BW'
        : totalVolumeKg > 0
        ? '${formatCompactAxisValue(totalVolumeKg)} kg'
        : '0 kg';
    final title = hasProgramName ? programName : dateLabel;
    return WorkoutTile(
      title: title,
      subtitleParts: [
        formatSetCount(workout.sets.length),
        '$totalReps ${totalReps == 1 ? 'rep' : 'reps'}',
        if (muscles.isNotEmpty) muscles.join(', '),
        if (hasProgramName) dateLabel,
      ],
      badgeText: badgeText,
      completed: true,
      semanticLabel: '$title, ${formatSetCount(workout.sets.length)}',
      onTap: () => setState(() {
        _selectedWorkout = workout;
        _historyNotice = null;
      }),
    );
  }

  void _openMetric(_Metric metric) => setState(() => _selectedMetric = metric);

  String _pendingSubtitle(QueuedWorkoutOperation pending) {
    final syncState = ref.watch(workoutSyncStateProvider);
    if (syncState.isSyncing) {
      return 'Syncing…';
    }
    if (!syncState.isOnline) {
      return 'Offline · Will sync on reconnect';
    }
    if (WorkoutSyncService.isPermanentErrorText(pending.lastError) ||
        pending.attemptCount >= WorkoutSyncService.defaultMaxAutoRetries) {
      return 'Retry limit reached · Tap to retry';
    }
    if (pending.lastError != null) {
      return 'Sync delayed · Retrying automatically (Tap to retry)';
    }
    return 'Waiting to sync';
  }

  Future<void> _reloadPendingWorkouts() async {
    try {
      final pending = await ref.read(workoutRepositoryProvider).pending();
      if (mounted) setState(() => _pendingWorkouts = pending);
    } catch (_) {
      // Keep current list if local store is unavailable.
    }
  }

  Future<void> _retryPending() async {
    try {
      await ref.read(workoutRepositoryProvider).sync(manual: true);
    } catch (_) {
      /* refresh shows pending status */
    }
    if (!mounted) return;
    await refresh();
  }

  Future<void> _deleteWorkout(WorkoutHistory workout) async {
    if (workout.id == null || _actionInFlight) return;
    _actionInFlight = true;
    if (_historyNotice != null) {
      setState(() => _historyNotice = null);
    }
    try {
      final approved = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          title: const Text('Delete workout?'),
          content: const Text(
            'This removes the workout and recalculates progress.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      if (!mounted || approved != true) return;
      await ref.read(workoutRepositoryProvider).deleteWorkout(workout.id!);
      if (!mounted) return;
      closeDetail();
      await refresh();
    } catch (_) {
      if (mounted) {
        setState(
          () => _historyNotice =
              'Could not delete workout. Retry when connected.',
        );
      }
    } finally {
      _actionInFlight = false;
    }
  }

  Future<void> _editWorkout(WorkoutHistory workout) async {
    if (workout.id == null || _actionInFlight) return;
    _actionInFlight = true;
    if (_historyNotice != null) {
      setState(() => _historyNotice = null);
    }
    Future<void>? activeSave;
    try {
      final repository = ref.read(workoutRepositoryProvider);
      Map<String, dynamic> full;
      try {
        full = await repository.workout(workout.id!);
      } catch (_) {
        full = {
          'id': workout.id,
          'performedAtUtc': workout.performedAtUtc.toUtc().toIso8601String(),
          'programVersionId': workout.programVersionId,
          'sets': [
            for (final set in workout.sets)
              {
                'exerciseId': set.exerciseId,
                'repetitions': set.repetitions,
                'loadKg': set.loadKg,
              },
          ],
        };
      }
      if (!mounted) return;
      final sets = (full['sets'] as List)
          .map((raw) => Map<String, dynamic>.from(raw as Map))
          .toList();
      final exerciseLabels = _exerciseLabelsById;
      var saving = false;
      String? sheetError;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (sheetContext) => StatefulBuilder(
          builder: (sheetContext, update) {
            final sheetColors = sheetContext.gym;
            return PopScope(
              canPop: !saving,
              child: SafeArea(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    16,
                    16,
                    MediaQuery.viewInsetsOf(sheetContext).bottom + 16,
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'EDIT WORKOUT',
                          textAlign: TextAlign.center,
                          style: GymTypography.display(fontSize: 22),
                        ),
                        if (sheetError != null) ...[
                          const SizedBox(height: 8),
                          Semantics(
                            liveRegion: true,
                            child: Container(
                              key: const Key('edit-workout-sheet-error'),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: sheetColors.accent.withValues(
                                  alpha: 0.12,
                                ),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: sheetColors.accent.withValues(
                                    alpha: 0.4,
                                  ),
                                ),
                              ),
                              child: Text(
                                sheetError!,
                                style: GymTypography.body(
                                  fontSize: 12,
                                  color: sheetColors.text,
                                ),
                              ),
                            ),
                          ),
                        ],
                        for (var i = 0; i < sets.length; i++)
                          Builder(
                            builder: (_) {
                              final reps = sets[i]['repetitions'] as int;
                              final loadKg = (sets[i]['loadKg'] as num?)
                                  ?.toDouble();
                              return ListTile(
                                enabled: !saving,
                                title: Text(
                                  formatExerciseDisplayName(
                                    sets[i]['exerciseId'] as String,
                                    exerciseLabels,
                                  ),
                                ),
                                subtitle: Text(
                                  '$reps ${reps == 1 ? 'rep' : 'reps'} · ${formatSetLoad(loadKg)}',
                                ),
                                onTap: saving
                                    ? null
                                    : () async {
                                        final updated =
                                            await showDialog<(int, double?)>(
                                              context: sheetContext,
                                              builder: (ctx) => _EditSetDialog(
                                                initialReps: reps,
                                                initialLoadKg: loadKg,
                                              ),
                                            );
                                        if (updated != null &&
                                            sheetContext.mounted) {
                                          update(() {
                                            sets[i]['repetitions'] = updated.$1;
                                            sets[i]['loadKg'] = updated.$2;
                                            sheetError = null;
                                          });
                                        }
                                      },
                                trailing: IconButton(
                                  tooltip: 'Remove set',
                                  constraints: const BoxConstraints(
                                    minWidth: 48,
                                    minHeight: 48,
                                  ),
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: saving
                                      ? null
                                      : () => update(() {
                                          sets.removeAt(i);
                                          sheetError = null;
                                        }),
                                ),
                              );
                            },
                          ),
                        if (sets.isEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            'A workout needs at least one set. Close to cancel or delete the workout.',
                            key: const Key('edit-workout-empty-hint'),
                            textAlign: TextAlign.center,
                            style: GymTypography.body(
                              fontSize: 12,
                              color: sheetColors.muted,
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(48, 48),
                          ),
                          onPressed: sets.isEmpty || saving
                              ? null
                              : () {
                                  if (saving) return;
                                  update(() {
                                    saving = true;
                                    sheetError = null;
                                  });
                                  Future<void> runSave() async {
                                    var popped = false;
                                    try {
                                      await repository.finish(
                                        draftId: 'history-edit-${workout.id}',
                                        workoutId: workout.id,
                                        body: {
                                          'performedAtUtc':
                                              full['performedAtUtc'],
                                          'programVersionId':
                                              full['programVersionId'],
                                          'sets': sets,
                                        },
                                      );
                                      final pending = await repository
                                          .pending();
                                      final notice = pending.isEmpty
                                          ? null
                                          : 'Edit saved locally. Will sync when reconnected.';
                                      final bool sheetWasMounted;
                                      if (sheetContext.mounted) {
                                        sheetWasMounted = true;
                                        popped = true;
                                        Navigator.pop(sheetContext);
                                      } else {
                                        sheetWasMounted = false;
                                      }
                                      if (!mounted) return;
                                      if (sheetWasMounted) {
                                        closeDetail();
                                      }
                                      setState(() {
                                        _pendingWorkouts = pending;
                                        _historyNotice = notice;
                                      });
                                      await refresh(preserveNotice: notice);
                                    } catch (_) {
                                      if (sheetContext.mounted) {
                                        update(() {
                                          saving = false;
                                          sheetError = 'Could not save changes. Check your connection and try again.';
                                        });
                                      } else if (mounted) {
                                        setState(
                                          () => _historyNotice = 'Could not save workout changes. Try again.',
                                        );
                                      }
                                    } finally {
                                      if (!popped &&
                                          sheetContext.mounted &&
                                          saving) {
                                        update(() => saving = false);
                                      }
                                    }
                                  }

                                  final saveFuture = runSave();
                                  activeSave = saveFuture;
                                  unawaited(
                                    saveFuture.whenComplete(() {
                                      if (identical(activeSave, saveFuture)) {
                                        activeSave = null;
                                      }
                                    }),
                                  );
                                },
                          child: Text(saving ? 'SAVING…' : 'SAVE CHANGES'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _historyNotice = 'Could not edit workout. Retry when connected.',
        );
      }
    } finally {
      final inFlightSave = activeSave;
      if (inFlightSave != null) {
        try {
          await inFlightSave;
        } catch (_) {}
      }
      _actionInFlight = false;
    }
  }
}

class _EditSetDialog extends StatefulWidget {
  const _EditSetDialog({
    required this.initialReps,
    required this.initialLoadKg,
  });

  final int initialReps;
  final double? initialLoadKg;

  @override
  State<_EditSetDialog> createState() => _EditSetDialogState();
}

class _EditSetDialogState extends State<_EditSetDialog> {
  late final TextEditingController _reps;
  late final TextEditingController _load;
  String? _repsError;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _reps = TextEditingController(text: '${widget.initialReps}');
    _load = TextEditingController(
      text: widget.initialLoadKg == null
          ? ''
          : formatProgressDecimal(widget.initialLoadKg!),
    );
  }

  @override
  void dispose() {
    _reps.dispose();
    _load.dispose();
    super.dispose();
  }

  void _apply() {
    final result = validateWorkoutSetInput(_reps.text, _load.text);
    if (!result.isValid) {
      setState(() {
        _repsError = result.repsError;
        _loadError = result.loadError;
      });
      return;
    }
    Navigator.pop(context, (result.repetitions!, result.loadKg));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Edit set'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _reps,
            keyboardType: TextInputType.number,
            onChanged: (_) {
              if (_repsError != null) setState(() => _repsError = null);
            },
            decoration: InputDecoration(
              labelText: 'Repetitions',
              errorText: _repsError,
              errorMaxLines: 2,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _load,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) {
              if (_loadError != null) setState(() => _loadError = null);
            },
            decoration: InputDecoration(
              labelText: 'Load kg (blank for bodyweight)',
              errorText: _loadError,
              errorMaxLines: 2,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _apply,
          style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
          child: const Text('Apply'),
        ),
      ],
    );
  }
}

class _ProgressDetailView extends StatelessWidget {
  const _ProgressDetailView({
    required this.metric,
    required this.onBack,
    required this.isLoading,
    required this.errorMessage,
    required this.onRetry,
    this.onOpenWorkouts,
  });

  final _Metric metric;
  final VoidCallback onBack;
  final VoidCallback? onOpenWorkouts;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final accent = metric.color(colors);
    final first = metric.first;
    final latest = metric.latest;
    final best = metric.best;
    final delta = metric.delta;
    final change = delta == null
        ? '—'
        : formatSignedProgressDelta(delta, metric.unit);
    final goalProgress = metric.goal == null || latest == null
        ? null
        : (latest / metric.goal!).clamp(0.0, 1.0);
    final quote = _detailQuotes[0];
    final textScaler = MediaQuery.textScalerOf(context);
    final stackStats = textScaler.scale(14) >= 21;

    final statTiles = [
      _DetailStat(
        label: 'START',
        value: first == null
            ? '—'
            : '${formatProgressDecimal(first)}${metric.unit}',
      ),
      _DetailStat(label: 'CHANGE', value: change, valueColor: accent),
      _DetailStat(
        label: 'BEST',
        value: best == null
            ? '—'
            : '${formatProgressDecimal(best)}${metric.unit}',
      ),
    ];

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0.9, -0.98),
          radius: 1.15,
          colors: [
            Color.alphaBlend(
              colors.accent.withValues(alpha: .10),
              colors.background,
            ),
            colors.background,
          ],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: ListView(
          key: const Key('progress-detail-screen'),
          padding: const EdgeInsets.fromLTRB(14, 18, 14, 28),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Tooltip(
                  message: 'Back',
                  child: Semantics(
                    button: true,
                    label: 'Back',
                    child: Material(
                      color: colors.fill,
                      shape: RoundedRectangleBorder(
                        side: BorderSide(color: colors.hairline),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: InkWell(
                        key: const Key('progress-detail-back'),
                        onTap: onBack,
                        borderRadius: BorderRadius.circular(13),
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: Icon(
                            Icons.chevron_left,
                            size: 22,
                            color: colors.text,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        metric.context.toUpperCase(),
                        style: _detailLabel(colors),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        metric.label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GymTypography.display(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          height: 1.05,
                          color: colors.text,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  flex: 0,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: latest == null
                              ? '—'
                              : formatProgressDecimal(latest),
                          style: GymTypography.display(
                            fontSize: 25,
                            fontWeight: FontWeight.w700,
                            height: 1,
                            color: accent,
                          ),
                        ),
                        TextSpan(
                          text: latest == null ? '' : metric.unit,
                          style: GymTypography.display(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: accent,
                          ),
                        ),
                      ],
                    ),
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
              decoration: _detailCardDecoration(colors, 20),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 2,
                          children: [
                            Text(
                              '${metric.periodWeeks}-WEEK PROGRESS',
                              style: _detailLabel(colors),
                            ),
                            Text(
                              change,
                              style: GymTypography.display(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: colors.text,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          metric.kind == 'bodyweight'
                              ? 'Weight history'
                              : 'Weekly best',
                          style: _detailLabel(colors),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Semantics(
                    image: true,
                    label:
                        '${metric.label} ${metric.periodWeeks}-week progress chart${latest == null ? '' : ', latest ${formatProgressDecimal(latest)}${metric.unit}'}',
                    child: AspectRatio(
                      aspectRatio: 320 / 210,
                      child: CustomPaint(
                        key: const Key('progress-detail-chart'),
                        painter: DetailChartPainter(
                          values: metric.values,
                          weekLabels: metric.weekLabels,
                          pointDates: metric.pointDates,
                          rangeStart: metric.rangeStart,
                          rangeEnd: metric.rangeEnd,
                          color: accent,
                          card: colors.card,
                          hairline: colors.hairline,
                          muted: colors.muted,
                          integerAxis: metric.kind == 'repetitions',
                          textScaler: textScaler,
                        ),
                      ),
                    ),
                  ),
                  if (isLoading)
                    const LinearProgressIndicator()
                  else if (errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        children: [
                          Text(
                            errorMessage!,
                            textAlign: TextAlign.center,
                            style: GymTypography.body(color: colors.muted),
                          ),
                          TextButton(
                            onPressed: onRetry,
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 48),
                            ),
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    )
                  else if (metric.recorded.isEmpty && latest != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        metric.kind == 'bodyweight'
                            ? 'No weight entries in this period. Your latest profile weight is shown above.'
                            : 'The period record is available, but no weekly trend values were returned.',
                        textAlign: TextAlign.center,
                        style: GymTypography.body(color: colors.muted),
                      ),
                    )
                  else if (latest == null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        metric.label == 'Body Weight'
                            ? 'Add your weight in Profile to see it here.'
                            : 'Log a workout with ${metric.label} to see your progress.',
                        textAlign: TextAlign.center,
                        style: GymTypography.body(color: colors.muted),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (stackStats)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < statTiles.length; i++) ...[
                    if (i > 0) const SizedBox(height: 8),
                    statTiles[i],
                  ],
                ],
              )
            else
              Row(
                children: [
                  for (var i = 0; i < statTiles.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(child: statTiles[i]),
                  ],
                ],
              ),
            const SizedBox(height: 12),
            if (!isLoading &&
                errorMessage == null &&
                latest == null &&
                metric.label != 'Body Weight' &&
                onOpenWorkouts != null) ...[
              FilledButton(
                key: const Key('progress-open-workouts'),
                style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: onOpenWorkouts,
                child: const Text('Open Workouts'),
              ),
              const SizedBox(height: 12),
            ],
            if (goalProgress != null)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: _detailCardDecoration(colors, 16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'GOAL PROGRESS',
                            style: _detailLabel(colors),
                          ),
                        ),
                        Text(
                          '${(goalProgress * 100).round()}%',
                          style: GymTypography.display(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: colors.text,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: goalProgress,
                        minHeight: 6,
                        backgroundColor: colors.track,
                        valueColor: AlwaysStoppedAnimation(accent),
                      ),
                    ),
                  ],
                ),
              ),
            Container(
              margin: const EdgeInsets.fromLTRB(8, 18, 8, 0),
              padding: const EdgeInsets.fromLTRB(18, 15, 18, 0),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: colors.hairline)),
              ),
              child: Column(
                children: [
                  ExcludeSemantics(
                    child: Text(
                      '“',
                      style: TextStyle(
                        fontFamily: 'Georgia',
                        fontSize: 36,
                        height: .7,
                        fontWeight: FontWeight.w700,
                        color: colors.accent.withValues(alpha: .8),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    quote,
                    textAlign: TextAlign.center,
                    style: GymTypography.body(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      height: 1.55,
                      color: colors.text,
                    ).copyWith(fontStyle: FontStyle.italic),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WorkoutDetail extends StatelessWidget {
  const _WorkoutDetail({
    required this.workout,
    required this.exerciseLabels,
    required this.onBack,
    required this.onDelete,
    required this.onEdit,
    this.notice,
  });

  final WorkoutHistory workout;
  final Map<String, String> exerciseLabels;
  final String? notice;
  final VoidCallback onBack;
  final VoidCallback onDelete;
  final VoidCallback onEdit;

  bool get _shareLocked =>
      workout.performedAtUtc.toUtc().isAfter(DateTime.now().toUtc());

  /// Groups the flat set list by exercise (first-appearance order) so the
  /// details mirror the live-logging exercise cards.
  List<_DetailExerciseGroup> _groups() {
    final groups = <String, _DetailExerciseGroup>{};
    for (final set in workout.sets) {
      final name = set.exerciseName?.trim().isNotEmpty == true
          ? set.exerciseName!.trim()
          : formatExerciseDisplayName(set.exerciseId, exerciseLabels);
      final group = groups.putIfAbsent(
        '${set.exerciseId}|$name',
        () => _DetailExerciseGroup(name),
      );
      group.sets.add(set);
      if (group.muscle == null &&
          set.primaryMuscleGroup?.trim().isNotEmpty == true) {
        group.muscle = set.primaryMuscleGroup!.trim();
      }
    }
    return groups.values.toList();
  }

  Widget _headerAction({
    required Key key,
    required String tooltip,
    required IconData icon,
    required VoidCallback? onPressed,
    required GymColors colors,
  }) {
    return IconButton(
      key: key,
      tooltip: tooltip,
      onPressed: onPressed,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      icon: Icon(icon),
      color: colors.text,
      disabledColor: colors.muted.withValues(alpha: .5),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final workoutId = workout.id;
    final groups = _groups();
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
              child: Row(
                children: [
                  IconButton(
                    key: const Key('workout-detail-back'),
                    onPressed: onBack,
                    tooltip: 'Back to progress',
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
                      'WORKOUT DETAILS',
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
                  if (workoutId != null) ...[
                    _headerAction(
                      key: const Key('workout-edit-button'),
                      tooltip: 'Edit workout',
                      icon: Icons.edit_outlined,
                      onPressed: onEdit,
                      colors: colors,
                    ),
                    _headerAction(
                      key: const Key('workout-delete-button'),
                      tooltip: 'Delete workout',
                      icon: Icons.delete_outline,
                      onPressed: onDelete,
                      colors: colors,
                    ),
                    _headerAction(
                      key: const Key('workout-share-button'),
                      tooltip: 'Share workout',
                      icon: Icons.share_outlined,
                      onPressed: _shareLocked
                          ? null
                          : () => showDialog<void>(
                              context: context,
                              builder: (_) =>
                                  WorkoutSharingDialog(workoutId: workoutId),
                            ),
                      colors: colors,
                    ),
                  ] else
                    _headerAction(
                      key: const Key('workout-sync-to-share'),
                      tooltip: 'Sync to share',
                      icon: Icons.cloud_upload_outlined,
                      onPressed: null,
                      colors: colors,
                    ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                key: const Key('workout-detail-scroll'),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                children: [
                  Text(
                    workout.performedAtUtc
                        .toLocal()
                        .toString()
                        .split('.')
                        .first,
                    style: GymTypography.body(color: colors.muted),
                  ),
                  if (workoutId == null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Saved locally and private until synced.',
                      style: GymTypography.body(
                        fontSize: 12,
                        color: colors.muted,
                      ),
                    ),
                  ],
                  if (notice != null) ...[
                    const SizedBox(height: 12),
                    Semantics(
                      liveRegion: true,
                      child: Container(
                        key: const Key('workout-detail-notice'),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colors.accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: colors.accent.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 18,
                              color: colors.accent,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                notice!,
                                style: GymTypography.body(color: colors.text),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  for (final (index, group) in groups.indexed)
                    WorkoutMoveCard(
                      key: Key('workout-detail-exercise-$index'),
                      name: group.name,
                      subtitle: [
                        '${group.sets.length} ${group.sets.length == 1 ? 'set' : 'sets'}',
                        ?group.muscle,
                      ].join(' · '),
                      status: 'Done',
                      sets: [
                        for (final set in group.sets)
                          WorkoutSetView(
                            reps: set.repetitions,
                            loadKg: set.loadKg,
                            completed: true,
                          ),
                      ],
                      setKeyPrefix: 'workout-detail-set-$index',
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailExerciseGroup {
  _DetailExerciseGroup(this.name);

  final String name;
  final List<WorkoutHistorySet> sets = [];
  String? muscle;
}

const _detailQuotes = [
  'Strength grows when you overcome what once felt impossible.',
  'Small progress is still progress. Keep showing up.',
  'The work you repeat becomes the strength you keep.',
  'Measure the day by your courage to return.',
  'Consistency turns ordinary sessions into extraordinary results.',
  'Your strongest rep is the decision to begin again.',
];

BoxDecoration _detailCardDecoration(GymColors colors, double radius) =>
    BoxDecoration(
      color: colors.card,
      border: Border.all(color: colors.hairline),
      borderRadius: BorderRadius.circular(radius),
    );

TextStyle _detailLabel(GymColors colors) => GymTypography.display(
  fontSize: 11,
  fontWeight: FontWeight.w600,
  letterSpacing: .8,
  color: colors.muted,
);

String _recordIdentity(ExerciseMetric record, String kind) =>
    '${record.exerciseId ?? record.label}:$kind';

class _DetailStat extends StatelessWidget {
  const _DetailStat({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: _detailCardDecoration(colors, 14),
      child: Column(
        children: [
          Text(label, textAlign: TextAlign.center, style: _detailLabel(colors)),
          const SizedBox(height: 5),
          Text(
            value,
            textAlign: TextAlign.center,
            style: GymTypography.display(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: valueColor ?? colors.text,
            ),
          ),
        ],
      ),
    );
  }
}

class _MuscleLegendItem extends StatelessWidget {
  const _MuscleLegendItem({required this.item, this.color});

  final MuscleFocusValue item;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final color = this.color ?? item.colorRole.resolve(colors);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${item.label} ',
                  style: TextStyle(color: colors.text),
                ),
                TextSpan(
                  text: '${item.value.round()}%',
                  style: TextStyle(color: color),
                ),
              ],
            ),
            style: GymTypography.display(
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _ProgressTrendSummaryCard extends StatelessWidget {
  const _ProgressTrendSummaryCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.unit,
    required this.values,
    this.emptyMessage,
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
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final latest = values.isEmpty ? null : values.last;
    final valueText = latest == null
        ? '—'
        : unit == 'kg·reps'
        ? formatCompactAxisValue(latest)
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

class _WeeklyChartCard extends StatelessWidget {
  const _WeeklyChartCard({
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
      latestLabel = '${formatProgressDecimal(latest)} $unitLabel this week';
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
      decoration: _detailCardDecoration(colors, 16),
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
                Text(title, style: _detailLabel(colors)),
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

class _ExerciseRecordCard extends StatelessWidget {
  const _ExerciseRecordCard({
    required this.record,
    required this.onLoadTap,
    required this.onRepetitionsTap,
  });

  final ExerciseMetric record;
  final VoidCallback onLoadTap;
  final VoidCallback onRepetitionsTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final stackTiles = MediaQuery.textScalerOf(context).scale(14) >= 21;
    final loadLabel = record.bestLoadKg == null
        ? '—'
        : formatSetLoad(record.bestLoadKg);
    final repetitionsLabel = record.bestRepetitions == null
        ? '—'
        : '${record.bestRepetitions} ${record.bestRepetitions == 1 ? 'rep' : 'reps'}';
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
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _detailCardDecoration(colors, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            record.label,
            style: GymTypography.display(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: colors.text,
            ),
          ),
          const SizedBox(height: 10),
          if (stackTiles)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [loadTile, const SizedBox(height: 8), repsTile],
            )
          else
            Row(
              children: [
                Expanded(child: loadTile),
                const SizedBox(width: 8),
                Expanded(child: repsTile),
              ],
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
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: _detailLabel(colors)),
              const SizedBox(height: 4),
              Text(
                value,
                style: GymTypography.display(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: isMissing ? colors.muted : accent,
                ),
              ),
              Text(
                isMissing ? unavailableText : 'In selected period',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GymTypography.body(fontSize: 11, color: colors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Metric {
  const _Metric(
    this.label,
    this.values,
    this.unit,
    this.goal,
    this.context,
    this.color, {
    this.exerciseId,
    this.kind = 'value',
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
  final int? goal;
  final String context;
  final Color Function(GymColors) color;
  final String? exerciseId;
  final String kind;
  final double? currentRecord;
  final List<String> weekLabels;
  final List<DateTime> pointDates;
  final DateTime? rangeStart;
  final DateTime? rangeEnd;
  final int periodWeeks;

  String get identity => '${exerciseId ?? label}:$kind';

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

// Kept for the temporarily hidden Body Weight card above.
// ignore: unused_element
class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.metric, required this.onTap});
  final _Metric metric;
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
                    latest == null
                        ? '—'
                        : '${formatProgressDecimal(latest)}${metric.unit}',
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
