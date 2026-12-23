import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../workouts/domain/training_programs.dart';
import '../../domain/plan_models.dart';
import '../../domain/plan_repository.dart';

enum PlanSaveResult {
  saved,
  reminderRegistered,
  reminderUnavailable,
  reminderRegistrationFailed,
}

typedef PlanSaveOutcome = ({PlanSaveResult result, DateTime localStart});

class PlanController extends ChangeNotifier {
  PlanController(
    this._repository,
    this._loadPreferences,
    DateTime initialDate, {
    DateTime Function(String)? localNow,
  }) : _localNow = localNow ?? ((_) => initialDate),
       _selectedDate = _dateOnly(initialDate);

  final PlanRepository _repository;
  final Future<PlanPreferences> Function() _loadPreferences;
  final DateTime Function(String) _localNow;
  bool _followingToday = true;

  DateTime _selectedDate;
  DateTime get selectedDate => _selectedDate;
  String? _displayTimezone;
  String get timezone => _displayTimezone ?? _preferences.timezone;
  DateTime get localNow => _localNow(timezone);
  DateTime get today => _dateOnly(localNow);

  Map<DateTime, List<ScheduledSession>> _sessionsByDate = const {};
  Map<DateTime, List<PlanWorkout>> _workoutsByDate = const {};
  List<ScheduledSession> sessionsOn(DateTime date) =>
      _sessionsByDate[_dateOnly(date)] ?? const [];
  List<PlanWorkout> workoutsOn(DateTime date) =>
      _workoutsByDate[_dateOnly(date)] ?? const [];
  int trainingCountOn(DateTime date) =>
      sessionsOn(date).where((session) => !session.isCancelled).length +
      workoutsOn(date).length;

  List<PlanProgramChoice> _programs = const [];
  List<PlanProgramChoice> get programs => _programs;

  Map<String, TrainingProgram> _versions = const {};
  TrainingProgram? previewFor(ScheduledSession session) =>
      _versions[session.programVersionId];
  String workoutName(PlanWorkout workout) =>
      _versions[workout.programVersionId]?.name ?? 'Workout';

  PlanPreferences _preferences = const PlanPreferences();
  PlanPreferences get preferences => _preferences;

  bool _loading = true;
  bool get loading => _loading;

  bool _loadFailed = false;
  bool get loadFailed => _loadFailed;

  int _refreshGeneration = 0;
  bool _mutating = false;
  bool _disposed = false;

  void selectDate(DateTime date) {
    final selected = _dateOnly(date);
    if (_disposed) return;
    _followingToday = false;
    if (selected == _selectedDate) return;
    if (selected.year != _selectedDate.year ||
        selected.month != _selectedDate.month) {
      unawaited(refresh(date: selected));
      return;
    }
    _selectedDate = selected;
    notifyListeners();
  }

  Future<bool> refresh({DateTime? date, bool goToToday = false}) async {
    if (_disposed) return false;
    if (date != null) {
      _selectedDate = _dateOnly(date);
      _followingToday = false;
    } else if (goToToday) {
      _followingToday = true;
    }
    final generation = ++_refreshGeneration;
    _loading = true;
    _loadFailed = false;
    notifyListeners();

    try {
      final preferences = await _loadPreferences();
      if (!_isCurrent(generation)) return false;
      if (_followingToday) {
        _selectedDate = _dateOnly(_localNow(preferences.timezone));
      }
      final month = DateTime.utc(_selectedDate.year, _selectedDate.month);
      final (calendar, programs) = await (
        _repository.calendar(
          month.subtract(const Duration(days: 7)),
          DateTime.utc(month.year, month.month + 2),
        ),
        _repository.programs(),
      ).wait;
      if (!_isCurrent(generation)) return false;
      final sessions = calendar.sessions;

      final versions = <String, TrainingProgram>{};
      final versionIds = {
        ...sessions
            .map((session) => session.programVersionId)
            .whereType<String>(),
        ...calendar.workouts
            .map((workout) => workout.programVersionId)
            .whereType<String>(),
      };
      for (final id in versionIds) {
        if (!_isCurrent(generation)) return false;
        try {
          versions[id] = await _repository.version(id);
        } catch (_) {
          // The calendar can still display the session without a preview.
        }
      }
      if (!_isCurrent(generation)) return false;

      final byDate = <DateTime, List<ScheduledSession>>{};
      for (final session in sessions) {
        (byDate[_dateOnly(session.localStart)] ??= []).add(session);
      }
      final workoutsByDate = <DateTime, List<PlanWorkout>>{};
      for (final workout in calendar.workouts) {
        final date = _dateOnly(workout.localPerformedAt);
        if (byDate[date]?.any(
              (session) => session.completedWorkoutId == workout.id,
            ) ??
            false) {
          continue;
        }
        (workoutsByDate[date] ??= []).add(workout);
      }
      _sessionsByDate = byDate.map(
        (date, sessions) => MapEntry(date, List.unmodifiable(sessions)),
      );
      _workoutsByDate = workoutsByDate.map(
        (date, workouts) => MapEntry(date, List.unmodifiable(workouts)),
      );
      _programs = List.unmodifiable(programs);
      _versions = versions;
      _preferences = preferences;
      _displayTimezone = calendar.timezone;
      return true;
    } catch (_) {
      if (_isCurrent(generation)) _loadFailed = true;
      return false;
    } finally {
      if (_isCurrent(generation)) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<PlanSaveOutcome?> save(
    ScheduleInput input, {
    String? sessionId,
  }) async {
    if (_disposed || _mutating) return null;
    _mutating = true;
    try {
      final localStart = sessionId == null
          ? await _repository.create(
              input.localStart,
              input.versionId,
              input.reminderMinutes,
            )
          : await _repository.move(
              sessionId,
              input.localStart,
              input.versionId,
              input.reminderMinutes,
            );
      if (_disposed) return null;
      final result = await _registerReminder(input.reminderMinutes);
      await refresh(date: localStart);
      return (result: result, localStart: localStart);
    } finally {
      _mutating = false;
    }
  }

  Future<PlanSaveResult> _registerReminder(int minutes) async {
    if (minutes <= 0 || !_preferences.remindersEnabled) {
      return PlanSaveResult.saved;
    }
    try {
      return await _repository.registerReminders()
          ? PlanSaveResult.reminderRegistered
          : PlanSaveResult.reminderUnavailable;
    } catch (_) {
      return PlanSaveResult.reminderRegistrationFailed;
    }
  }

  Future<bool?> cancel(ScheduledSession session) async {
    if (_disposed || _mutating) return null;
    _mutating = true;
    try {
      await _repository.cancel(session.id);
      await refresh();
      return true;
    } catch (_) {
      return false;
    } finally {
      _mutating = false;
    }
  }

  Future<TrainingProgram?> start(ScheduledSession session) async {
    final id = session.programVersionId;
    if (_disposed || id == null) return null;
    final program = await _repository.version(id);
    return _disposed ? null : program;
  }

  bool _isCurrent(int generation) =>
      !_disposed && generation == _refreshGeneration;

  static DateTime _dateOnly(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day);

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
