import '../../workouts/data/workout_repository.dart';
import '../domain/progress_models.dart';
import 'progress_json.dart';

/// Uses the same local-first editing and sync path as workout logging.
class WorkoutHistoryEditor {
  const WorkoutHistoryEditor(this._workouts);

  final WorkoutRepository _workouts;

  Future<WorkoutHistory> load(String workoutId, WorkoutHistory fallback) async {
    final Map<String, dynamic> json;
    try {
      json = await _workouts.workout(workoutId);
    } catch (_) {
      return fallback;
    }
    return parseWorkoutHistory(json);
  }

  Future<void> save(
    String workoutId,
    WorkoutHistory workout,
    List<WorkoutHistorySet> sets,
  ) => _workouts.finish(
    draftId: 'history-edit-$workoutId',
    workoutId: workoutId,
    body: {
      'performedAtUtc': workout.performedAtUtc.toUtc().toIso8601String(),
      'programVersionId': workout.programVersionId,
      'sets': [
        for (final set in sets)
          {
            'exerciseId': set.exerciseId,
            'repetitions': set.repetitions,
            'loadKg': set.loadKg,
          },
      ],
    },
  );
}
