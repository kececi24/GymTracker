import '../../domain/live_workout.dart';

const defaultRestSeconds =
    12; // GymVia's short rest when no program prescribes one.

enum RestPhase { ready, active, paused, done }

/// Ephemeral, per-draft UI state. The deadline, not Rive's demo timeline or a
/// count of rendered frames, owns the countdown (including after backgrounding).
class WorkoutRest {
  WorkoutRest(this._now);
  final DateTime Function() _now;
  DateTime? _deadline;
  int _pausedMs = 0;
  int totalSeconds = defaultRestSeconds;
  int restartSignal = 0;
  int extendSignal = 0;
  RestPhase _phase = RestPhase.ready;

  int get _remainingMs =>
      _deadline?.difference(_now()).inMilliseconds ?? _pausedMs;
  int get secondsRemaining => switch (_phase) {
    RestPhase.ready => totalSeconds,
    RestPhase.done => 0,
    _ => ((_remainingMs + 999) ~/ 1000).clamp(0, totalSeconds),
  };
  RestPhase get phase => _phase == RestPhase.active && secondsRemaining == 0
      ? RestPhase.done
      : _phase;
  bool get getReady => phase == RestPhase.active && secondsRemaining <= 5;

  void start(int seconds) {
    totalSeconds = seconds;
    restartSignal++;
    _deadline = _now().add(Duration(seconds: seconds));
    _phase = seconds > 0 ? RestPhase.active : RestPhase.done;
  }

  void pause() {
    if (phase != RestPhase.active) return;
    _pausedMs = _remainingMs.clamp(0, totalSeconds * 1000);
    _deadline = null;
    _phase = RestPhase.paused;
  }

  void resume() {
    if (phase != RestPhase.paused) return;
    _deadline = _now().add(Duration(milliseconds: _pausedMs));
    _phase = RestPhase.active;
  }

  void extend() {
    final current = phase;
    if (current != RestPhase.active && current != RestPhase.paused) return;
    extendSignal++;
    totalSeconds += defaultRestSeconds;
    if (current == RestPhase.active) {
      _deadline = _deadline!.add(const Duration(seconds: defaultRestSeconds));
    } else {
      _pausedMs += defaultRestSeconds * 1000;
    }
  }

  void skip() {
    _deadline = null;
    _pausedMs = 0;
    _phase = RestPhase.done;
  }
}

typedef WorkoutTotals = ({int planned, int sets, double volumeKg, int prs});

/// History is scoped by the existing workout repository. Never infer a PR from
/// a fixed kg threshold, the first ever load, a tie, or missing history.
class WorkoutFeedback {
  WorkoutFeedback({DateTime Function()? now})
    : rest = WorkoutRest(now ?? DateTime.now);
  final WorkoutRest rest;
  final Map<String, double> _historyBest = {};
  final Map<String, double> _celebrated = {};
  final Map<LiveWorkoutExercise, int> prescribedRest = {};
  int flexSignal = 0;
  int heavyPrSignal = 0;
  bool lastWasPr = false;
  bool hasRecordBaseline = false;
  bool pausedWithWorkout = false;

  void useHistory(List<Map<String, dynamic>>? history, {String? editingId}) {
    _historyBest.clear();
    hasRecordBaseline = history != null;
    if (history == null) {
      lastWasPr = false;
      return;
    }
    for (final workout in history) {
      if (editingId != null && workout['id'] == editingId) continue;
      for (final entry in (workout['sets'] as List? ?? const [])) {
        if (entry is! Map) continue;
        final id = entry['exerciseId'];
        final load = entry['loadKg'];
        if (id is String &&
            load is num &&
            load.isFinite &&
            load > 0 &&
            load > (_historyBest[id] ?? 0)) {
          _historyBest[id] = load.toDouble();
        }
      }
    }
  }

  WorkoutTotals totals(List<LiveWorkoutExercise> exercises) {
    var planned = 0, sets = 0;
    var volumeKg = 0.0;
    final records = <String>{};
    for (final exercise in exercises) {
      planned += exercise.sets.length;
      for (final set in exercise.sets.where((s) => s.completed)) {
        sets++;
        final load = set.weight ?? 0;
        volumeKg += load * set.reps;
        final best = _historyBest[exercise.id];
        if (best != null && load > best) records.add(exercise.id);
      }
    }
    return (
      planned: planned,
      sets: sets,
      volumeKg: volumeKg,
      prs: records.length,
    );
  }

  void complete(
    List<LiveWorkoutExercise> exercises,
    LiveWorkoutExercise exercise,
    LiveWorkoutSet set,
  ) {
    flexSignal++;
    final load = set.weight ?? 0;
    final history = _historyBest[exercise.id];
    var best = _celebrated[exercise.id] ?? 0;
    for (final peer
        in exercises.where((e) => e.id == exercise.id).expand((e) => e.sets)) {
      if (!identical(peer, set) &&
          peer.completed &&
          (peer.weight ?? 0) > best) {
        best = peer.weight!;
      }
    }
    lastWasPr = history != null && load > history && load > best;
    if (lastWasPr) {
      _celebrated[exercise.id] = load;
      heavyPrSignal++;
    }
    pausedWithWorkout = false;
    rest.start(prescribedRest[exercise] ?? defaultRestSeconds);
  }
}

int workoutMilestones(WorkoutTotals t) => t.planned == 0
    ? 0
    : [33, 66, 100].where((pct) => t.sets * 100 >= pct * t.planned).length;
