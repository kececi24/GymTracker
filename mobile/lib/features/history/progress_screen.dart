import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/local_workout_repository.dart';
import '../../core/sync/workout_sync_service.dart';
import '../../core/theme/gym_theme.dart';
import '../../core/theme/gym_typography.dart';
import '../../core/widgets/ai_request_sheet.dart';
import '../dashboard/domain/home_models.dart';
import '../dashboard/presentation/muscle_map_screen.dart';
import '../dashboard/presentation/widgets/dashboard_components.dart';
import '../workouts/workout_repository.dart';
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
  _Metric? _selectedMetric;
  WorkoutHistory? _selectedWorkout;
  ProgressData? _data;
  int? _loadedWeeks;
  int _selectedWeeks = 8;
  int _refreshGeneration = 0;
  bool _loading = true;
  String? _error;
  String? _historyNotice;
  List<QueuedWorkoutOperation> _pendingWorkouts = [];

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh({int? weeks}) async {
    final nextWeeks = weeks ?? _selectedWeeks;
    final requestGeneration = ++_refreshGeneration;
    setState(() {
      _loading = true;
      _error = null;
      _selectedWeeks = nextWeeks;
    });
    try {
      final repository = ref.read(workoutRepositoryProvider);
      await repository.sync();
      final pending = await repository.pending();
      if (mounted && requestGeneration == _refreshGeneration) {
        setState(() => _pendingWorkouts = pending);
      }
    } catch (_) {
      /* Progress still offers its own retry state. */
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
        [
          for (var index = 0; index < periodWeeks; index++)
            if (index == periodWeeks - 1) data.currentWeightKg else null,
        ],
        'kg',
        null,
        'Body composition',
        (c) => c.green,
        kind: 'bodyweight',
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
    const labels = ['Back', 'Chest', 'Shoulders', 'Arms', 'Core', 'Legs'];
    const roles = [
      MuscleColorRole.accent,
      MuscleColorRole.peach,
      MuscleColorRole.electric,
      MuscleColorRole.purple,
      MuscleColorRole.green,
      MuscleColorRole.amber,
    ];
    final counts = {
      for (final item in _data?.muscles ?? const <MuscleCount>[])
        item.label.toLowerCase(): item.sets,
    };
    final maxSets = counts.values.fold<int>(0, math.max);
    return [
      for (final (index, label) in labels.indexed)
        MuscleFocusValue(
          label: label.toUpperCase(),
          sets: counts[label.toLowerCase()] ?? 0,
          value: maxSets == 0
              ? 0
              : (counts[label.toLowerCase()] ?? 0) / maxSets * 100,
          colorRole: roles[index],
        ),
    ];
  }

  Future<void> _openAiInsight() async {
    await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.gym.background,
      builder: (_) => AiRequestSheet(
        key: const Key('ai-progress-insight-sheet'),
        title: 'AI PROGRESS INSIGHT',
        request: (cancelToken) => ref
            .read(progressRepositoryProvider)
            .insight(cancelToken: cancelToken),
        editable: false,
        acceptLabel: 'CLOSE',
        helperText:
            'Generated from your recent computed metrics only. It is not stored as a workout or metric.',
        manualFallbackMessage:
            'Your charts remain available while AI is unavailable.',
      ),
    );
  }

  void closeDetail() {
    if (_selectedMetric != null || _selectedWorkout != null || _showMuscleMap) {
      setState(() {
        _selectedMetric = null;
        _selectedWorkout = null;
        _showMuscleMap = false;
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
        periodLabel: 'LAST $_selectedWeeks WEEKS',
        backLabel: 'Back to progress',
        showSummary: false,
        statusMessage: _loading ? 'Loading muscle data…' : _error,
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

  Widget _switchButton(String label, bool active, VoidCallback onTap) {
    final colors = context.gym;
    return Expanded(
      child: Semantics(
        selected: active,
        button: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(11),
          child: Container(
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? colors.accent : Colors.transparent,
              borderRadius: BorderRadius.circular(11),
              boxShadow: active
                  ? [
                      BoxShadow(
                        color: colors.accent.withValues(alpha: .25),
                        blurRadius: 18,
                        offset: const Offset(0, 5),
                      ),
                    ]
                  : null,
            ),
            child: Text(
              label,
              style: GymTypography.display(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: .8,
                color: active ? colors.onAccent : colors.muted,
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _progressContent() {
    final colors = context.gym;
    final data = _data;
    final periodData = _loadedWeeks == _selectedWeeks ? data : null;
    final radar = _radarValues;
    return [
      Row(
        children: [
          Expanded(
            child: Text(
              'PROGRESS',
              style: GymTypography.display(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: colors.text,
                height: 1,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('PERIOD', style: _detailLabel(colors)),
          const SizedBox(height: 3),
          Wrap(
            spacing: 7,
            children: [
              for (final weeks in const [4, 8, 12])
                ChoiceChip(
                  key: Key('progress-period-$weeks'),
                  label: Text('$weeks weeks'),
                  selected: _selectedWeeks == weeks,
                  onSelected: (_) => refresh(weeks: weeks),
                ),
            ],
          ),
        ],
      ),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        key: const Key('progress-ai-insight-button'),
        onPressed: _openAiInsight,
        icon: const Icon(Icons.auto_awesome, size: 18),
        label: const Text('EXPLAIN MY PROGRESS'),
      ),
      const SizedBox(height: 12),
      if (_loading) const LinearProgressIndicator(),
      if (_error != null) ...[
        Container(
          padding: const EdgeInsets.all(14),
          decoration: _detailCardDecoration(colors, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_error!, style: GymTypography.body(color: colors.muted)),
              TextButton(onPressed: refresh, child: const Text('Retry')),
            ],
          ),
        ),
      ],
      _WeeklyChartCard(
        key: const Key('progress-volume-chart'),
        title: 'RESISTANCE VOLUME',
        weeks: periodData?.weeks ?? const [],
        valueOf: (week) => week.volumeKg,
        unitLabel: 'kg·reps',
        color: colors.accent,
        isLoading: _loading,
        errorMessage: _error,
        hasWorkoutHistory: periodData?.history.isNotEmpty ?? false,
        emptyMessage: 'Log a workout to see weekly resistance volume.',
      ),
      const SizedBox(height: 10),
      _WeeklyChartCard(
        key: const Key('progress-sessions-chart'),
        title: 'SESSIONS PER WEEK',
        weeks: periodData?.weeks ?? const [],
        valueOf: (week) => week.sessions?.toDouble(),
        unitLabel: 'sessions',
        color: colors.electric,
        bars: true,
        isLoading: _loading,
        errorMessage: _error,
        hasWorkoutHistory: periodData?.history.isNotEmpty ?? false,
        emptyMessage: 'Log a workout to see weekly session frequency.',
      ),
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
      if (data != null && data.currentWeightKg != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _MetricCard(
            metric: _metrics.last,
            onTap: () => _openMetric(_metrics.last),
          ),
        ),
      if (periodData != null)
        Semantics(
          button: true,
          label: 'Open expanded muscle map',
          child: InkWell(
            key: const Key('progress-muscle-map-preview'),
            onTap: () => setState(() => _showMuscleMap = true),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.card,
                border: Border.all(color: colors.hairline),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SETS BY MUSCLE GROUP',
                    style: GymTypography.display(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.2,
                      color: colors.muted,
                    ),
                  ),
                  Center(child: RadarChart(data: radar, size: 220)),
                  const SizedBox(height: 8),
                  ...List.generate(
                    2,
                    (row) => Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Row(
                        children: List.generate(3, (column) {
                          final item = radar[row * 3 + column];
                          final color = item.colorRole.resolve(colors);
                          return Expanded(
                            child: Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: color,
                                    shape: BoxShape.circle,
                                  ),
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
                                          text: '${item.value}%',
                                          style: TextStyle(color: color),
                                        ),
                                      ],
                                    ),
                                    maxLines: 1,
                                    style: GymTypography.display(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      const SizedBox(height: 8),
      Text(
        'WORKOUT HISTORY',
        style: GymTypography.display(fontSize: 20, color: colors.text),
      ),
      for (final pending in _pendingWorkouts)
        Card(
          child: ListTile(
            leading: const Icon(Icons.cloud_upload_outlined),
            title: Text(
              pending.method == 'POST'
                  ? 'Workout saved locally'
                  : 'Workout edit pending',
            ),
            subtitle: Text(_pendingSubtitle(pending)),
            onTap: _retryPending,
          ),
        ),
      if (_historyNotice != null)
        Text(_historyNotice!, style: GymTypography.body(color: colors.accent)),
      const SizedBox(height: 10),
      if (_data?.history.isEmpty ?? true)
        Text(
          _error != null
              ? 'Workout history is unavailable.'
              : _loading
              ? 'Loading workout history…'
              : 'No completed workouts yet. Log a workout to start tracking progress.',
          style: GymTypography.body(color: colors.muted),
        ),
      for (final workout in _data?.history ?? const <WorkoutHistory>[])
        Card(
          child: ListTile(
            title: Text(
              workout.performedAtUtc.toLocal().toString().split(' ').first,
            ),
            subtitle: Text('${workout.sets.length} sets'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => setState(() => _selectedWorkout = workout),
          ),
        ),
    ];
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
    await refresh();
  }

  Future<void> _deleteWorkout(WorkoutHistory workout) async {
    if (workout.id == null) return;
    final approved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete workout?'),
        content: const Text(
          'This removes the workout and recalculates progress.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (approved != true) return;
    try {
      await ref.read(workoutRepositoryProvider).deleteWorkout(workout.id!);
      closeDetail();
      await refresh();
    } catch (_) {
      if (mounted) {
        setState(
          () => _historyNotice =
              'Could not delete workout. Retry when connected.',
        );
      }
    }
  }

  Future<void> _editWorkout(WorkoutHistory workout) async {
    if (workout.id == null) return;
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
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (sheetContext) => StatefulBuilder(
          builder: (sheetContext, update) => SafeArea(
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
                  children: [
                    Text(
                      'EDIT WORKOUT',
                      style: GymTypography.display(fontSize: 22),
                    ),
                    for (var i = 0; i < sets.length; i++)
                      ListTile(
                        title: Text(sets[i]['exerciseId'] as String),
                        subtitle: Text(
                          '${sets[i]['repetitions']} reps · ${sets[i]['loadKg'] ?? 'BW'} kg',
                        ),
                        onTap: () async {
                          final updated = await showDialog<(int, double?)>(
                            context: sheetContext,
                            builder: (ctx) => _EditSetDialog(
                              initialReps: sets[i]['repetitions'] as int,
                              initialLoadKg: (sets[i]['loadKg'] as num?)
                                  ?.toDouble(),
                            ),
                          );
                          if (updated != null) {
                            update(() {
                              sets[i]['repetitions'] = updated.$1;
                              sets[i]['loadKg'] = updated.$2;
                            });
                          }
                        },
                        trailing: IconButton(
                          tooltip: 'Remove set',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => update(() => sets.removeAt(i)),
                        ),
                      ),
                    FilledButton(
                      onPressed: sets.isEmpty
                          ? null
                          : () async {
                              await repository.finish(
                                draftId: 'history-edit-${workout.id}',
                                workoutId: workout.id,
                                body: {
                                  'performedAtUtc': full['performedAtUtc'],
                                  'programVersionId': full['programVersionId'],
                                  'sets': sets,
                                },
                              );
                              final pending = await repository.pending();
                              if (sheetContext.mounted) {
                                Navigator.pop(sheetContext);
                              }
                              if (mounted) {
                                setState(() {
                                  _pendingWorkouts = pending;
                                  _historyNotice = pending.isEmpty
                                      ? null
                                      : 'Edit saved locally. Will sync when reconnected.';
                                });
                              }
                              closeDetail();
                              await refresh();
                            },
                      child: const Text('SAVE CHANGES'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _historyNotice = 'Could not edit workout. Retry when connected.',
        );
      }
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

  @override
  void initState() {
    super.initState();
    _reps = TextEditingController(text: '${widget.initialReps}');
    _load = TextEditingController(text: '${widget.initialLoadKg ?? ''}');
  }

  @override
  void dispose() {
    _reps.dispose();
    _load.dispose();
    super.dispose();
  }

  void _apply() {
    final repsText = _reps.text.trim();
    final loadText = _load.text.trim();
    final reps = int.tryParse(repsText);
    final load = loadText.isEmpty ? null : double.tryParse(loadText);
    if (reps == null ||
        reps < 1 ||
        reps > 500 ||
        (loadText.isNotEmpty && (load == null || load < 0 || load > 1000))) {
      Navigator.pop(context);
      return;
    }
    Navigator.pop(context, (reps, load));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit set'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _reps,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Repetitions'),
          ),
          TextField(
            controller: _load,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Load kg (blank for bodyweight)',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _apply, child: const Text('Apply')),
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
    final delta = metric.delta;
    final change = delta == null
        ? '—'
        : '${delta >= 0 ? '+' : ''}${delta.toInt()}${metric.unit}';
    final goalProgress = metric.goal == null || latest == null
        ? null
        : (latest / metric.goal!).clamp(0.0, 1.0);
    final quote = _detailQuotes[0];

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
              children: [
                Semantics(
                  button: true,
                  container: true,
                  excludeSemantics: true,
                  label: 'Back to progress',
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
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        metric.context.toUpperCase(),
                        style: GymTypography.display(
                          fontSize: 8,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1,
                          color: colors.muted,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        metric.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GymTypography.display(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          height: 1,
                          color: colors.text,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 5),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: latest?.toInt().toString() ?? '—',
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
                ),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
              decoration: _detailCardDecoration(colors, 20),
              child: Column(
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final compact = constraints.maxWidth < 310;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Text(
                                '${metric.periodWeeks}-WEEK PROGRESS',
                                style: _detailLabel(colors),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                change,
                                style: GymTypography.display(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: colors.text,
                                ),
                              ),
                              if (!compact) ...[
                                const Spacer(),
                                Text(
                                  'Weekly best',
                                  style: _detailLabel(colors),
                                ),
                              ],
                            ],
                          ),
                          if (compact)
                            Align(
                              alignment: Alignment.centerRight,
                              child: Text(
                                'Weekly best',
                                style: _detailLabel(colors),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 6),
                  AspectRatio(
                    aspectRatio: 320 / 210,
                    child: CustomPaint(
                      key: const Key('progress-detail-chart'),
                      painter: _DetailChartPainter(
                        values: metric.values,
                        weekLabels: metric.weekLabels,
                        color: accent,
                        card: colors.card,
                        hairline: colors.hairline,
                        muted: colors.muted,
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
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    )
                  else if (metric.recorded.isEmpty && latest != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        'The period record is available, but no weekly trend values were returned.',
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
            Row(
              children: [
                Expanded(
                  child: _DetailStat(
                    label: 'START',
                    value: first == null
                        ? '—'
                        : '${first.toInt()}${metric.unit}',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _DetailStat(
                    label: 'CHANGE',
                    value: change,
                    valueColor: accent,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _DetailStat(
                    label: 'GOAL',
                    value: metric.goal == null
                        ? '—'
                        : '${metric.goal}${metric.unit}',
                  ),
                ),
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
                  Text(
                    '“',
                    style: TextStyle(
                      fontFamily: 'Georgia',
                      fontSize: 36,
                      height: .7,
                      fontWeight: FontWeight.w700,
                      color: colors.accent.withValues(alpha: .8),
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
    required this.onBack,
    required this.onDelete,
    required this.onEdit,
  });
  final WorkoutHistory workout;
  final VoidCallback onBack;
  final VoidCallback onDelete;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return ColoredBox(
      color: colors.background,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: onBack,
                icon: const Icon(Icons.chevron_left),
                label: const Text('Progress'),
              ),
            ),
            Text(
              'WORKOUT DETAILS',
              style: GymTypography.display(fontSize: 24, color: colors.text),
            ),
            Text(
              workout.performedAtUtc.toLocal().toString().split('.').first,
              style: GymTypography.body(color: colors.muted),
            ),
            const SizedBox(height: 16),
            if (workout.id case final workoutId?)
              Wrap(
                children: [
                  TextButton.icon(
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit),
                    label: const Text('Edit'),
                  ),
                  TextButton.icon(
                    onPressed: onDelete,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Delete'),
                  ),
                  TextButton.icon(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) =>
                          WorkoutSharingDialog(workoutId: workoutId),
                    ),
                    icon: const Icon(Icons.share_outlined),
                    label: const Text('Sharing'),
                  ),
                ],
              ),
            for (final (index, set) in workout.sets.indexed)
              Card(
                child: ListTile(
                  title: Text(
                    '${index + 1}. ${set.exerciseId.replaceAll('-', ' ')}',
                  ),
                  subtitle: Text(
                    '${set.repetitions} reps · ${set.loadKg == null ? 'Bodyweight' : '${set.loadKg} kg'}',
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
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
  fontSize: 8,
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
          Text(label, style: _detailLabel(colors)),
          const SizedBox(height: 5),
          Text(
            value,
            maxLines: 1,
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

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final values = [for (final week in weeks) valueOf(week)];
    final dates = [
      for (final (index, week) in weeks.indexed)
        week.startDate == null
            ? 'W${index + 1}'
            : '${week.startDate!.month}/${week.startDate!.day}',
    ];
    final latest = values.isEmpty ? null : values.last;
    final latestLabel = errorMessage != null
        ? 'Unavailable'
        : latest == null
        ? 'No current week data'
        : bars
        ? '${latest.toInt()} $unitLabel this week'
        : '${latest.round()} $unitLabel this week';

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
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(title, style: _detailLabel(colors))),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  latestLabel,
                  textAlign: TextAlign.end,
                  style: GymTypography.display(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: colors.text,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (message != null)
            SizedBox(
              height: 154,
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
              height: 154,
              width: double.infinity,
              child: Semantics(
                label:
                    '$title chart for the selected ${weeks.length}-week period',
                child: CustomPaint(
                  painter: _WeeklyTrendPainter(
                    values: values,
                    labels: dates,
                    color: color,
                    gridColor: colors.hairline,
                    labelColor: colors.muted,
                    bars: bars,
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

class _WeeklyTrendPainter extends CustomPainter {
  const _WeeklyTrendPainter({
    required this.values,
    required this.labels,
    required this.color,
    required this.gridColor,
    required this.labelColor,
    required this.bars,
  });

  final List<double?> values;
  final List<String> labels;
  final Color color;
  final Color gridColor;
  final Color labelColor;
  final bool bars;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 48 || size.height <= 30 || values.isEmpty) return;
    const left = 34.0;
    const right = 8.0;
    const top = 8.0;
    const bottom = 26.0;
    final chart = Rect.fromLTRB(
      left,
      top,
      size.width - right,
      size.height - bottom,
    );
    final points = values.whereType<double>().toList();
    if (points.isEmpty) return;
    final maximum = points.reduce(math.max);
    final scaleMaximum = maximum <= 0 ? 1.0 : maximum;

    for (var row = 0; row <= 2; row++) {
      final fraction = row / 2;
      final y = chart.bottom - chart.height * fraction;
      canvas.drawLine(
        Offset(chart.left, y),
        Offset(chart.right, y),
        Paint()
          ..color = gridColor
          ..strokeWidth = 1,
      );
      final axisLabel = maximum <= 0
          ? '0'
          : (scaleMaximum * fraction).round().toString();
      final axis = TextPainter(
        text: TextSpan(
          text: axisLabel,
          style: GymTypography.display(
            fontSize: 8,
            fontWeight: FontWeight.w500,
            color: labelColor,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: left - 6);
      axis.paint(canvas, Offset(0, y - axis.height / 2));
    }

    final denominator = math.max(values.length - 1, 1);
    final slotWidth = chart.width / values.length;
    final barWidth = math.min(20.0, slotWidth * .55);
    final centers = <Offset?>[];
    for (var index = 0; index < values.length; index++) {
      final value = values[index];
      if (value == null) {
        centers.add(null);
        continue;
      }
      final x = values.length == 1
          ? chart.center.dx
          : chart.left + chart.width * index / denominator;
      final y = chart.bottom - chart.height * (value / scaleMaximum);
      centers.add(Offset(x, y));
      if (bars) {
        final barTop = math.min(y, chart.bottom - 1);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(
              x - barWidth / 2,
              barTop,
              x + barWidth / 2,
              chart.bottom,
            ),
            const Radius.circular(3),
          ),
          Paint()..color = color.withValues(alpha: .85),
        );
      }
    }

    if (!bars) {
      for (var index = 1; index < centers.length; index++) {
        final previous = centers[index - 1];
        final current = centers[index];
        if (previous == null || current == null) continue;
        canvas.drawLine(
          previous,
          current,
          Paint()
            ..color = color
            ..strokeWidth = 2.5
            ..strokeCap = StrokeCap.round,
        );
      }
      for (final point in centers.whereType<Offset>()) {
        canvas.drawCircle(point, 3.5, Paint()..color = color);
      }
    }

    for (var index = 0; index < values.length; index++) {
      final label = TextPainter(
        text: TextSpan(
          text: index < labels.length ? labels[index] : 'W${index + 1}',
          style: GymTypography.display(
            fontSize: values.length > 9 ? 7 : 8,
            fontWeight: FontWeight.w500,
            color: labelColor,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: slotWidth);
      final x = values.length == 1
          ? chart.center.dx
          : chart.left + chart.width * index / denominator;
      label.paint(canvas, Offset(x - label.width / 2, chart.bottom + 7));
    }
  }

  @override
  bool shouldRepaint(covariant _WeeklyTrendPainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.labels != labels ||
      oldDelegate.color != color ||
      oldDelegate.gridColor != gridColor ||
      oldDelegate.labelColor != labelColor ||
      oldDelegate.bars != bars;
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
    final loadLabel = record.bestLoadKg == null
        ? '—'
        : '${_formatLoad(record.bestLoadKg!)} kg';
    final repetitionsLabel = record.bestRepetitions == null
        ? '—'
        : '${record.bestRepetitions} reps';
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
          Row(
            children: [
              Expanded(
                child: _RecordValue(
                  label: 'BEST LOAD',
                  value: loadLabel,
                  unavailableText: 'No weighted record',
                  onTap: onLoadTap,
                  accent: colors.accent,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _RecordValue(
                  label: 'BEST REPS',
                  value: repetitionsLabel,
                  unavailableText: 'No repetition record',
                  onTap: onRepetitionsTap,
                  accent: colors.electric,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatLoad(double load) => load == load.roundToDouble()
      ? load.toInt().toString()
      : load.toStringAsFixed(1);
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
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GymTypography.body(fontSize: 9, color: colors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailChartPainter extends CustomPainter {
  const _DetailChartPainter({
    required this.values,
    required this.weekLabels,
    required this.color,
    required this.card,
    required this.hairline,
    required this.muted,
  });

  final List<double?> values;
  final List<String> weekLabels;
  final Color color;
  final Color card;
  final Color hairline;
  final Color muted;

  @override
  void paint(Canvas canvas, Size size) {
    final scaleX = size.width / 320;
    final scaleY = size.height / 210;
    canvas.save();
    canvas.scale(scaleX, scaleY);
    final gridPaint = Paint()..color = hairline;
    for (var row = 0; row < 4; row++) {
      final y = 22.0 + row * 45;
      canvas.drawLine(Offset(12, y), Offset(308, y), gridPaint);
    }

    final recorded = values.whereType<double>().toList();
    if (recorded.isNotEmpty) {
      final minimum = recorded.reduce(math.min);
      final maximum = recorded.reduce(math.max);
      final padding = math.max(4.0, (maximum - minimum) * .18);
      final chartMin = minimum - padding;
      final range = maximum + padding - chartMin;
      final slots = values.length;
      final points = <Offset?>[
        for (var index = 0; index < values.length; index++)
          if (values[index] case final value?)
            Offset(
              slots == 1 ? 160 : 12 + index / (slots - 1) * 296,
              12 + (1 - (value - chartMin) / range) * 168,
            )
          else
            null,
      ];
      for (var index = 1; index < points.length; index++) {
        final previous = points[index - 1];
        final current = points[index];
        if (previous == null || current == null) continue;
        final line = Path()
          ..moveTo(previous.dx, previous.dy)
          ..lineTo(current.dx, current.dy);
        final area = Path.from(line)
          ..lineTo(current.dx, 180)
          ..lineTo(previous.dx, 180)
          ..close();
        canvas.drawPath(
          area,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                color.withValues(alpha: .32),
                color.withValues(alpha: 0),
              ],
            ).createShader(const Rect.fromLTWH(0, 0, 320, 180)),
        );
        canvas.drawPath(
          line,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round,
        );
      }
      for (final point in points.whereType<Offset>()) {
        canvas.drawCircle(point, 4, Paint()..color = card);
        canvas.drawCircle(
          point,
          4,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5,
        );
      }
    }
    for (var index = 0; index < values.length; index++) {
      final label = TextPainter(
        text: TextSpan(
          text: index < weekLabels.length ? weekLabels[index] : 'W${index + 1}',
          style: GymTypography.display(
            fontSize: 8,
            fontWeight: FontWeight.w600,
            color: muted,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final x = values.length == 1
          ? 160.0
          : 12 + index / (values.length - 1) * 296;
      label.paint(canvas, Offset(x - label.width / 2, 192));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DetailChartPainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.weekLabels != weekLabels ||
      oldDelegate.color != color ||
      oldDelegate.card != card ||
      oldDelegate.hairline != hairline ||
      oldDelegate.muted != muted;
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
  final int periodWeeks;

  String get identity => '${exerciseId ?? label}:$kind';

  List<double> get recorded => values.whereType<double>().toList();
  double? get first => recorded.isEmpty ? currentRecord : recorded.first;
  double? get latest => recorded.isEmpty ? currentRecord : recorded.last;
  double? get delta =>
      recorded.length < 2 ? null : recorded.last - recorded.first;
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.metric, required this.onTap});
  final _Metric metric;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final color = metric.color(colors);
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
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      metric.label,
                      style: GymTypography.display(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: colors.text,
                      ),
                    ),
                  ),
                  Text(
                    latest == null ? '—' : '${latest.toInt()}${metric.unit}',
                    style: GymTypography.display(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (metric.recorded.length > 1)
                SizedBox(
                  height: 58,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _MiniChartPainter(metric.values, color),
                  ),
                ),
              if (metric.recorded.length <= 1)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'No trend yet',
                    style: GymTypography.body(color: colors.muted),
                  ),
                ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${metric.periodWeeks}-week window',
                      style: GymTypography.body(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: colors.muted,
                      ),
                    ),
                  ),
                  Text(
                    delta == null
                        ? '—'
                        : '${delta >= 0 ? '+' : ''}${delta.toInt()}${metric.unit}',
                    style: GymTypography.body(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: delta == null || delta >= 0
                          ? color
                          : const Color(0xFFEF4444),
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

class _MiniChartPainter extends CustomPainter {
  const _MiniChartPainter(this.values, this.color);
  final List<double?> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final recorded = values.whereType<double>().toList();
    if (recorded.isEmpty) return;
    final minimum = recorded.reduce(math.min);
    final range = math.max(recorded.reduce(math.max) - minimum, 1.0);
    final slots = math.max(8, values.length);
    final points = <Offset?>[
      for (var index = 0; index < values.length; index++)
        if (values[index] case final value?)
          Offset(
            size.width * index / (slots - 1),
            size.height -
                ((value - minimum) / range) * size.height * .75 -
                size.height * .1,
          )
        else
          null,
    ];
    for (var index = 1; index < points.length; index++) {
      final previous = points[index - 1];
      final current = points[index];
      if (previous == null || current == null) continue;
      final line = Path()
        ..moveTo(previous.dx, previous.dy)
        ..lineTo(current.dx, current.dy);
      final fill = Path.from(line)
        ..lineTo(current.dx, size.height)
        ..lineTo(previous.dx, size.height)
        ..close();
      canvas.drawPath(
        fill,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color.withValues(alpha: .25), color.withValues(alpha: 0)],
          ).createShader(Offset.zero & size),
      );
      canvas.drawPath(
        line,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
    }
    for (final point in points.whereType<Offset>()) {
      canvas.drawCircle(point, 2, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _MiniChartPainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.color != color;
}
