import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/gym_action_card.dart';
import '../../../../shared/widgets/gym_hero_backdrop.dart';
import '../../../../core/widgets/gym_mode_switch.dart';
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
        break;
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
    _session.addSet(
      exercise,
      LiveWorkoutSet(result.loadKg, result.reps, completed: result.completed),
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
    _session.editSet(
      exercise,
      set,
      LiveWorkoutSet(result.loadKg, result.reps, completed: result.completed),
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
    final total = _exercises.fold<int>(0, (n, e) => n + e.sets.length);
    final completed = _exercises.fold<int>(
      0,
      (n, e) => n + e.sets.where((s) => s.completed).length,
    );
    final active = _activeSet;
    return ListView(
      key: const Key('workout-screen'),
      padding: const EdgeInsets.fromLTRB(0, 16, 0, 112),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconButton(
                    key: const Key('workout-back-to-hub'),
                    tooltip: 'Back to workout choices',
                    onPressed: () => widget.onBack(),
                    icon: Icon(Icons.arrow_back_rounded, color: colors.text),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'LIVE WORKOUT',
                      style: GymTypography.display(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: colors.text,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    key: const Key('workout-library-launcher'),
                    onPressed: widget.onOpenLibrary,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      backgroundColor: colors.card,
                      foregroundColor: colors.text,
                      side: BorderSide(color: colors.hairline),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: Icon(
                      Icons.fitness_center,
                      size: 17,
                      color: colors.accent,
                    ),
                    label: Text(
                      'Library',
                      style: GymTypography.display(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              if (_exercises.isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'CURRENT WORKOUT  ',
                            style: GymTypography.display(
                              fontSize: 10,
                              color: colors.muted,
                              letterSpacing: .6,
                            ),
                          ),
                          Text(
                            _session.name,
                            key: const Key('workout-name'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GymTypography.display(
                              fontSize: 13,
                              color: colors.text,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Rename workout',
                      onPressed: _renameWorkout,
                      icon: Icon(
                        Icons.edit_outlined,
                        size: 16,
                        color: colors.muted,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: colors.accent.withValues(alpha: .25),
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      colors.accent.withValues(alpha: .16),
                      colors.accent.withValues(alpha: .04),
                    ],
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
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
                                  letterSpacing: .8,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                _elapsed,
                                key: const Key('workout-timer'),
                                style: GymTypography.display(
                                  fontSize: 32,
                                  fontWeight: FontWeight.w700,
                                  color: colors.text,
                                  height: 1,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '$completed/$total sets | $_plannedMinutes min plan',
                                style: GymTypography.body(
                                  fontSize: 12,
                                  color: colors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 5),
                        _squareButton(
                          context,
                          _running ? Icons.pause : Icons.play_arrow,
                          () {
                            if (_session.setRunning(!_running)) {
                              unawaited(_session.persist());
                            }
                          },
                          key: const Key('timer-toggle'),
                          tooltip: _running
                              ? 'Pause workout timer'
                              : 'Start workout timer',
                        ),
                        const SizedBox(width: 8),
                        _squareButton(
                          context,
                          Icons.check,
                          _finish,
                          key: const Key('finish-workout'),
                          tooltip: 'Finish workout',
                          filled: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Divider(height: 1, color: colors.hairline),
                    const SizedBox(height: 12),
                    Row(
                      children: [30, 45, 60, 90]
                          .map(
                            (minutes) => Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  right: minutes == 90 ? 0 : 7,
                                ),
                                child: _durationChip(context, minutes),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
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
                _exerciseCard(context, i, active, imperial: imperial),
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
          onTap: active == null || _saving ? null : _session.logSet,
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

  Widget _exerciseCard(
    BuildContext context,
    int index,
    (int, int)? active, {
    required bool imperial,
  }) {
    final exercise = _exercises[index];
    final canRemove = !_saving && !_finished && !_session.changingDraft;
    final canRemoveSet =
        canRemove &&
        exercise.sets.length > 1 &&
        exercise.lastIncompleteSet != null;
    final done =
        exercise.sets.isNotEmpty && exercise.sets.every((set) => set.completed);
    return WorkoutMoveCard(
      imperial: imperial,
      name: exercise.name,
      subtitle: exercise.muscles,
      status: done
          ? 'Done'
          : active?.$1 == index
          ? 'Active'
          : 'Next',
      sets: [
        for (final set in exercise.sets)
          WorkoutSetView(
            reps: set.reps,
            loadKg: set.weight,
            completed: set.completed,
          ),
      ],
      activeSetIndex: active?.$1 == index ? active?.$2 : null,
      setKeyPrefix: 'set-$index',
      onSetTap: (setIndex) => _editSet(index, setIndex),
      onAddSet: () => _addSet(index),
      onRemoveSet: canRemoveSet
          ? () => _session.removeLastIncompleteSet(exercise)
          : null,
      onRemove: canRemove ? () => _session.removeExercise(exercise) : null,
    );
  }

  Widget _durationChip(BuildContext context, int minutes) {
    final colors = context.gym;
    final selected = _plannedMinutes == minutes;
    return InkWell(
      key: Key('duration-$minutes'),
      onTap: () {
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

  Widget _squareButton(
    BuildContext context,
    IconData icon,
    VoidCallback onTap, {
    Key? key,
    required String tooltip,
    bool accent = false,
    bool filled = false,
    double size = 48,
  }) {
    final colors = context.gym;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(filled ? 12 : 11),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: filled
                ? colors.accent
                : accent
                ? colors.accent.withValues(alpha: .1)
                : colors.fill,
            borderRadius: BorderRadius.circular(filled ? 12 : 11),
            border: Border.all(
              color: filled
                  ? colors.accent
                  : accent
                  ? colors.accent.withValues(alpha: .28)
                  : colors.hairline,
            ),
            boxShadow: filled
                ? [
                    BoxShadow(
                      color: colors.accent.withValues(alpha: .4),
                      blurRadius: 14,
                    ),
                  ]
                : null,
          ),
          child: Icon(
            icon,
            size: accent ? 17 : 20,
            color: filled
                ? Colors.white
                : accent
                ? colors.accent
                : colors.text,
          ),
        ),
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
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(filled ? 16 : 14),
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
                ? Colors.white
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
                backgroundColor: GymModeSwitch.selectedFill(context),
                foregroundColor: Colors.white,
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
