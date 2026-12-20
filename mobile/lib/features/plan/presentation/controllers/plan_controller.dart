import 'package:flutter/foundation.dart';

import '../../../workouts/domain/training_programs.dart';
import '../../domain/plan_models.dart';
import '../../domain/plan_repository.dart';

enum PlanSaveResult {
  saved,
  reminderRegistered,
  reminderUnavailable,
  reminderRegistrationFailed,
  saveFailed,
}

class PlanController extends ChangeNotifier {
  PlanController(this._repository, this._loadPreferences, DateTime initialDate)
    : _selectedDate = _dateOnly(initialDate);

  final PlanRepository _repository;
  final Future<PlanPreferences> Function() _loadPreferences;

  DateTime _selectedDate;
  DateTime get selectedDate => _selectedDate;

  Map<DateTime, List<ScheduledSession>> _sessionsByDate = const {};
  List<ScheduledSession> sessionsOn(DateTime date) =>
      _sessionsByDate[_dateOnly(date)] ?? const [];
  int plannedCountOn(DateTime date) =>
      sessionsOn(date).where((session) => !session.isCancelled).length;

  List<PlanProgramChoice> _programs = const [];
  List<PlanProgramChoice> get programs => _programs;

  Map<String, TrainingProgram> _versions = const {};
  TrainingProgram? previewFor(ScheduledSession session) =>
      _versions[session.programVersionId];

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
    if (_disposed || selected == _selectedDate) return;
    _selectedDate = selected;
    notifyListeners();
  }

  Future<bool> refresh({DateTime? date}) async {
    if (_disposed) return false;
    if (date != null) _selectedDate = _dateOnly(date);
    final month = DateTime(_selectedDate.year, _selectedDate.month);
    final generation = ++_refreshGeneration;
    _loading = true;
    _loadFailed = false;
    notifyListeners();

    try {
      final (sessions, programs) = await (
        _repository.sessions(
          month.subtract(const Duration(days: 7)),
          DateTime(month.year, month.month + 2),
        ),
        _repository.programs(),
      ).wait;
      if (!_isCurrent(generation)) return false;
      final preferences = await _loadPreferences();

      final versions = <String, TrainingProgram>{};
      final versionIds = sessions
          .map((session) => session.programVersionId)
          .whereType<String>()
          .toSet();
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
      _sessionsByDate = byDate.map(
        (date, sessions) => MapEntry(date, List.unmodifiable(sessions)),
      );
      _programs = List.unmodifiable(programs);
      _versions = versions;
      _preferences = preferences;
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

  Future<PlanSaveResult?> save(ScheduleInput input, {String? sessionId}) async {
    if (_disposed || _mutating) return null;
    _mutating = true;
    try {
      if (sessionId == null) {
        await _repository.create(
          input.localStart,
          input.versionId,
          input.reminderMinutes,
        );
      } else {
        await _repository.move(
          sessionId,
          input.localStart,
          input.versionId,
          input.reminderMinutes,
        );
      }
      if (_disposed) return null;
      final result = await _registerReminder(input.reminderMinutes);
      await refresh(date: input.localStart);
      return result;
    } catch (_) {
      return PlanSaveResult.saveFailed;
    } finally {
      _mutating = false;
    }
  }

  Future<PlanSaveResult> _registerReminder(int minutes) async {
    if (minutes <= 0) return PlanSaveResult.saved;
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
      DateTime(date.year, date.month, date.day);

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
