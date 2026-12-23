import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/gym_action_card.dart';
import '../../../../shared/widgets/gym_hero_backdrop.dart';
import '../../../profile/presentation/unit_preference.dart';
import '../../domain/live_workout.dart';
import '../../domain/training_programs.dart';
import '../../domain/workout_library_rules.dart';
import '../../domain/workout_set_validation.dart';
import '../controllers/workout_providers.dart';
import '../widgets/exercise_picker.dart';
import '../widgets/workout_move_card.dart';

/// Records a workout that has already been completed, at a past date and time.
///
/// Sets use the same editor and validation as live logging, and Save goes
/// through [WorkoutSessionRepository.finish], so the workout is queued offline
/// exactly like a finished live workout. Discard or Back saves nothing.
class ManualWorkoutScreen extends ConsumerStatefulWidget {
  const ManualWorkoutScreen({
    required this.catalogue,
    this.now = DateTime.now,
    super.key,
  });

  final List<Map<String, dynamic>> catalogue;
  final DateTime Function() now;

  @override
  ConsumerState<ManualWorkoutScreen> createState() =>
      _ManualWorkoutScreenState();
}

class _ManualWorkoutScreenState extends ConsumerState<ManualWorkoutScreen> {
  final List<LiveWorkoutExercise> _exercises = [];
  late final String _draftId =
      'manual-${DateTime.now().microsecondsSinceEpoch}';
  late DateTime _performedAt;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final now = widget.now();
    _performedAt = DateTime(now.year, now.month, now.day, now.hour, now.minute);
  }

  String get _dateLabel {
    final month = _performedAt.month.toString().padLeft(2, '0');
    final day = _performedAt.day.toString().padLeft(2, '0');
    return '${_performedAt.year}-$month-$day';
  }

  Future<void> _pickDate() async {
    final now = widget.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _performedAt.isAfter(today) ? today : _performedAt,
      firstDate: DateTime(2015),
      lastDate: today,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _performedAt = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _performedAt.hour,
        _performedAt.minute,
      );
      _error = null;
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_performedAt),
      initialEntryMode: TimePickerEntryMode.input,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _performedAt = DateTime(
        _performedAt.year,
        _performedAt.month,
        _performedAt.day,
        picked.hour,
        picked.minute,
      );
      _error = null;
    });
  }

  Future<void> _addExercise() async {
    if (_saving) return;
    final picked = await pickCatalogueExercise(context, widget.catalogue);
    if (picked == null || !mounted) return;
    final load = defaultExerciseLoadKg(picked['category'] as String?);
    setState(() {
      _exercises.add(
        LiveWorkoutExercise(
          picked['id'] as String,
          picked['name'] as String,
          exerciseRegion(picked) ?? '',
          [for (var i = 0; i < 3; i++) LiveWorkoutSet(load, 10)],
        ),
      );
      _error = null;
    });
  }

  Future<void> _editSet(LiveWorkoutExercise exercise, int index) async {
    if (_saving) return;
    final set = exercise.sets[index];
    final result = await showWorkoutSetEditor(
      context,
      imperial: ref.read(useImperialUnitsProvider),
      exerciseName: exercise.name,
      setNumber: index + 1,
      initial: WorkoutSetView(reps: set.reps, loadKg: set.weight),
      allowCompletion: false,
    );
    if (result == null || !mounted) return;
    setState(() {
      set.reps = result.reps;
      set.weight = result.loadKg;
      _error = null;
    });
  }

  void _addSet(LiveWorkoutExercise exercise) {
    if (_saving || exercise.sets.length >= 50) return;
    final last = exercise.sets.last;
    setState(() => exercise.sets.add(LiveWorkoutSet(last.weight, last.reps)));
  }

  void _removeSet(LiveWorkoutExercise exercise) {
    if (_saving || exercise.sets.length <= 1) return;
    setState(() => exercise.sets.removeLast());
  }

  void _removeExercise(LiveWorkoutExercise exercise) {
    if (_saving) return;
    setState(() => _exercises.remove(exercise));
  }

  String? _validate() {
    if (_exercises.isEmpty) return 'Add at least one exercise.';
    final sets = _exercises.expand((exercise) => exercise.sets);
    if (sets.any((set) => !isValidWorkoutSet(set.reps, set.weight))) {
      return 'Each set needs valid repetitions and load.';
    }
    if (_performedAt.isAfter(widget.now())) {
      return 'Choose a time that is not in the future.';
    }
    return null;
  }

  Future<void> _save() async {
    if (_saving) return;
    final error = _validate();
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final draft = WorkoutDraft(
      id: _draftId,
      name: 'Workout',
      plannedMinutes: 60,
      elapsedSeconds: 0,
      exercises: [
        for (final exercise in _exercises)
          LiveWorkoutExercise(exercise.id, exercise.name, exercise.muscles, [
            for (final set in exercise.sets)
              LiveWorkoutSet(set.weight, set.reps, completed: true),
          ]),
      ],
    );
    final repository = ref.read(workoutSessionRepositoryProvider);
    try {
      await repository.finish(draft: draft, performedAt: _performedAt);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save workout. Try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final imperial = ref.watch(useImperialUnitsProvider);
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        key: const Key('manual-workout-screen'),
        backgroundColor: colors.background,
        appBar: AppBar(
          backgroundColor: colors.background,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            tooltip: 'Back',
            onPressed: _saving ? null : () => Navigator.pop(context, false),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: Text(
            'LOG COMPLETED WORKOUT',
            style: GymTypography.display(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: colors.text,
            ),
          ),
        ),
        body: Stack(
          children: [
            const Positioned.fill(child: GymHeroBackdrop(showAccentGlow: true)),
            SafeArea(
              top: false,
              child: Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                      children: [
                        _whenCard(context),
                        const SizedBox(height: 12),
                        for (final exercise in _exercises)
                          WorkoutMoveCard(
                            imperial: imperial,
                            name: exercise.name,
                            subtitle: exercise.muscles,
                            status: 'Done',
                            sets: [
                              for (final set in exercise.sets)
                                WorkoutSetView(
                                  reps: set.reps,
                                  loadKg: set.weight,
                                  completed: true,
                                ),
                            ],
                            setKeyPrefix: 'manual-${exercise.id}',
                            onSetTap: (index) => _editSet(exercise, index),
                            onAddSet: () => _addSet(exercise),
                            onRemoveSet: () => _removeSet(exercise),
                            onRemove: () => _removeExercise(exercise),
                          ),
                        GymActionCard(
                          title: 'ADD EXERCISE',
                          subtitle: 'Choose from the exercise library',
                          icon: Icons.add,
                          onTap: _addExercise,
                        ),
                      ],
                    ),
                  ),
                  Material(
                    color: colors.background,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_error case final error?) ...[
                            Text(
                              error,
                              key: const Key('manual-workout-error'),
                              style: GymTypography.body(color: colors.accent),
                            ),
                            const SizedBox(height: 8),
                          ],
                          FilledButton(
                            key: const Key('manual-workout-save'),
                            onPressed: _saving ? null : _save,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 52),
                            ),
                            child: Text(
                              _saving ? 'SAVING…' : 'SAVE WORKOUT',
                              style: GymTypography.display(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          TextButton(
                            key: const Key('manual-workout-discard'),
                            onPressed: _saving
                                ? null
                                : () => Navigator.pop(context, false),
                            child: const Text('Discard'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _whenCard(BuildContext context) {
    final colors = context.gym;
    final time = TimeOfDay.fromDateTime(_performedAt).format(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'COMPLETED AT',
            style: GymTypography.display(
              fontSize: 10,
              letterSpacing: .7,
              color: colors.muted,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                key: const Key('manual-workout-date'),
                onPressed: _saving ? null : _pickDate,
                icon: const Icon(Icons.calendar_today_rounded, size: 16),
                label: Text(_dateLabel),
              ),
              OutlinedButton.icon(
                key: const Key('manual-workout-time'),
                onPressed: _saving ? null : _pickTime,
                icon: const Icon(Icons.schedule_rounded, size: 16),
                label: Text(time),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
