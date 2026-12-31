import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/gym_action_card.dart';
import '../../../../shared/widgets/gym_hero_backdrop.dart';
import '../../../../shared/widgets/gymvia/gymvia_ui.dart';
import '../../../../shared/rive/rive_celebration_overlay.dart';
import '../controllers/workout_feedback.dart';
import '../widgets/live_workout_cards.dart';
import '../../../profile/domain/weight_formatters.dart';
import '../../../profile/presentation/unit_preference.dart';
import '../../domain/live_workout.dart';
import '../../domain/training_programs.dart';
import '../../domain/workout_set_validation.dart';
import '../controllers/workout_session_controller.dart';
import '../widgets/exercise_picker.dart';
import '../widgets/workout_move_card.dart';

class LiveWorkoutScreen extends ConsumerStatefulWidget {
  const LiveWorkoutScreen({
    super.key,
    required this.session,
    required this.catalogue,
    required this.coachAvailable,
    required this.onBack,
    required this.onOpenLibrary,
    required this.onOpenCoach,
    required this.onFinish,
  });

  final WorkoutSessionController session;
  final List<Map<String, dynamic>> catalogue;
  final bool? coachAvailable;
  final VoidCallback onBack;
  final VoidCallback onOpenLibrary;
  final VoidCallback onOpenCoach;
  final Future<WorkoutFinishResult> Function() onFinish;

  @override
  ConsumerState<LiveWorkoutScreen> createState() => _LiveWorkoutScreenState();
}

class _LiveWorkoutScreenState extends ConsumerState<LiveWorkoutScreen> {
  WorkoutSessionController get _session => widget.session;
  List<LiveWorkoutExercise> get _exercises => _session.exercises;
  bool get _running => _session.running;
  bool get _finished => _session.finished;
  bool get _saving => _session.saving;
  String? get _notice => _session.notice;
  int get _plannedMinutes => _session.plannedMinutes;
  (int, int)? get _activeSet => _session.activeSet;

  void _onCompletion(VoidCallback update) {
    final before = workoutMilestones(_session.feedback.totals(_exercises));
    final flex = _session.feedback.flexSignal;
    update();
    if (flex != _session.feedback.flexSignal &&
        workoutMilestones(_session.feedback.totals(_exercises)) > before) {
      HapticFeedback.selectionClick();
    }
  }

  String get _elapsed {
    final seconds = _session.elapsedSeconds;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(seconds ~/ 3600)}:${two(seconds ~/ 60 % 60)}:${two(seconds % 60)}';
  }

  Future<void> _addExercise() async {
    final picked = await pickCatalogueExercise(context, widget.catalogue);
    if (picked == null || !mounted) return;
    _session.addExercise(
      LiveWorkoutExercise(
        picked['id'] as String,
        picked['name'] as String,
        (picked['primaryTarget'] as Map?)?['label'] as String? ??
            picked['primaryMuscleGroup'] as String,
        [
          LiveWorkoutSet(
            defaultExerciseLoadKg(picked['category'] as String?),
            10,
          ),
        ],
      ),
    );
  }

  Future<void> _finish() async {
    if (_saving || _finished) return;
    final totals = _session.feedback.totals(_exercises);
    final owner = _session.feedback;
    final hasRecordBaseline = owner.hasRecordBaseline;
    final imperial = ref.read(useImperialUnitsProvider);
    final result = await widget.onFinish();
    if (!mounted) return;
    switch (result) {
      case WorkoutFinishResult.invalidSet:
        final limit = weightLimitLabel(
          workoutMaxLoadKg,
          imperial: ref.read(useImperialUnitsProvider),
        );
        setState(
          () => _session.notice =
              'Use 1–500 reps and 0–$limit with at most two decimals.',
        );
      case WorkoutFinishResult.noCompletedSets:
        setState(() => _session.notice = 'Complete at least one set.');
      case WorkoutFinishResult.saved:
      case WorkoutFinishResult.ignored:
        // Offline queue acceptance is also a successful save; a rejected save,
        // validation failure or draft replacement must never celebrate.
        if (_finished && identical(_session.feedback, owner)) {
          await showDialog<void>(
            context: context,
            builder: (ctx) => Stack(
              children: [
                RiveCelebrationOverlay(
                  visible: true,
                  summary: WorkoutSummary(
                    totals: totals,
                    hasRecordBaseline: hasRecordBaseline,
                    imperial: imperial,
                    notice: _notice,
                  ),
                  onDismiss: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
          );
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final imperial = ref.watch(useImperialUnitsProvider);
    return ListenableBuilder(
      listenable: _session,
      builder: (context, _) => Stack(
        children: [
          const Positioned.fill(child: GymHeroBackdrop(showAccentGlow: true)),
          _buildWorkout(context, imperial: imperial),
          Positioned(right: 19, bottom: 10, child: _coachLauncher(context)),
        ],
      ),
    );
  }

  Future<void> _addSet(int exerciseIndex) async {
    final exercise = _exercises[exerciseIndex];
    final previous = exercise.sets.isEmpty ? null : exercise.sets.last;
    final result = await showWorkoutSetEditor(
      context,
      imperial: ref.read(useImperialUnitsProvider),
      exerciseName: exercise.name,
      setNumber: exercise.sets.length + 1,
      initial: WorkoutSetView(
        reps: previous?.reps ?? 10,
        loadKg: previous == null ? 0 : previous.weight,
        completed: false,
      ),
    );
    if (result == null || !mounted) return;
    _onCompletion(
      () => _session.addSet(
        exercise,
        LiveWorkoutSet(result.loadKg, result.reps, completed: result.completed),
      ),
    );
  }

  Future<void> _editSet(int exerciseIndex, int setIndex) async {
    final exercise = _exercises[exerciseIndex];
    final set = exercise.sets[setIndex];
    final result = await showWorkoutSetEditor(
      context,
      imperial: ref.read(useImperialUnitsProvider),
      exerciseName: exercise.name,
      setNumber: setIndex + 1,
      initial: WorkoutSetView(
        reps: set.reps,
        loadKg: set.weight,
        completed: set.completed,
      ),
    );
    if (result == null || !mounted) return;
    _onCompletion(
      () => _session.editSet(
        exercise,
        set,
        LiveWorkoutSet(result.loadKg, result.reps, completed: result.completed),
      ),
    );
  }

  Future<void> _renameWorkout() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _RenameWorkoutDialog(initialName: _session.name),
    );
    if (!mounted || name == null || name.trim().isEmpty) return;
    _session.rename(name.trim());
  }

  Widget _buildWorkout(BuildContext context, {required bool imperial}) {
    final colors = context.gym;
    final totals = _session.feedback.totals(_exercises);
    final completed = totals.sets;
    final active = _activeSet;
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.4;
    final textStyle = TextStyle(
      color: colors.text,
      fontWeight: FontWeight.w700,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return ListView(
      key: const Key('workout-screen'),
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 112),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconButton.filledTonal(
                    key: const Key('workout-back-to-hub'),
                    tooltip: 'Back to workout choices',
                    onPressed: widget.onBack,
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'LIVE WORKOUT',
                          style: GymTypography.display(
                            fontSize: 15,
                            color: colors.accent,
                          ),
                        ),
                        if (_exercises.isNotEmpty)
                          Text(
                            _session.name,
                            key: const Key('workout-name'),
                            style: textStyle,
                          ),
                      ],
                    ),
                  ),
                  if (_exercises.isNotEmpty)
                    IconButton(
                      tooltip: 'Rename workout',
                      onPressed: _renameWorkout,
                      icon: const Icon(Icons.edit_outlined),
                    ),
                  IconButton(
                    key: const Key('workout-library-launcher'),
                    tooltip: 'Workout Library',
                    onPressed: widget.onOpenLibrary,
                    icon: const Icon(Icons.grid_view_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              GymViaCard(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                highlighted: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 10,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '$completed/${totals.planned} sets',
                          style: textStyle,
                        ),
                        Text(
                          workoutVolumeLabel(totals.volumeKg, imperial),
                          style: textStyle,
                        ),
                      ],
                    ),
                    WorkoutMilestones(totals: totals),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _finished
                                  ? 'FINISHED'
                                  : _running
                                  ? 'LIVE TRAINING'
                                  : _session.elapsedSeconds > 0
                                  ? 'PAUSED'
                                  : 'READY TO TRAIN',
                              style: GymTypography.display(
                                fontSize: 10,
                                color: colors.accent,
                              ),
                            ),
                            Text(
                              _elapsed,
                              key: const Key('workout-timer'),
                              style: textStyle.copyWith(fontSize: 22),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton.filledTonal(
                              key: const Key('timer-toggle'),
                              tooltip: _running
                                  ? 'Pause workout timer'
                                  : 'Start workout timer',
                              onPressed: _saving || _finished
                                  ? null
                                  : () {
                                      if (_session.setRunning(!_running)) {
                                        unawaited(_session.persist());
                                      }
                                    },
                              icon: Icon(
                                _running ? Icons.pause : Icons.play_arrow,
                              ),
                            ),
                            const SizedBox(width: 6),
                            IconButton.filled(
                              key: const Key('finish-workout'),
                              tooltip: 'Finish workout',
                              onPressed: _saving || _finished ? null : _finish,
                              icon: const Icon(Icons.check),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    LayoutBuilder(
                      builder: (context, c) {
                        final count = large ? 2 : 4;
                        return Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          children: [
                            for (final minutes in [30, 45, 60, 90])
                              SizedBox(
                                width: (c.maxWidth - (count - 1) * 4) / count,
                                child: _durationChip(context, minutes),
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
              if (_exercises.isNotEmpty) ...[
                const SizedBox(height: 8),
                LiveCoachBanner(
                  feedback: _session.feedback,
                  finished: _finished,
                ),
                if (!_finished) ...[
                  const SizedBox(height: 8),
                  LiveRestPanel(session: _session),
                ],
              ],
              const SizedBox(height: 10),
              if (_finished) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: .08),
                    border: Border.all(
                      color: colors.accent.withValues(alpha: .25),
                    ),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Workout complete',
                          style: GymTypography.body(
                            fontSize: 11,
                            color: colors.text,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: _session.reset,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          child: Center(
                            widthFactor: 1,
                            child: Text(
                              'Start over',
                              style: GymTypography.body(
                                fontSize: 11,
                                color: colors.accent,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              for (var i = 0; i < _exercises.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: LiveMoveCard(
                    session: _session,
                    exerciseIndex: i,
                    imperial: imperial,
                    onEdit: (j) => _editSet(i, j),
                    onAdd: () => _addSet(i),
                    onCheck: (j, value) {
                      final e = _exercises[i], prev = e.sets[j];
                      if (prev.completed == value) return;
                      _onCompletion(
                        () => _session.editSet(
                          e,
                          prev,
                          LiveWorkoutSet(
                            prev.weight,
                            prev.reps,
                            completed: value,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              GymActionCard(
                title: 'ADD EXERCISE',
                subtitle: 'Choose from the exercise library',
                icon: Icons.add,
                onTap: _addExercise,
              ),
              const SizedBox(height: 12),
              if (_notice != null)
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Text(
                    _notice!,
                    style: GymTypography.body(color: colors.accent),
                  ),
                ),
              const SizedBox(height: 2),
            ],
          ),
        ),
        _actionButton(
          context,
          active == null ? 'ALL SETS COMPLETE' : 'LOG SET ${completed + 1}',
          onTap: active == null || _saving || _finished
              ? null
              : () => _onCompletion(_session.logSet),
          filled: true,
          key: const Key('log-set'),
        ),
        const SizedBox(height: 9),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Draft changes are saved locally. Finish to sync your completed sets.',
            textAlign: TextAlign.center,
            style: GymTypography.body(fontSize: 9, color: colors.muted),
          ),
        ),
      ],
    );
  }

  Widget _durationChip(BuildContext context, int minutes) {
    final colors = context.gym;
    final selected = _plannedMinutes == minutes;
    return InkWell(
      key: Key('duration-$minutes'),
      onTap: _saving || _finished
          ? null
          : () {
              _session.changeDuration(minutes);
            },
      borderRadius: BorderRadius.circular(10),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: selected ? colors.accent.withValues(alpha: .14) : colors.fill,
          border: Border.all(
            color: selected
                ? colors.accent.withValues(alpha: .5)
                : colors.hairline,
          ),
        ),
        child: Text(
          '$minutes min',
          textAlign: TextAlign.center,
          style: GymTypography.display(
            fontSize: 12,
            color: selected ? colors.accent : colors.muted,
          ),
        ),
      ),
    );
  }

  Widget _coachLauncher(BuildContext context) {
    final colors = context.gym;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Tooltip(
      message: 'Open workout coach',
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Semantics(
            button: true,
            label: 'Open workout coach chat',
            child: InkWell(
              key: const Key('workout-coach-launcher'),
              onTap: widget.onOpenCoach,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: colors.accent,
                  border: Border.all(
                    color: colors.accent.withValues(alpha: .5),
                  ),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: colors.accent.withValues(alpha: .34),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Center(
                  child: SvgPicture.asset(
                    'assets/images/Happy_biceps.svg',
                    width: 23,
                    height: 23,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
            ),
          ),
          if (widget.coachAvailable != null)
            Positioned(
              top: -5,
              right: -4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                decoration: BoxDecoration(
                  color: widget.coachAvailable!
                      ? (dark ? colors.accent : colors.green)
                      : colors.muted,
                  border: Border.all(color: colors.background, width: 2),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  widget.coachAvailable! ? 'ONLINE' : 'OFFLINE',
                  style: GymTypography.display(
                    fontSize: 7,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    letterSpacing: .35,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _actionButton(
    BuildContext context,
    String text, {
    required VoidCallback? onTap,
    required bool filled,
    Key? key,
  }) {
    final colors = context.gym;
    return TactilePressable(
      key: key,
      semanticLabel: text,
      onTap: onTap,
      child: Container(
        constraints: BoxConstraints(minHeight: filled ? 52 : 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(filled ? 16 : 14),
          color: onTap == null
              ? colors.fill
              : filled
              ? colors.accent
              : colors.fill,
          border: filled ? null : Border.all(color: colors.hairline),
          boxShadow: onTap != null && filled
              ? [
                  BoxShadow(
                    color: colors.accent.withValues(alpha: .35),
                    blurRadius: 20,
                  ),
                ]
              : null,
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: GymTypography.display(
            fontSize: filled ? 13 : 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1,
            color: onTap == null
                ? colors.muted
                : filled
                ? Theme.of(context).colorScheme.onPrimary
                : colors.accent,
          ),
        ),
      ),
    );
  }
}

class _RenameWorkoutDialog extends StatefulWidget {
  const _RenameWorkoutDialog({required this.initialName});

  final String initialName;

  @override
  State<_RenameWorkoutDialog> createState() => _RenameWorkoutDialogState();
}

class _RenameWorkoutDialogState extends State<_RenameWorkoutDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: colors.hairline),
    );
    return Dialog(
      alignment: Alignment.center,
      constraints: const BoxConstraints(maxWidth: 420),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      backgroundColor: colors.background,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Rename workout',
                    style: GymTypography.display(
                      fontSize: 22,
                      color: colors.text,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 4),
            TextField(
              controller: _controller,
              autofocus: true,
              maxLength: 24,
              textCapitalization: TextCapitalization.words,
              style: GymTypography.display(fontSize: 15, color: colors.text),
              decoration: InputDecoration(
                labelText: 'Workout name',
                filled: true,
                fillColor: colors.card,
                border: fieldBorder,
                enabledBorder: fieldBorder,
              ),
              onSubmitted: (value) => Navigator.pop(context, value),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () => Navigator.pop(context, _controller.text),
              style: FilledButton.styleFrom(
                backgroundColor: colors.accent,
                foregroundColor: Theme.of(context).colorScheme.onPrimary,
                minimumSize: const Size(0, 52),
              ),
              child: Text('Save', style: GymTypography.display(fontSize: 13)),
            ),
          ],
        ),
      ),
    );
  }
}
