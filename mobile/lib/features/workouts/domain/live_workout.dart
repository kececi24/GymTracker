import 'training_programs.dart';

class LiveWorkoutSet {
  LiveWorkoutSet(this.weight, this.reps, {this.completed = false});

  double? weight;
  int reps;
  bool completed;
}

class LiveWorkoutExercise {
  LiveWorkoutExercise(this.id, this.name, this.muscles, this.sets);

  final String id;
  final String name;
  final String muscles;
  final List<LiveWorkoutSet> sets;

  LiveWorkoutSet? get lastIncompleteSet =>
      sets.where((set) => !set.completed).lastOrNull;
}

class WorkoutDraft {
  const WorkoutDraft({
    required this.id,
    this.workoutId,
    required this.name,
    this.versionId,
    this.scheduledSessionId,
    required this.plannedMinutes,
    required this.elapsedSeconds,
    this.runStartedAt,
    required this.exercises,
  });

  final String id;
  final String? workoutId;
  final String name;
  final String? versionId;
  final String? scheduledSessionId;
  final int plannedMinutes;
  final int elapsedSeconds;
  final DateTime? runStartedAt;
  final List<LiveWorkoutExercise> exercises;

  int restoredElapsedSeconds(DateTime now) {
    final startedAt = runStartedAt;
    if (startedAt == null) return elapsedSeconds;
    final runningSeconds = now.toUtc().difference(startedAt.toUtc()).inSeconds;
    return elapsedSeconds + runningSeconds.clamp(0, 86400);
  }
}

abstract interface class WorkoutSessionRepository {
  Future<WorkoutDraft?> latestDraft();
  Future<void> saveDraft(WorkoutDraft draft);
  Future<void> deleteDraft(String id);
  Future<void> finish({
    required WorkoutDraft draft,
    required DateTime performedAt,
  });
  Future<bool> hasPendingWrites();
  Future<void> sync();
}

List<LiveWorkoutExercise> exercisesFromProgram(TrainingProgram program) => [
  for (var i = 0; i < program.moves.length; i++)
    LiveWorkoutExercise(
      program.exerciseIds[i],
      program.moves[i],
      'Program exercise',
      List.generate(
        program.targetSets[i],
        (_) => LiveWorkoutSet(program.targetLoads[i], program.targetReps[i]),
      ),
    ),
];

(int, int)? firstIncompleteSet(List<LiveWorkoutExercise> exercises) {
  for (var i = 0; i < exercises.length; i++) {
    for (var j = 0; j < exercises[i].sets.length; j++) {
      if (!exercises[i].sets[j].completed) return (i, j);
    }
  }
  return null;
}
