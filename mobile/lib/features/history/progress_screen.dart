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
import '../dashboard/presentation/widgets/dashboard_components.dart';
import '../workouts/workout_repository.dart';
import 'progress_repository.dart';
import 'transformation_view.dart';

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
  bool _loading = true;
  String? _error;
  String? _historyNotice;
  List<QueuedWorkoutOperation> _pendingWorkouts = [];

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repository = ref.read(workoutRepositoryProvider);
      await repository.sync();
      final pending = await repository.pending();
      if (mounted) setState(() => _pendingWorkouts = pending);
    } catch (_) {
      /* Progress still offers its own retry state. */
    }
    try {
      final data = await ref.read(progressRepositoryProvider).load();
      if (mounted) {
        setState(() {
          _data = data;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _data = null;
          _loading = false;
          _error =
              'Could not load progress. Check your connection and try again.';
        });
      }
    }
  }

  List<_Metric> get _metrics => [
    for (final (index, item)
        in (_data?.metrics ??
                const <ExerciseMetric>[
                  ExerciseMetric('Bench Press', [
                    null,
                    null,
                    null,
                    null,
                    null,
                    null,
                    null,
                    null,
                  ]),
                  ExerciseMetric('Deadlift', [
                    null,
                    null,
                    null,
                    null,
                    null,
                    null,
                    null,
                    null,
                  ]),
                  ExerciseMetric('Squat', [
                    null,
                    null,
                    null,
                    null,
                    null,
                    null,
                    null,
                    null,
                  ]),
                ])
            .indexed)
      _Metric(
        item.label,
        item.weeklyBestKg,
        'kg',
        null,
        const [
          'Chest strength',
          'Posterior chain',
          'Lower-body strength',
        ][index],
        [
          (GymColors c) => c.accent,
          (GymColors c) => c.electric,
          (GymColors c) => c.purple,
        ][index],
      ),
    _Metric(
      'Body Weight',
      [null, null, null, null, null, null, null, _data?.currentWeightKg],
      'kg',
      null,
      'Body composition',
      (c) => c.green,
    ),
  ];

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
        periodLabel: 'LAST 8 WEEKS',
        backLabel: 'Back to progress',
        showSummary: false,
        statusMessage: _loading ? 'Loading muscle data…' : _error,
      );
    }
    if (_selectedMetric case final metric?) {
      final currentMetric = _metrics.firstWhere(
        (item) => item.label == metric.label,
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
            height: 42,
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
                color: active ? Colors.white : colors.muted,
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _progressContent() {
    final colors = context.gym;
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
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: colors.accent.withValues(alpha: .15),
              border: Border.all(color: colors.accent.withValues(alpha: .25)),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '8 weeks',
              style: GymTypography.body(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: colors.accent,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 20),
      if (_loading) const LinearProgressIndicator(),
      if (_error != null) ...[
        Text(_error!, style: GymTypography.body(color: colors.muted)),
        TextButton(onPressed: refresh, child: const Text('Retry')),
      ],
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
                  'MUSCLE GROUP VOLUME',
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
      const SizedBox(height: 16),
      for (final metric in _metrics)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _MetricCard(metric: metric, onTap: () => _openMetric(metric)),
        ),
      if (_data case final data?) ...[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'SESSIONS  ${data.weeks.fold<int>(0, (n, w) => n + w.sessions)}',
                    style: GymTypography.display(color: colors.text),
                  ),
                ),
                Text(
                  'VOLUME  ${data.weeks.fold<double>(0, (n, w) => n + w.volumeKg).round()} kg·reps',
                  style: GymTypography.display(color: colors.accent),
                ),
              ],
            ),
          ),
        ),
      ],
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
          _error == null
              ? 'No completed workouts yet.'
              : 'Workout history is unavailable.',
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
                Material(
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
                      width: 40,
                      height: 40,
                      child: Icon(
                        Icons.chevron_left,
                        size: 22,
                        color: colors.text,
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
                                '8-WEEK PROGRESS',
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
            if (workout.id != null)
              Row(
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

class _DetailChartPainter extends CustomPainter {
  const _DetailChartPainter({
    required this.values,
    required this.color,
    required this.card,
    required this.hairline,
    required this.muted,
  });

  final List<double?> values;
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
      final slots = math.max(8, values.length);
      final points = <Offset?>[
        for (var index = 0; index < values.length; index++)
          if (values[index] case final value?)
            Offset(
              12 + index / (slots - 1) * 296,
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
    for (var index = 0; index < math.max(8, values.length); index++) {
      final label = TextPainter(
        text: TextSpan(
          text: 'W${index + 1}',
          style: GymTypography.display(
            fontSize: 8,
            fontWeight: FontWeight.w600,
            color: muted,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final x = 12 + index / (math.max(8, values.length) - 1) * 296;
      label.paint(canvas, Offset(x - label.width / 2, 192));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DetailChartPainter oldDelegate) =>
      oldDelegate.values != values ||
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
    this.color,
  );
  final String label;
  final List<double?> values;
  final String unit;
  final int? goal;
  final String context;
  final Color Function(GymColors) color;

  List<double> get recorded => values.whereType<double>().toList();
  double? get first => recorded.isEmpty ? null : recorded.first;
  double? get latest => recorded.isEmpty ? null : recorded.last;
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
                      '8-week window',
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
