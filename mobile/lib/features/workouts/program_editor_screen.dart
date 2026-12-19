import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../core/theme/gym_theme.dart';
import '../../core/theme/gym_typography.dart';
import '../../core/widgets/gym_action_card.dart';
import '../../core/widgets/gym_hero_backdrop.dart';
import 'exercise_picker.dart';
import 'training_programs.dart';
import 'workout_move_card.dart';

class ProgramEditorScreen extends StatefulWidget {
  const ProgramEditorScreen({
    required this.existing,
    required this.asNew,
    required this.catalogue,
    required this.onSave,
    required this.imperial,
    this.ownerName,
    super.key,
  });

  final TrainingProgram? existing;
  final bool asNew;
  final bool imperial;
  final String? ownerName;
  final List<Map<String, dynamic>> catalogue;
  final Future<void> Function(Map<String, Object?> body) onSave;

  @override
  State<ProgramEditorScreen> createState() => _ProgramEditorScreenState();
}

class _ProgramEditorScreenState extends State<ProgramEditorScreen> {
  late final TextEditingController _name;
  late final TextEditingController _description;
  late final List<Map<String, Object?>> _exercises;
  late final _catalogueById = {
    for (final exercise in widget.catalogue) exercise['id']: exercise,
  };
  bool _saving = false;
  String? _error;

  String _defaultName() {
    final owner = widget.ownerName?.trim();
    if (owner == null || owner.isEmpty) return 'My Workout';
    const suffix = "'s Workout";
    var remaining = 120 - suffix.length;
    final name = owner.characters
        .takeWhile((character) {
          remaining -= character.length;
          return remaining >= 0;
        })
        .join()
        .trimRight();
    return name.isEmpty ? 'My Workout' : '$name$suffix';
  }

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _name = TextEditingController(text: existing?.name ?? _defaultName());
    _description = TextEditingController(text: existing?.description ?? '');
    _exercises = <Map<String, Object?>>[
      if (existing != null)
        for (var i = 0; i < existing.moves.length; i++)
          {
            'exerciseId': existing.exerciseIds[i],
            'exerciseName': existing.moves[i],
            'targetSets': existing.targetSets[i],
            'targetReps': existing.targetReps[i],
            'targetLoadKg': existing.targetLoads[i],
            'restSeconds': existing.restSeconds.elementAtOrNull(i),
          },
    ];
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  String _exerciseName(Map<String, Object?> item) {
    final exerciseId = item['exerciseId'];
    return item['exerciseName'] as String? ??
        _catalogueById[exerciseId]?['name'] as String? ??
        exerciseId.toString();
  }

  String _exerciseSubtitle(Map<String, Object?> item) {
    final exercise = _catalogueById[item['exerciseId']];
    final target = exercise?['primaryTarget'] as Map?;
    final region = (target?['label'] as String?)?.trim();
    final muscle = (exercise?['primaryMuscleGroup'] as String?)?.trim();
    final rest = item['restSeconds'];
    return [
      if (region != null && region.isNotEmpty)
        region
      else if (muscle != null && muscle.isNotEmpty)
        muscle,
      if (rest != null) 'Rest $rest sec',
    ].join(' · ');
  }

  Future<void> _save() async {
    if (_saving) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if (_name.text.trim().isEmpty || _exercises.isEmpty) {
      setState(() => _error = 'A program needs a name and exercise.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave({
        'name': _name.text.trim(),
        'description': _description.text.trim(),
        'exercises': [
          for (final item in _exercises)
            Map<String, Object?>.of(item)..remove('exerciseName'),
        ],
      });
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        final data = error is DioException ? error.response?.data : null;
        final detail = data is Map ? data['error'] : null;
        setState(() {
          _saving = false;
          _error = detail is String && detail.isNotEmpty
              ? detail
              : 'Could not save program. Check your connection and try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return PopScope<bool>(
      canPop: !_saving,
      child: Scaffold(
        key: const Key('program-editor-screen'),
        backgroundColor: colors.background,
        appBar: AppBar(
          backgroundColor: colors.background,
          foregroundColor: colors.text,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            key: const Key('program-editor-back'),
            tooltip: 'Back',
            onPressed: _saving ? null : () => Navigator.pop(context, false),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: Text(
            widget.existing == null || widget.asNew
                ? 'CREATE PROGRAM'
                : 'EDIT PROGRAM',
            style: GymTypography.display(
              fontSize: 24,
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
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      children: [
                        TextField(
                          controller: _name,
                          enabled: !_saving,
                          style: GymTypography.display(
                            fontSize: 15,
                            color: colors.text,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Name',
                            labelStyle: GymTypography.display(
                              fontSize: 13,
                              color: colors.muted,
                            ),
                          ),
                        ),
                        TextField(
                          controller: _description,
                          enabled: !_saving,
                          style: GymTypography.display(
                            fontSize: 15,
                            color: colors.text,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Description',
                            labelStyle: GymTypography.display(
                              fontSize: 13,
                              color: colors.muted,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        for (final item in _exercises)
                          WorkoutMoveCard(
                            imperial: widget.imperial,
                            name: _exerciseName(item),
                            subtitle: _exerciseSubtitle(item),
                            status: 'Plan',
                            sets: [
                              for (
                                var setIndex = 0;
                                setIndex < (item['targetSets'] as int);
                                setIndex++
                              )
                                WorkoutSetView(
                                  reps: item['targetReps'] as int,
                                  loadKg: (item['targetLoadKg'] as num?)
                                      ?.toDouble(),
                                ),
                            ],
                            setKeyPrefix: 'program-${item['exerciseId']}',
                            onSetTap: (setIndex) async {
                              if (_saving) return;
                              final result = await showWorkoutSetEditor(
                                context,
                                imperial: widget.imperial,
                                exerciseName: _exerciseName(item),
                                setNumber: setIndex + 1,
                                initial: WorkoutSetView(
                                  reps: item['targetReps'] as int,
                                  loadKg: (item['targetLoadKg'] as num?)
                                      ?.toDouble(),
                                ),
                                allowCompletion: false,
                              );
                              if (result != null && mounted) {
                                setState(() {
                                  item['targetReps'] = result.reps;
                                  item['targetLoadKg'] = result.loadKg;
                                });
                              }
                            },
                            onAddSet: () {
                              if (!_saving &&
                                  (item['targetSets'] as int) < 50) {
                                setState(
                                  () => item['targetSets'] =
                                      (item['targetSets'] as int) + 1,
                                );
                              }
                            },
                            onRemoveSet: () {
                              if (!_saving && (item['targetSets'] as int) > 1) {
                                setState(
                                  () => item['targetSets'] =
                                      (item['targetSets'] as int) - 1,
                                );
                              }
                            },
                            onRemove: () {
                              if (!_saving) {
                                setState(() => _exercises.remove(item));
                              }
                            },
                          ),
                        GymActionCard(
                          title: 'ADD EXERCISE',
                          subtitle: 'Choose from the exercise library',
                          icon: Icons.add,
                          onTap: () async {
                            if (_saving) return;
                            FocusManager.instance.primaryFocus?.unfocus();
                            final picked = await pickCatalogueExercise(
                              context,
                              widget.catalogue,
                            );
                            if (picked != null && mounted) {
                              final category = picked['category'] as String?;
                              final defaultLoadKg =
                                  category?.trim().toLowerCase() == 'resistance'
                                  ? 10.0
                                  : null;
                              setState(
                                () => _exercises.add({
                                  'exerciseId': picked['id'],
                                  'targetSets': 3,
                                  'targetReps': 10,
                                  'targetLoadKg': defaultLoadKg,
                                  'restSeconds': null,
                                }),
                              );
                            }
                          },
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
                              style: GymTypography.body(color: colors.accent),
                            ),
                            const SizedBox(height: 8),
                          ],
                          FilledButton(
                            onPressed: _saving ? null : _save,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 52),
                            ),
                            child: Text(
                              _saving ? 'SAVING…' : 'SAVE PROGRAM',
                              style: GymTypography.display(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (widget.asNew)
                            TextButton(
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
}
