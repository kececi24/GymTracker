import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/storage/local_workout_repository.dart';
import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/gym_mode_switch.dart';
import '../../../../shared/widgets/gym_hero_backdrop.dart';
import '../../../profile/presentation/unit_preference.dart';
import '../../../progress/presentation/progress_formatters.dart';
import '../../../workouts/presentation/widgets/exercise_picker.dart';
import '../../../workouts/presentation/widgets/workout_move_card.dart';
import '../../../workouts/data/workout_repository.dart';
import '../../../moderation/data/moderation_repository.dart';
import '../../../moderation/presentation/report_dialog.dart';
import '../../application/coach_models.dart';
import '../widgets/coach_action_dialog.dart';

class CoachDraftReviewResult {
  const CoachDraftReviewResult.discarded() : receipt = null;
  const CoachDraftReviewResult.saved(CoachWorkoutReceipt this.receipt);

  final CoachWorkoutReceipt? receipt;
}

class _EditableSet {
  _EditableSet({
    required this.reps,
    required this.loadKg,
    this.needsLoadReview = false,
  });

  int reps;
  double? loadKg;
  bool needsLoadReview;

  factory _EditableSet.fromJson(Map<String, dynamic> json) => _EditableSet(
    reps: json['reps'] as int,
    loadKg: (json['loadKg'] as num?)?.toDouble(),
    needsLoadReview: json['needsLoadReview'] == true,
  );

  Map<String, dynamic> toJson() => {
    'reps': reps,
    'loadKg': loadKg,
    if (needsLoadReview) 'needsLoadReview': true,
  };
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

  factory _EditableExercise.fromJson(Map<String, dynamic> json) =>
      _EditableExercise(
        exerciseId: json['exerciseId'] as String?,
        name: json['name'] as String,
        regionLabel: json['regionLabel'] as String,
        sets: (json['sets'] as List)
            .cast<Map<String, dynamic>>()
            .map(_EditableSet.fromJson)
            .toList(),
      );

  Map<String, dynamic> toJson() => {
    'exerciseId': exerciseId,
    'name': name,
    'regionLabel': regionLabel,
    'sets': sets.map((set) => set.toJson()).toList(),
  };
}

/// Editable review screen for AI-parsed workout logs.
/// Approve saves via [WorkoutRepository.finishCoachWorkout] with an
/// idempotent UUID operationId; Edit keeps the user in review; Discard saves nothing.
class CoachDraftReviewScreen extends ConsumerStatefulWidget {
  const CoachDraftReviewScreen({
    required this.draft,
    required this.catalogue,
    required this.operationId,
    required this.onDraftEdited,
    this.reviewEdits,
    this.onWorkoutSaved,
    this.historyDraftId,
    this.historyOwner,
    this.reportOwnerUid,
    super.key,
  });

  final CoachLoggingDraft draft;
  final List<Map<String, dynamic>> catalogue;
  final String operationId;
  final String? historyDraftId;
  final String? historyOwner;
  final Map<String, dynamic>? reviewEdits;
  final Future<void> Function(Map<String, dynamic>) onDraftEdited;
  final VoidCallback? onWorkoutSaved;
  final String? reportOwnerUid;

  @override
  ConsumerState<CoachDraftReviewScreen> createState() =>
      _CoachDraftReviewScreenState();
}

class _CoachDraftReviewScreenState
    extends ConsumerState<CoachDraftReviewScreen> {
  late DateTime _workoutDate;
  late List<_EditableExercise> _entries;
  Future<void>? _pendingEdit;
  bool _saving = false;
  bool _showOriginalNote = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final edits = widget.reviewEdits;
    _workoutDate =
        _parseDate(
          edits?['workoutDate'] as String? ?? widget.draft.proposedWorkoutDate,
        ) ??
        DateTime.now();
    if (edits != null) {
      _entries = (edits['exercises'] as List)
          .cast<Map<String, dynamic>>()
          .map(_EditableExercise.fromJson)
          .toList();
      return;
    }
    _entries = widget.draft.exercises.map((entry) {
      final isImport = widget.historyDraftId != null;
      final count = (entry.sets ?? (isImport ? 0 : 1)).clamp(0, 50);
      final reps = (entry.repetitions ?? (isImport ? 0 : 8)).clamp(0, 500);
      return _EditableExercise(
        exerciseId: entry.matched ? entry.exerciseId : null,
        name: entry.exerciseName.isEmpty
            ? entry.rawExerciseName
            : entry.exerciseName,
        regionLabel: entry.primaryTargetLabel ?? entry.category,
        sets: [
          for (var i = 0; i < count; i++)
            _EditableSet(
              reps: reps,
              loadKg: entry.loadKg,
              needsLoadReview:
                  isImport &&
                  entry.loadKg == null &&
                  (entry.missingFields.contains('units') ||
                      entry.missingFields.contains('load')),
            ),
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

  void _editDraft(VoidCallback edit) {
    setState(() {
      edit();
      _error = null;
    });
    _pendingEdit = widget.onDraftEdited({
      'workoutDate': _formatDate(_workoutDate),
      'exercises': _entries.map((entry) => entry.toJson()).toList(),
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _workoutDate.isAfter(now) ? now : _workoutDate,
      firstDate: _workoutDate.year < 2015 ? _workoutDate : DateTime(2015),
      lastDate: now,
    );
    if (picked != null && mounted) {
      _editDraft(
        () =>
            _workoutDate = DateTime(picked.year, picked.month, picked.day, 12),
      );
    }
  }

  Future<void> _replaceExercise(int index) async {
    final selected = await pickCatalogueExercise(context, widget.catalogue);
    if (selected == null || !mounted) return;
    _editDraft(() {
      _entries[index].exerciseId = selected['id'] as String;
      _entries[index].name = selected['name'] as String;
      _entries[index].regionLabel =
          (selected['primaryTarget'] as Map?)?['label'] as String? ??
          selected['primaryMuscleGroup'] as String? ??
          'Exercise';
    });
  }

  Future<void> _addExercise() async {
    final selected = await pickCatalogueExercise(context, widget.catalogue);
    if (selected == null || !mounted) return;
    _editDraft(() {
      _entries.add(
        _EditableExercise(
          exerciseId: selected['id'] as String,
          name: selected['name'] as String,
          regionLabel:
              (selected['primaryTarget'] as Map?)?['label'] as String? ??
              selected['primaryMuscleGroup'] as String? ??
              'Exercise',
          sets: [
            _EditableSet(
              reps: widget.historyDraftId == null ? 10 : 0,
              loadKg: null,
            ),
          ],
        ),
      );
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
    _editDraft(() {
      set.reps = result.reps;
      set.loadKg = result.loadKg;
      set.needsLoadReview = false;
    });
  }

  String? _validateBeforeSave() {
    final now = DateTime.now();
    if (widget.historyDraftId != null &&
        _workoutDate.isAfter(DateTime(now.year, now.month, now.day, 23, 59))) {
      return 'Choose a workout date up to today.';
    }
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
      if (entry.sets.any((set) => set.reps == 0 || set.needsLoadReview)) {
        return 'Review the missing reps or load for "${entry.name}".';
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

    final exerciseCount = _entries.length;
    final totalSets = _entries.fold<int>(0, (sum, e) => sum + e.sets.length);
    final exerciseLabel = exerciseCount == 1 ? 'exercise' : 'exercises';
    final setLabel = totalSets == 1 ? 'set' : 'sets';
    final date = MaterialLocalizations.of(context).formatFullDate(_workoutDate);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => CoachActionDialog(
        icon: Icons.fact_check_outlined,
        title: 'Save this workout?',
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$exerciseCount $exerciseLabel · $totalSets $setLabel'),
            const SizedBox(height: 6),
            Text(
              date,
              style: GymTypography.body(color: dialogContext.gym.muted),
            ),
          ],
        ),
        actions: [
          OutlinedButton(
            key: const Key('coach-draft-edit'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            key: const Key('coach-draft-confirm-save'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: CoachActionDialog.primaryButtonStyle(dialogContext),
            child: const Text('Save workout'),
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
      await _pendingEdit;
      if (!mounted) return;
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

      final now = DateTime.now();
      final performedAtUtc = coachWorkoutPerformedAt(
        _workoutDate,
        now,
      ).toUtc().toIso8601String();
      final receipt = CoachWorkoutReceipt(
        operationId: widget.operationId,
        savedAt: now.toUtc(),
        workoutDate: _workoutDate,
        exercises: [
          for (final exercise in _entries)
            (
              name: exercise.name,
              sets: [
                for (final set in exercise.sets)
                  (reps: set.reps, loadKg: set.loadKg),
              ],
            ),
        ],
      );

      final repository = ref.read(workoutRepositoryProvider);
      if (widget.historyOwner case final owner? when owner != repository.uid) {
        throw StateError('The workout belongs to a different account.');
      }
      await repository.finishCoachWorkout(
        draftId:
            widget.historyDraftId ?? LocalWorkoutRepository.coachLoggingDraftId,
        body: {
          'operationId': widget.operationId,
          'performedAtUtc': performedAtUtc,
          'sets': flatSets,
        },
        receipt: receipt.toJson(),
      );
      widget.onWorkoutSaved?.call();
      if (!mounted) return;
      Navigator.of(context).pop(CoachDraftReviewResult.saved(receipt));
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
    final actionFill = GymModeSwitch.selectedFill(context);
    final reportId = widget.draft.assistantMessageId;
    final reportOwner = widget.reportOwnerUid;

    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        key: const Key('coach-draft-review-screen'),
        backgroundColor: colors.background,
        appBar: AppBar(
          backgroundColor: colors.background,
          foregroundColor: colors.text,
          leading: IconButton(
            key: const Key('coach-draft-back'),
            tooltip: widget.historyDraftId == null
                ? 'Back to chat'
                : 'Back to imported workouts',
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          actions: [
            if (reportId != null && reportId.isNotEmpty && reportOwner != null)
              IconButton(
                tooltip: 'Report Coach response',
                icon: const Icon(Icons.flag_outlined),
                onPressed: _saving
                    ? null
                    : () => showModerationReportDialog(
                        context,
                        reporterUid: reportOwner,
                        target: ReportTarget.coachResponse(id: reportId),
                      ),
              ),
          ],
          title: Text(
            'Review workout log',
            style: GymTypography.display(
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        body: Stack(
          children: [
            const Positioned.fill(
              child: GymHeroBackdrop(showAccentGlow: false),
            ),
            SafeArea(
              top: false,
              child: Column(
                children: [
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
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Color.alphaBlend(
                              actionFill.withValues(alpha: .08),
                              colors.card,
                            ),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: actionFill.withValues(alpha: .35),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: actionFill,
                                  borderRadius: BorderRadius.circular(
                                    GymModeSwitch.optionRadius,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.calendar_today_rounded,
                                  size: 18,
                                  color: Colors.white,
                                ),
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
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: colors.accent,
                                  side: BorderSide(
                                    color: actionFill.withValues(alpha: .4),
                                  ),
                                ),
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
                        if (widget.historyDraftId != null)
                          if (widget.draft.clarificationQuestion
                              case final question?)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Text(question),
                            ),
                        for (var i = 0; i < _entries.length; i++) ...[
                          _DraftExerciseCard(
                            imperial: imperial,
                            entry: _entries[i],
                            disabled: _saving,
                            onChangeExercise: () => _replaceExercise(i),
                            onRemoveExercise: () =>
                                _editDraft(() => _entries.removeAt(i)),
                            onTapSet: (setIndex) => _editSet(i, setIndex),
                            onRemoveSet: (setIndex) {
                              if (_entries[i].sets.length <= 1) return;
                              _editDraft(
                                () => _entries[i].sets.removeAt(setIndex),
                              );
                            },
                            onAddSet: () {
                              final last = _entries[i].sets.isNotEmpty
                                  ? _entries[i].sets.last
                                  : _EditableSet(
                                      reps: widget.historyDraftId == null
                                          ? 10
                                          : 0,
                                      loadKg: null,
                                    );
                              _editDraft(() {
                                _entries[i].sets.add(
                                  _EditableSet(
                                    reps: last.reps,
                                    loadKg: last.loadKg,
                                    needsLoadReview: last.needsLoadReview,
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
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border(top: BorderSide(color: colors.hairline)),
          ),
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(16, 10, 16, 14),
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
                      : () =>
                            Navigator.of(context)
                                .pop(const CoachDraftReviewResult.discarded()),
                  child: const Text('Discard'),
                ),
                FilledButton.icon(
                  key: const Key('coach-draft-approve'),
                  onPressed: _saving ? null : _approve,
                  style: FilledButton.styleFrom(
                    backgroundColor: actionFill,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: actionFill.withValues(alpha: .14),
                    disabledForegroundColor: colors.muted,
                    minimumSize: const Size(0, 52),
                  ),
                  icon: _saving
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colors.accent,
                          ),
                        )
                      : const Icon(Icons.check_rounded, size: 18),
                  label: Text(_saving ? 'Saving...' : 'Approve & Save'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DraftExerciseCard extends StatelessWidget {
  const _DraftExerciseCard({
    required this.entry,
    required this.disabled,
    required this.onChangeExercise,
    required this.onRemoveExercise,
    required this.onTapSet,
    required this.onRemoveSet,
    required this.onAddSet,
    required this.imperial,
  });

  final _EditableExercise entry;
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
                        color: colors.accent,
                        letterSpacing: .6,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        [
                          entry.sets[i].reps == 0
                              ? 'Reps needed'
                              : '${entry.sets[i].reps} reps',
                          entry.sets[i].needsLoadReview
                              ? 'Load needs review'
                              : formatSetLoad(
                                  entry.sets[i].loadKg,
                                  imperial: imperial,
                                ),
                        ].join(' · '),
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
