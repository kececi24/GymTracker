import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/live_workout.dart';
import '../../domain/training_programs.dart';
import '../../domain/workout_set_validation.dart';
import 'workout_feedback.dart';

enum WorkoutFinishResult { saved, invalidSet, noCompletedSets, ignored }

class WorkoutSessionController extends ChangeNotifier {
  WorkoutSessionController(this._repository, {DateTime Function()? now})
    : _now = now,
      feedback = WorkoutFeedback(now: now);
  final DateTime Function()? _now;
  WorkoutFeedback feedback;
  List<Map<String, dynamic>>? _history;

  void useHistory(List<Map<String, dynamic>>? history) {
    _history = history;
    feedback.useHistory(history, editingId: _editId);
  }

  void _clearFeedback() {
    feedback = WorkoutFeedback(now: _now)
      ..useHistory(_history, editingId: _editId);
  }

  /// Rest is a presentation preference of the program, not a new draft field.
  void applyRestPrescription(Iterable<TrainingProgram> programs) {
    if (_versionId == null) return;
    final found = programs.where((p) => p.versionId == _versionId).firstOrNull;
    if (found == null) return;
    for (final e in exercises) {
      // A restored draft can have removed or added moves. For repeated IDs
      // with ambiguous prescriptions do not guess which occurrence survived.
      final matches = found.exerciseIds.indexed
          .where((entry) => entry.$2 == e.id)
          .toList();
      if (matches.length == 1) {
        final seconds = found.restSeconds.elementAtOrNull(matches.single.$1);
        if (seconds != null && seconds >= 0) {
          feedback.prescribedRest.putIfAbsent(e, () => seconds);
        }
      }
    }
  }

  void toggleRest() {
    if (!running || saving || finished) return;
    if (feedback.rest.phase == RestPhase.paused) {
      feedback.rest.resume();
    } else if (feedback.rest.phase == RestPhase.active) {
      feedback.rest.pause();
    }
    _changed();
  }

  void extendRest() {
    if (!running || saving || finished) return;
    feedback.rest.extend();
    _changed();
  }

  void skipRest() {
    if (saving || finished) return;
    feedback.rest.skip();
    _changed();
  }

  final WorkoutSessionRepository _repository;
  final Stopwatch _stopwatch = Stopwatch();
  Timer? _ticker;
  int _elapsedBase = 0;
  int _runStartElapsed = 0;
  DateTime? _runStartedAt;
  Future<void> _saveChain = Future<void>.value();
  bool _disposed = false;
  bool changingDraft = false;
  String _draftId = _newDraftId();
  String? _versionId;
  String? _scheduledSessionId;
  String? _editId;

  String name = 'Workout';
  int plannedMinutes = 60;
  List<LiveWorkoutExercise> exercises = [];
  bool running = false;
  bool finished = false;
  bool saving = false;
  String? notice;

  static String _newDraftId() =>
      DateTime.now().microsecondsSinceEpoch.toString();

  bool get hasDraft => exercises.isNotEmpty && !finished;
  (int, int)? get activeSet => firstIncompleteSet(exercises);
  int get elapsedSeconds => _elapsedBase + _stopwatch.elapsed.inSeconds;

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  Future<bool> restore() async {
    final draft = await _repository.latestDraft();
    if (draft == null || _disposed) return false;
    _draftId = draft.id;
    _editId = draft.workoutId;
    name = draft.name;
    _versionId = draft.versionId;
    _scheduledSessionId = draft.scheduledSessionId;
    plannedMinutes = draft.plannedMinutes;
    _elapsedBase = draft.restoredElapsedSeconds(DateTime.now());
    exercises = draft.exercises;
    _clearFeedback();
    return true;
  }

  bool setRunning(bool value) {
    if (saving || changingDraft) return false;
    _setRunning(value);
    _changed();
    return true;
  }

  void _setRunning(bool value) {
    if (!value && feedback.rest.phase == RestPhase.active) {
      feedback.pausedWithWorkout = true;
      feedback.rest.pause();
    } else if (value && feedback.pausedWithWorkout) {
      feedback.pausedWithWorkout = false;
      feedback.rest.resume();
    }
    running = value;
    finished = false;
    if (value) {
      _runStartElapsed = elapsedSeconds;
      _runStartedAt = DateTime.now();
      _stopwatch.start();
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) => _changed());
    } else {
      _runStartedAt = null;
      _stopwatch.stop();
      _ticker?.cancel();
      _ticker = null;
    }
  }

  void _clearTimer() {
    _setRunning(false);
    _stopwatch.reset();
    _elapsedBase = 0;
  }

  WorkoutDraft _snapshot() => WorkoutDraft(
    id: _draftId,
    workoutId: _editId,
    name: name,
    versionId: _versionId,
    scheduledSessionId: _scheduledSessionId,
    plannedMinutes: plannedMinutes,
    elapsedSeconds: running ? _runStartElapsed : elapsedSeconds,
    runStartedAt: running ? _runStartedAt : null,
    exercises: [
      for (final exercise in exercises)
        LiveWorkoutExercise(exercise.id, exercise.name, exercise.muscles, [
          for (final set in exercise.sets)
            LiveWorkoutSet(set.weight, set.reps, completed: set.completed),
        ]),
    ],
  );

  Future<void> persist({bool removeEmptyDraft = false}) {
    final draft = _snapshot();
    _saveChain = _saveChain.then((_) async {
      if (_disposed) return;
      try {
        if (draft.exercises.isNotEmpty) {
          await _repository.saveDraft(draft);
        } else if (removeEmptyDraft) {
          await _repository.deleteDraft(draft.id);
        }
      } catch (_) {
        notice = 'Could not save local draft.';
        _changed();
      }
    });
    return _saveChain;
  }

  Future<bool> startProgram(
    TrainingProgram program, {
    String? scheduledSessionId,
    required bool replaceDraft,
  }) async {
    if (_disposed || saving || changingDraft || hasDraft && !replaceDraft) {
      return false;
    }
    final nextExercises = exercisesFromProgram(program);
    changingDraft = true;
    try {
      await _saveChain;
      if (_disposed) return false;
      if (hasDraft) await _repository.deleteDraft(_draftId);
      if (_disposed) return false;
      _clearTimer();
      name = program.name;
      plannedMinutes = program.minutes;
      _versionId = program.versionId;
      _scheduledSessionId = scheduledSessionId;
      _editId = null;
      _draftId = _newDraftId();
      exercises = nextExercises;
      _clearFeedback();
      for (final (i, exercise) in exercises.indexed) {
        final seconds = program.restSeconds.elementAtOrNull(i);
        if (seconds != null && seconds >= 0) {
          feedback.prescribedRest[exercise] = seconds;
        }
      }
      unawaited(persist());
      return true;
    } catch (_) {
      notice = 'Could not replace local draft. Retry.';
      _changed();
      return false;
    } finally {
      changingDraft = false;
    }
  }

  Future<void> reset() async {
    if (saving || changingDraft) return;
    changingDraft = true;
    try {
      await _saveChain;
      if (_disposed) return;
      await _repository.deleteDraft(_draftId);
      if (_disposed) return;
      _clearTimer();
      name = 'Workout';
      exercises = [];
      _versionId = null;
      _scheduledSessionId = null;
      _editId = null;
      _draftId = _newDraftId();
      _clearFeedback();
    } catch (_) {
      notice = 'Could not reset local draft. Retry.';
    } finally {
      changingDraft = false;
      _changed();
    }
  }

  void addExercise(LiveWorkoutExercise exercise) {
    if (saving || changingDraft) return;
    exercises.add(exercise);
    _persistChange();
  }

  void rename(String name) {
    if (saving || changingDraft) return;
    this.name = name;
    _persistChange();
  }

  void changeDuration(int minutes) {
    if (changingDraft) return;
    plannedMinutes = minutes;
    _persistChange();
  }

  void addSet(LiveWorkoutExercise exercise, LiveWorkoutSet set) {
    if (saving || changingDraft || !exercises.contains(exercise)) return;
    exercise.sets.add(set);
    if (set.completed) {
      if (!running) _setRunning(true);
      feedback.complete(exercises, exercise, set);
    }
    _persistChange();
  }

  void editSet(
    LiveWorkoutExercise exercise,
    LiveWorkoutSet previous,
    LiveWorkoutSet updated,
  ) {
    if (saving || changingDraft || !exercises.contains(exercise)) return;
    final index = exercise.sets.indexOf(previous);
    if (index < 0) return;
    exercise.sets[index] = updated;
    if (updated.completed && !running) _setRunning(true);
    if (!previous.completed && updated.completed) {
      feedback.complete(exercises, exercise, updated);
    } else {
      feedback.lastWasPr = false;
    }
    _persistChange();
  }

  void removeLastIncompleteSet(LiveWorkoutExercise exercise) {
    if (saving || finished || changingDraft || exercise.sets.length <= 1) {
      return;
    }
    final set = exercise.lastIncompleteSet;
    if (set == null) return;
    exercise.sets.remove(set);
    _persistChange();
  }

  void removeExercise(LiveWorkoutExercise exercise) {
    if (saving || finished || changingDraft) return;
    exercises.remove(exercise);
    _persistChange(removeEmptyDraft: true);
  }

  void _persistChange({bool removeEmptyDraft = false}) {
    _changed();
    unawaited(persist(removeEmptyDraft: removeEmptyDraft));
  }

  void logSet() {
    final active = activeSet;
    if (active == null || saving || changingDraft) return;
    final exercise = exercises[active.$1];
    final set = exercise.sets[active.$2];
    set.completed = true;
    if (!running) _setRunning(true);
    feedback.complete(exercises, exercise, set);
    _persistChange();
  }

  Future<WorkoutFinishResult> finish() async {
    if (saving || finished || changingDraft) return WorkoutFinishResult.ignored;
    final completed = exercises
        .expand((exercise) => exercise.sets)
        .where((set) => set.completed);
    if (completed.any((set) => !isValidWorkoutSet(set.reps, set.weight))) {
      return WorkoutFinishResult.invalidSet;
    }
    if (completed.isEmpty) return WorkoutFinishResult.noCompletedSets;
    _setRunning(false);
    saving = true;
    final draft = _snapshot();
    _changed();
    try {
      await persist();
      if (_disposed) return WorkoutFinishResult.ignored;
      await _repository.finish(draft: draft, performedAt: DateTime.now());
      final pending = await _repository.hasPendingWrites();
      finished = true;
      notice = pending ? 'Saved locally. Sync pending.' : 'Workout synced.';
      return pending ? WorkoutFinishResult.ignored : WorkoutFinishResult.saved;
    } catch (_) {
      notice = 'Could not save locally. Retry.';
      return WorkoutFinishResult.ignored;
    } finally {
      saving = false;
      _changed();
    }
  }

  Future<bool> hasPendingWrites() => _repository.hasPendingWrites();

  Future<void> sync() => _repository.sync();

  void markSynced() {
    if (notice == 'Saved locally. Sync pending.') {
      notice = 'Workout synced.';
      _changed();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    _stopwatch.stop();
    super.dispose();
  }
}
