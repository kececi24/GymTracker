import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/sync/workout_sync_service.dart';
import '../../../core/theme/gym_theme.dart';
import '../../../shared/training/muscle_map_screen.dart';
import '../../../shared/widgets/gymvia/gymvia_ui.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../../profile/presentation/unit_preference.dart';
import '../../workouts/data/workout_repository.dart';
import '../../workouts/presentation/widgets/exercise_picker.dart';
import '../data/progress_repository.dart';
import '../data/workout_history_editor.dart';
import '../domain/progress_models.dart';
import 'exercise_record_selection.dart';
import 'metrics/progress_muscle_radar.dart';
import 'metrics/progress_overview.dart';
import 'progress_controller.dart';
import 'transformation/transformation_view.dart';
import 'workout_history/workout_edit_sheet.dart';
import 'workout_history/workout_history_card.dart';
import 'workout_history/workout_history_detail.dart';

class ProgressScreen extends ConsumerStatefulWidget {
  const ProgressScreen({
    this.onOpenWorkouts,
    this.onTransformationModeChanged,
    super.key,
  });

  final VoidCallback? onOpenWorkouts;
  final ValueChanged<bool>? onTransformationModeChanged;

  @override
  ProgressScreenState createState() => ProgressScreenState();
}

class ProgressScreenState extends ConsumerState<ProgressScreen> {
  final _recordModeOverrides = <String, bool>{};
  bool _defaultRecordReps = false;
  bool _showRecords = false;
  bool _showWeightedReps = false;
  bool transformation = false;
  bool _transformationSliderView = false;
  bool _showMuscleMap = false;
  bool _detailedRadar = false;
  WorkoutHistory? _selectedWorkout;
  bool _actionInFlight = false;
  String? _historyNotice;
  String? _selectionError;
  List<Map<String, dynamic>> _catalogue = const [];
  late final ProgressController _controller;

  Map<String, String> get _exerciseLabelsById => {
    for (final item in _catalogue)
      if (item['id'] case final String id when id.isNotEmpty)
        if (item['name'] case final String name when name.isNotEmpty) id: name,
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
    unawaited(_loadCatalogue());
    unawaited(
      ref
          .read(exerciseRecordSelectionsProvider.notifier)
          .loadForAccount(_currentUid()),
    );
  }

  String? _currentUid() {
    try {
      return ref.read(authControllerProvider).uid;
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadCatalogue() async {
    try {
      final exercises = await ref.read(workoutRepositoryProvider).exercises();
      if (mounted) {
        setState(() => _catalogue = exercises);
      }
    } catch (_) {
      // Catalogue load is retried when the user opens the exercise selector.
    }
  }

  Future<void> _selectExerciseRecords() async {
    final uid = _currentUid();
    late final List<Map<String, dynamic>> catalogue;
    try {
      catalogue = await ref.read(workoutRepositoryProvider).exercises();
    } catch (_) {
      if (mounted && _currentUid() == uid) {
        setState(
          () => _selectionError =
              'Could not load the exercise catalogue. Try again.',
        );
      }
      return;
    }
    if (!mounted || _currentUid() != uid) return;
    setState(() => _catalogue = catalogue);
    final currentIds = ref.read(exerciseRecordSelectionsProvider).progressIds;
    final picked = await pickCatalogueExercises(
      context,
      catalogue,
      initialSelectedIds: currentIds,
      maxSelection: maxSelectedExerciseRecords,
      title: 'Exercise records',
    );
    if (picked == null || !mounted || _currentUid() != uid) return;
    setState(() => _selectionError = null);
    try {
      await ref
          .read(exerciseRecordSelectionsProvider.notifier)
          .saveSelection(
            uid: uid,
            scope: ExerciseRecordSelectionScope.progress,
            ids: picked,
          );
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _selectionError = 'Could not save exercise selection. Try again.',
        );
      }
    }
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

  void _setTransformation(bool next) {
    if (transformation == next) return;
    setState(() => transformation = next);
    widget.onTransformationModeChanged?.call(next);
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
    final imperial = ref.watch(useImperialUnitsProvider);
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
        imperial: imperial,
        workout: workout,
        exerciseLabels: _exerciseLabelsById,
        notice: _historyNotice,
        onBack: closeDetail,
        onDelete: () => _deleteWorkout(workout),
        onEdit: () => _editWorkout(workout),
      );
    }
    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
        child: CustomScrollView(
          key: const Key('progress-screen'),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
              sliver: SliverMainAxisGroup(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final mode = _buildSubTabPill(colors);
                          final range = transformation
                              ? _buildViewModePill(colors)
                              : _buildPeriodPill(colors, selectedWeeks);
                          if (constraints.maxWidth < 300 ||
                              MediaQuery.textScalerOf(context).scale(1) >=
                                  1.5) {
                            return Column(
                              children: [
                                mode,
                                const SizedBox(height: 2),
                                range,
                              ],
                            );
                          }
                          return Row(
                            children: [
                              Expanded(child: mode),
                              const SizedBox(width: 8),
                              SizedBox(width: 150, child: range),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                  if (transformation)
                    SliverToBoxAdapter(
                      child: TransformationView(
                        sliderView: _transformationSliderView,
                        onSliderViewChanged: (value) =>
                            setState(() => _transformationSliderView = value),
                      ),
                    )
                  else ...[
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: GymViaSegmentedPill<bool>(
                          expand: true,
                          height: 58,
                          horizontalPadding: 4,
                          style: GymViaPillStyle.softTinted,
                          options: const [
                            GymViaPillOption(
                              value: false,
                              label: 'Overview',
                              key: Key('progress-studio-overview'),
                            ),
                            GymViaPillOption(
                              value: true,
                              label: 'PRs & History',
                              key: Key('progress-studio-history'),
                            ),
                          ],
                          selected: _showRecords,
                          onSelected: (value) =>
                              setState(() => _showRecords = value),
                        ),
                      ),
                    ),
                    ProgressOverview(
                      controller: _controller,
                      recordsOnly: _showRecords,
                      defaultRecordReps: _defaultRecordReps,
                      onDefaultModeChanged: (reps) => setState(() {
                        _defaultRecordReps = reps;
                        _recordModeOverrides.clear();
                      }),
                      imperial: imperial,
                      detailedRadar: _detailedRadar,
                      onRadarModeChanged: (value) =>
                          setState(() => _detailedRadar = value),
                      onOpenMuscleMap: () =>
                          setState(() => _showMuscleMap = true),
                      showWeightedReps: _showWeightedReps,
                      onRepetitionModeChanged: (value) {
                        if (mounted) setState(() => _showWeightedReps = value);
                      },
                      recordModeOverrides: _recordModeOverrides,
                      onExerciseModeChanged: (id, reps) => setState(() {
                        _recordModeOverrides[id] = reps;
                      }),
                      onRetry: refresh,
                      selectedExerciseIds: ref
                          .watch(exerciseRecordSelectionsProvider)
                          .progressIds,
                      catalogue: _catalogue,
                      onSelectExercises: _selectExerciseRecords,
                      selectionError: _selectionError,
                    ),
                    if (_showRecords)
                      SliverToBoxAdapter(
                        child: WorkoutHistoryCard(
                          imperial: imperial,
                          workouts: loadedWeeks == selectedWeeks
                              ? data?.history ?? const []
                              : const [],
                          pendingWorkouts: _controller.pendingWorkouts,
                          syncState: ref.watch(workoutSyncStateProvider),
                          isLoading: loading,
                          hasError: error != null,
                          hasProgress:
                              loadedWeeks == selectedWeeks && data != null,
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

  Widget _buildSubTabPill(GymColors colors) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          height: 36,
          decoration: BoxDecoration(
            color: isDark ? colors.card : Colors.white,
            border: Border.all(color: colors.hairline, width: 1.2),
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Row(
            children: [
              _switchButton(
                'Progress',
                !transformation,
                () => _setTransformation(false),
              ),
              _switchButton(
                'Transform',
                transformation,
                () => _setTransformation(true),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPeriodPill(GymColors colors, int selectedWeeks) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          height: 36,
          decoration: BoxDecoration(
            color: isDark ? colors.card : Colors.white,
            border: Border.all(color: colors.hairline, width: 1.2),
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Row(
            children: [
              for (final weeks in const [4, 8, 12])
                Expanded(
                  child: Semantics(
                    selected: selectedWeeks == weeks,
                    button: true,
                    label: '$weeks weeks',
                    child: InkWell(
                      key: Key('progress-period-$weeks'),
                      onTap: () {
                        if (selectedWeeks != weeks) {
                          HapticFeedback.selectionClick();
                        }
                        unawaited(refresh(weeks: weeks));
                      },
                      borderRadius: BorderRadius.circular(16),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        child: Center(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            curve: kGymViaEaseOut,
                            height: 30,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: selectedWeeks == weeks
                                  ? colors.accent
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '${weeks}W',
                                maxLines: 1,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 11.5,
                                  fontWeight: selectedWeeks == weeks
                                      ? FontWeight.w800
                                      : FontWeight.w700,
                                  color: selectedWeeks == weeks
                                      ? Theme.of(context).colorScheme.onPrimary
                                      : colors.muted,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildViewModePill(GymColors colors) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          height: 36,
          decoration: BoxDecoration(
            color: isDark ? colors.card : Colors.white,
            border: Border.all(color: colors.hairline, width: 1.2),
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Row(
            children: [
              _viewModeSegment(
                key: const Key('transformation-mode-side'),
                label: 'Side',
                active: !_transformationSliderView,
                isDark: isDark,
                colors: colors,
                onTap: () => setState(() => _transformationSliderView = false),
              ),
              _viewModeSegment(
                key: const Key('transformation-mode-reveal'),
                label: 'Reveal',
                active: _transformationSliderView,
                isDark: isDark,
                colors: colors,
                onTap: () => setState(() => _transformationSliderView = true),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _viewModeSegment({
    required Key key,
    required String label,
    required bool active,
    required bool isDark,
    required GymColors colors,
    required VoidCallback onTap,
  }) {
    final activeBg = isDark ? colors.accentSoft : const Color(0xFF11161A);
    final activeInk = isDark ? colors.text : Colors.white;
    return Expanded(
      child: Semantics(
        selected: active,
        button: true,
        child: InkWell(
          key: key,
          onTap: () {
            if (!active) HapticFeedback.selectionClick();
            onTap();
          },
          borderRadius: BorderRadius.circular(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: kGymViaEaseOut,
                height: 30,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active ? activeBg : Colors.transparent,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: active ? activeInk : colors.muted,
                    ),
                  ),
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
    final activeFill = colors.accent;
    return Expanded(
      child: Semantics(
        selected: active,
        button: true,
        child: InkWell(
          onTap: () {
            if (!active) HapticFeedback.selectionClick();
            onTap();
          },
          borderRadius: BorderRadius.circular(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: kGymViaEaseOut,
                height: 30,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active ? activeFill : Colors.transparent,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11,
                      fontWeight: active ? FontWeight.w800 : FontWeight.w700,
                      letterSpacing: 0.2,
                      color: active
                          ? Theme.of(context).colorScheme.onPrimary
                          : colors.muted,
                    ),
                  ),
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
          imperial: ref.read(useImperialUnitsProvider),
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
