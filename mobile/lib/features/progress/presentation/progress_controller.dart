import 'package:flutter/foundation.dart';

import '../../../core/storage/local_workout_repository.dart';
import '../../workouts/data/workout_repository.dart';
import '../domain/progress_models.dart';
import '../domain/progress_repository.dart';

class ProgressController extends ChangeNotifier {
  ProgressController(this._progress, this._workouts);

  final ProgressRepository _progress;
  final WorkoutRepository _workouts;

  ProgressData? _data;
  ProgressData? get data => _data;
  int _selectedWeeks = 8;
  int get selectedWeeks => _selectedWeeks;
  int? _loadedWeeks;
  int? get loadedWeeks => _loadedWeeks;
  bool _isLoading = true;
  bool get isLoading => _isLoading;
  String? _error;
  String? get error => _error;
  List<QueuedWorkoutOperation> _pendingWorkouts = [];
  List<QueuedWorkoutOperation> get pendingWorkouts => _pendingWorkouts;

  int _refreshGeneration = 0;
  int _pendingGeneration = 0;
  bool _disposed = false;

  Future<void> refresh({int? weeks}) async {
    final nextWeeks = weeks ?? _selectedWeeks;
    final generation = ++_refreshGeneration;
    _selectedWeeks = nextWeeks;
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      await _workouts.sync();
    } catch (_) {
      // Pending workouts and server progress can still be loaded.
    }
    if (!_isCurrent(generation)) return;
    await reloadPending();
    if (!_isCurrent(generation)) return;

    try {
      final data = await _progress.load(weeks: nextWeeks);
      if (!_isCurrent(generation)) return;
      _data = data;
      _loadedWeeks = nextWeeks;
    } catch (_) {
      if (!_isCurrent(generation)) return;
      _error = 'Could not load progress. Check your connection and try again.';
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<void> reloadPending() async {
    final generation = ++_pendingGeneration;
    try {
      final pending = await _workouts.pending();
      if (!_disposed && generation == _pendingGeneration) {
        _pendingWorkouts = pending;
        notifyListeners();
      }
    } catch (_) {
      // Keep the most recent queue snapshot when local storage is unavailable.
    }
  }

  Future<void> retryPending() async {
    try {
      await _workouts.sync(manual: true);
    } catch (_) {
      // Refresh will show the latest queue status.
    }
    if (!_disposed) await refresh();
  }

  bool _isCurrent(int generation) =>
      !_disposed && generation == _refreshGeneration;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
