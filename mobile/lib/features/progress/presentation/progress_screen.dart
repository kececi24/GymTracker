import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/sync/workout_sync_service.dart';
import '../../../core/theme/gym_theme.dart';
import '../../../core/theme/gym_typography.dart';
import '../../dashboard/presentation/muscle_map_screen.dart';
import '../../profile/unit_preference.dart';
import '../../workouts/workout_repository.dart';
import '../data/progress_repository.dart';
import '../data/workout_history_editor.dart';
import '../domain/progress_models.dart';
import 'metrics/progress_muscle_radar.dart';
import 'metrics/progress_overview.dart';
import 'progress_controller.dart';
import 'transformation/transformation_view.dart';
import 'workout_history/workout_edit_sheet.dart';
import 'workout_history/workout_history_card.dart';
import 'workout_history/workout_history_detail.dart';

class ProgressScreen extends ConsumerStatefulWidget {
  const ProgressScreen({this.onOpenWorkouts, super.key});

  final VoidCallback? onOpenWorkouts;

  @override
  ProgressScreenState createState() => ProgressScreenState();
}

class ProgressScreenState extends ConsumerState<ProgressScreen> {
  final _exerciseRepsSelected = <String>{};
  bool _showWeightedReps = false;
  bool transformation = false;
  bool _showMuscleMap = false;
  bool _detailedRadar = false;
  WorkoutHistory? _selectedWorkout;
  bool _actionInFlight = false;
  String? _historyNotice;
  late final ProgressController _controller;

  Map<String, String> get _exerciseLabelsById => {
    for (final item in _controller.data?.metrics ?? const <ExerciseMetric>[])
      if (item.exerciseId != null && item.exerciseId!.isNotEmpty)
        item.exerciseId!: item.label,
  };

  @override
  void initState() {
    super.initState();
    _controller = ProgressController(
      ref.read(progressRepositoryProvider),
      ref.read(workoutRepositoryProvider),
    )..addListener(_onProgressChanged);
    unawaited(refresh());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onProgressChanged() => setState(() {});

  Future<void> refresh({int? weeks, String? preserveNotice}) {
    _historyNotice = preserveNotice;
    return _controller.refresh(weeks: weeks);
  }

  Future<void> _retryPending() {
    setState(() => _historyNotice = null);
    return _controller.retryPending();
  }

  void closeDetail() {
    if (_selectedWorkout != null || _showMuscleMap) {
      setState(() {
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
        unawaited(_controller.reloadPending());
      }
    });
    final colors = context.gym;
    final data = _controller.data;
    final loadedWeeks = _controller.loadedWeeks;
    final selectedWeeks = _controller.selectedWeeks;
    final loading = _controller.isLoading;
    final error = _controller.error;
    if (_showMuscleMap) {
      return MuscleMapScreen(
        onBack: closeDetail,
        values: progressRadarValues(data?.muscles ?? const []),
        previousMuscles: data?.previousMuscles,
        periodLabel: 'LAST ${loadedWeeks ?? selectedWeeks} WEEKS',
        backLabel: 'Back to progress',
        showSummary: false,
        statusMessage: loading ? 'Loading muscle data…' : error,
        onRetry: (!loading && error != null)
            ? () => unawaited(refresh())
            : null,
      );
    }
    if (_selectedWorkout case final workout?) {
      return WorkoutHistoryDetail(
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
        child: CustomScrollView(
          key: const Key('progress-screen'),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
              sliver: SliverMainAxisGroup(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: Container(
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
                    ),
                  ),
                  if (transformation)
                    const SliverToBoxAdapter(child: TransformationView())
                  else ...[
                    ProgressOverview(
                      data: data,
                      loadedWeeks: loadedWeeks,
                      selectedWeeks: selectedWeeks,
                      isLoading: loading,
                      error: error,
                      imperial: resolveImperialUnits(
                        ref.watch(unitPreferenceProvider),
                      ),
                      detailedRadar: _detailedRadar,
                      onRadarModeChanged: (value) =>
                          setState(() => _detailedRadar = value),
                      onOpenMuscleMap: () =>
                          setState(() => _showMuscleMap = true),
                      showWeightedReps: _showWeightedReps,
                      onRepetitionModeChanged: (value) =>
                          setState(() => _showWeightedReps = value),
                      exerciseRepsSelected: _exerciseRepsSelected,
                      onExerciseModeChanged: (id, reps) => setState(() {
                        if (reps) {
                          _exerciseRepsSelected.add(id);
                        } else {
                          _exerciseRepsSelected.remove(id);
                        }
                      }),
                      onSelectPeriod: (weeks) => refresh(weeks: weeks),
                      onRetry: refresh,
                    ),
                    SliverToBoxAdapter(
                      child: WorkoutHistoryCard(
                        workouts: data?.history ?? const [],
                        pendingWorkouts: _controller.pendingWorkouts,
                        syncState: ref.watch(workoutSyncStateProvider),
                        isLoading: loading,
                        hasError: error != null,
                        hasProgress: data != null,
                        notice: _historyNotice,
                        onRetryPending: _retryPending,
                        onOpenWorkouts: widget.onOpenWorkouts,
                        onSelect: (workout) => setState(() {
                          _selectedWorkout = workout;
                          _historyNotice = null;
                        }),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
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
    final workoutId = workout.id;
    if (workoutId == null || _actionInFlight) return;
    _actionInFlight = true;
    if (_historyNotice != null) setState(() => _historyNotice = null);

    final repository = ref.read(workoutRepositoryProvider);
    final editor = WorkoutHistoryEditor(repository);
    try {
      final editable = await editor.load(workoutId, workout);
      if (!mounted) return;

      Future<void>? activeSave;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => WorkoutEditSheet(
          initialSets: editable.sets,
          exerciseLabels: _exerciseLabelsById,
          onSave: (sets) => activeSave = editor.save(workoutId, editable, sets),
        ),
      );

      final save = activeSave;
      if (!mounted || save == null) return;
      try {
        await save;
      } catch (_) {
        // The sheet reports save failures and keeps the edits available to retry.
        return;
      }
      if (!mounted) return;
      await _controller.reloadPending();
      if (!mounted) return;
      final notice = _controller.pendingWorkouts.isEmpty
          ? null
          : 'Edit saved locally. Will sync when reconnected.';
      closeDetail();
      await refresh(preserveNotice: notice);
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _historyNotice = 'Could not edit workout. Retry when connected.',
        );
      }
    } finally {
      _actionInFlight = false;
    }
  }
}
