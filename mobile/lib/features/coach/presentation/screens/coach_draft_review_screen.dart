import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../shared/widgets/gym_hero_backdrop.dart';
import '../../../profile/presentation/unit_preference.dart';
import '../../../progress/presentation/progress_formatters.dart';
import '../../../workouts/presentation/widgets/exercise_picker.dart';
import '../../../workouts/presentation/widgets/workout_move_card.dart';
import '../../../workouts/data/workout_repository.dart';
import '../../application/coach_models.dart';

class _EditableSet {
  _EditableSet({required this.reps, required this.loadKg});

  int reps;
  double? loadKg;
}

class _EditableExercise {
  _EditableExercise({
    required this.exerciseId,
    required this.name,
    required this.regionLabel,
    required this.sets,
  });

  String? exerciseId;
  String name;
  String regionLabel;
  List<_EditableSet> sets;
}

/// Editable review screen for AI-parsed workout logs.
/// Approve saves via the existing [WorkoutRepository.finish] path with an
/// idempotent UUID operationId; Edit keeps the user in review; Discard saves nothing.
class CoachDraftReviewScreen extends ConsumerStatefulWidget {
  const CoachDraftReviewScreen({
    required this.draft,
    required this.catalogue,
    this.onWorkoutSaved,
    super.key,
  });

  final CoachLoggingDraft draft;
  final List<Map<String, dynamic>> catalogue;
  final VoidCallback? onWorkoutSaved;

  @override
  ConsumerState<CoachDraftReviewScreen> createState() =>
      _CoachDraftReviewScreenState();
}

class _CoachDraftReviewScreenState
    extends ConsumerState<CoachDraftReviewScreen> {
  late DateTime _workoutDate;
  late List<_EditableExercise> _entries;
  late final String _operationId;
  late final String _draftId;
  bool _saving = false;
  bool _showOriginalNote = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _operationId = _newUuidV4();
    _draftId = 'coach-log-${DateTime.now().microsecondsSinceEpoch}';
    _workoutDate =
        _parseDate(widget.draft.proposedWorkoutDate) ?? DateTime.now();
    _entries = widget.draft.exercises.map((entry) {
      final count = (entry.sets ?? 1).clamp(1, 50);
      final reps = (entry.repetitions ?? 8).clamp(1, 500);
      return _EditableExercise(
        exerciseId: entry.matched ? entry.exerciseId : null,
        name: entry.exerciseName.isEmpty
            ? entry.rawExerciseName
            : entry.exerciseName,
        regionLabel: entry.primaryTargetLabel ?? entry.category,
        sets: [
          for (var i = 0; i < count; i++)
            _EditableSet(reps: reps, loadKg: entry.loadKg),
        ],
      );
    }).toList();
  }

  static DateTime? _parseDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final parts = raw.trim().split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d, 12);
  }

  static String _formatDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String _newUuidV4() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex(int v) => v.toRadixString(16).padLeft(2, '0');
    final h = bytes.map(hex).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _workoutDate.isAfter(now) ? now : _workoutDate,
      firstDate: DateTime(2015),
      lastDate: now,
    );
    if (picked != null && mounted) {
      setState(
        () =>
            _workoutDate = DateTime(picked.year, picked.month, picked.day, 12),
      );
    }
  }

  Future<void> _replaceExercise(int index) async {
    final selected = await pickCatalogueExercise(context, widget.catalogue);
    if (selected == null || !mounted) return;
    setState(() {
      _entries[index].exerciseId = selected['id'] as String;
      _entries[index].name = selected['name'] as String;
      _entries[index].regionLabel =
          (selected['primaryTarget'] as Map?)?['label'] as String? ??
          selected['primaryMuscleGroup'] as String? ??
          'Exercise';
      _error = null;
    });
  }

  Future<void> _addExercise() async {
    final selected = await pickCatalogueExercise(context, widget.catalogue);
    if (selected == null || !mounted) return;
    setState(() {
      _entries.add(
        _EditableExercise(
          exerciseId: selected['id'] as String,
          name: selected['name'] as String,
          regionLabel:
              (selected['primaryTarget'] as Map?)?['label'] as String? ??
              selected['primaryMuscleGroup'] as String? ??
              'Exercise',
          sets: [_EditableSet(reps: 10, loadKg: null)],
        ),
      );
      _error = null;
    });
  }

  Future<void> _editSet(int entryIndex, int setIndex) async {
    final entry = _entries[entryIndex];
    final set = entry.sets[setIndex];
    final result = await showWorkoutSetEditor(
      context,
      imperial: ref.read(useImperialUnitsProvider),
      exerciseName: entry.name,
      setNumber: setIndex + 1,
      initial: WorkoutSetView(reps: set.reps, loadKg: set.loadKg),
      allowCompletion: false,
    );
    if (result == null || !mounted) return;
    setState(() {
      set.reps = result.reps;
      set.loadKg = result.loadKg;
      _error = null;
    });
  }

  String? _validateBeforeSave() {
    if (_entries.isEmpty) {
      return 'Add at least one exercise before approving this workout.';
    }
    var totalSets = 0;
    for (final entry in _entries) {
      if (entry.exerciseId == null || entry.exerciseId!.isEmpty) {
        return 'Match "${entry.name}" to an existing or custom exercise before approving.';
      }
      if (entry.sets.isEmpty) {
        return 'Add at least one set for "${entry.name}".';
      }
      totalSets += entry.sets.length;
    }
    if (totalSets > 1500) {
      return 'Workouts cannot exceed 1,500 sets.';
    }
    return null;
  }

  Future<void> _approve() async {
    final validation = _validateBeforeSave();
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }

    final totalSets = _entries.fold<int>(0, (sum, e) => sum + e.sets.length);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Save workout log?'),
        content: Text(
          'Save ${_entries.length} exercise(s) and $totalSets set(s) for ${_formatDate(_workoutDate)}?',
        ),
        actions: [
          TextButton(
            key: const Key('coach-draft-edit'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Edit'),
          ),
          FilledButton(
            key: const Key('coach-draft-confirm-save'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Approve'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final flatSets = <Map<String, dynamic>>[];
      for (final entry in _entries) {
        for (final set in entry.sets) {
          flatSets.add({
            'exerciseId': entry.exerciseId,
            'repetitions': set.reps,
            'loadKg': set.loadKg,
          });
        }
      }

      final performedAtUtc = DateTime(
        _workoutDate.year,
        _workoutDate.month,
        _workoutDate.day,
        12,
      ).toUtc().toIso8601String();

      await ref
          .read(workoutRepositoryProvider)
          .finish(
            draftId: _draftId,
            body: {
              'operationId': _operationId,
              'performedAtUtc': performedAtUtc,
              'sets': flatSets,
            },
          );
      widget.onWorkoutSaved?.call();
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save right now. Your workout draft and original note are preserved so you can retry.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final imperial = ref.watch(useImperialUnitsProvider);
    final colors = context.gym;
    final accent = colors.yellow;
    final onAccent = accent.computeLuminance() > 0.35
        ? const Color(0xFF14141C)
        : Colors.white;

    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        key: const Key('coach-draft-review-screen'),
        backgroundColor: colors.background,
        body: Stack(
          children: [
            const Positioned.fill(
              child: GymHeroBackdrop(showAccentGlow: false),
            ),
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                    child: Row(
                      children: [
                        IconButton(
                          key: const Key('coach-draft-back'),
                          tooltip: 'Back to chat',
                          onPressed: _saving
                              ? null
                              : () => Navigator.of(context).pop(false),
                          icon: Icon(
                            Icons.arrow_back_rounded,
                            color: colors.text,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'REVIEW WORKOUT LOG',
                                style: GymTypography.display(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: colors.text,
                                ),
                              ),
                              Text(
                                'Edit any exercise, set, rep, load, or date before saving.',
                                style: GymTypography.body(
                                  fontSize: 12,
                                  color: colors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colors.card,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: colors.red.withValues(alpha: .5),
                          ),
                        ),
                        child: Text(
                          _error!,
                          style: GymTypography.body(
                            fontSize: 12,
                            color: colors.red,
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      children: [
                        // Date selector card
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: colors.card,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: colors.hairline),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.calendar_today_rounded,
                                size: 18,
                                color: accent,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'WORKOUT DATE',
                                      style: GymTypography.display(
                                        fontSize: 10,
                                        letterSpacing: .7,
                                        color: colors.muted,
                                      ),
                                    ),
                                    Text(
                                      _formatDate(_workoutDate),
                                      key: const Key('coach-draft-date-value'),
                                      style: GymTypography.display(
                                        fontSize: 16,
                                        color: colors.text,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              OutlinedButton(
                                key: const Key('coach-draft-change-date'),
                                onPressed: _saving ? null : _pickDate,
                                child: const Text('Change'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        // Original note reference
                        Material(
                          color: colors.card,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                            side: BorderSide(color: colors.hairline),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            title: Text(
                              'Original note',
                              style: GymTypography.body(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: colors.text,
                              ),
                            ),
                            subtitle: _showOriginalNote
                                ? Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Text(
                                      widget.draft.originalText,
                                      style: GymTypography.body(
                                        fontSize: 12,
                                        color: colors.muted,
                                        height: 1.4,
                                      ),
                                    ),
                                  )
                                : null,
                            trailing: Icon(
                              _showOriginalNote
                                  ? Icons.expand_less_rounded
                                  : Icons.expand_more_rounded,
                              color: colors.muted,
                            ),
                            onTap: () => setState(
                              () => _showOriginalNote = !_showOriginalNote,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        for (var i = 0; i < _entries.length; i++) ...[
                          _DraftExerciseCard(
                            imperial: imperial,
                            entry: _entries[i],
                            accent: accent,
                            disabled: _saving,
                            onChangeExercise: () => _replaceExercise(i),
                            onRemoveExercise: () =>
                                setState(() => _entries.removeAt(i)),
                            onTapSet: (setIndex) => _editSet(i, setIndex),
                            onRemoveSet: (setIndex) {
                              if (_entries[i].sets.length <= 1) return;
                              setState(
                                () => _entries[i].sets.removeAt(setIndex),
                              );
                            },
                            onAddSet: () {
                              final last = _entries[i].sets.isNotEmpty
                                  ? _entries[i].sets.last
                                  : _EditableSet(reps: 10, loadKg: null);
                              setState(() {
                                _entries[i].sets.add(
                                  _EditableSet(
                                    reps: last.reps,
                                    loadKg: last.loadKg,
                                  ),
                                );
                              });
                            },
                          ),
                          const SizedBox(height: 12),
                        ],
                        OutlinedButton.icon(
                          key: const Key('coach-draft-add-exercise'),
                          onPressed: _saving ? null : _addExercise,
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Add exercise'),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      border: Border(top: BorderSide(color: colors.hairline)),
                    ),
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        OutlinedButton(
                          key: const Key('coach-draft-discard'),
                          onPressed: _saving
                              ? null
                              : () => Navigator.of(context).pop(false),
                          child: const Text('Discard'),
                        ),
                        FilledButton.icon(
                          key: const Key('coach-draft-approve'),
                          onPressed: _saving ? null : _approve,
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: onAccent,
                          ),
                          icon: _saving
                              ? SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: onAccent,
                                  ),
                                )
                              : const Icon(Icons.check_rounded, size: 18),
                          label: Text(_saving ? 'Saving...' : 'Approve & Save'),
                        ),
                      ],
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

class _DraftExerciseCard extends StatelessWidget {
  const _DraftExerciseCard({
    required this.entry,
    required this.accent,
    required this.disabled,
    required this.onChangeExercise,
    required this.onRemoveExercise,
    required this.onTapSet,
    required this.onRemoveSet,
    required this.onAddSet,
    required this.imperial,
  });

  final _EditableExercise entry;
  final Color accent;
  final bool disabled;
  final bool imperial;
  final VoidCallback onChangeExercise;
  final VoidCallback onRemoveExercise;
  final ValueChanged<int> onTapSet;
  final ValueChanged<int> onRemoveSet;
  final VoidCallback onAddSet;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final unmatched = entry.exerciseId == null || entry.exerciseId!.isEmpty;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: unmatched ? colors.red.withValues(alpha: .6) : colors.hairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.name,
                      style: GymTypography.display(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: colors.text,
                      ),
                    ),
                    Text(
                      unmatched
                          ? 'Unmatched — tap Match to choose an exercise'
                          : entry.regionLabel,
                      style: GymTypography.body(
                        fontSize: 11,
                        color: unmatched ? colors.red : colors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: disabled ? null : onChangeExercise,
                child: Text(unmatched ? 'Match' : 'Change'),
              ),
              IconButton(
                tooltip: 'Remove exercise',
                onPressed: disabled ? null : onRemoveExercise,
                icon: Icon(Icons.delete_outline_rounded, color: colors.muted),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < entry.sets.length; i++)
            InkWell(
              onTap: disabled ? null : () => onTapSet(i),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: colors.fill,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Text(
                      'SET ${i + 1}',
                      style: GymTypography.display(
                        fontSize: 11,
                        color: accent,
                        letterSpacing: .6,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        '${entry.sets[i].reps} reps · ${formatSetLoad(entry.sets[i].loadKg, imperial: imperial)}',
                        style: GymTypography.body(
                          fontSize: 13,
                          color: colors.text,
                        ),
                      ),
                    ),
                    Icon(Icons.edit_outlined, size: 16, color: colors.muted),
                    if (entry.sets.length > 1) ...[
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'Remove set ${i + 1}',
                        visualDensity: VisualDensity.compact,
                        onPressed: disabled ? null : () => onRemoveSet(i),
                        icon: Icon(Icons.close, size: 16, color: colors.muted),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: disabled ? null : onAddSet,
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Add set'),
            ),
          ),
        ],
      ),
    );
  }
}
