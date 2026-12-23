import '../../../core/storage/local_workout_repository.dart';
import '../domain/live_workout.dart';
import 'workout_repository.dart';

class LocalWorkoutSessionRepository implements WorkoutSessionRepository {
  const LocalWorkoutSessionRepository(this._repository);

  final WorkoutRepository _repository;

  @override
  Future<WorkoutDraft?> latestDraft() async {
    final draft = (await _repository.drafts())
        .where(
          (draft) =>
              draft.draftId != LocalWorkoutRepository.coachLoggingDraftId &&
              draft.draftId != LocalWorkoutRepository.coachProgramDraftId &&
              !draft.draftId.startsWith(
                LocalWorkoutRepository.coachHistoryImportPrefix,
              ),
        )
        .firstOrNull;
    if (draft == null) return null;
    final data = draft.payload;
    return WorkoutDraft(
      id: draft.draftId,
      workoutId: draft.workoutId,
      name: data['name'] as String? ?? 'Workout',
      versionId: data['versionId'] as String?,
      scheduledSessionId: data['scheduledSessionId'] as String?,
      plannedMinutes: data['plannedMinutes'] as int? ?? 60,
      elapsedSeconds: data['elapsedSeconds'] as int? ?? 0,
      runStartedAt: DateTime.tryParse(data['runStartedAt'] as String? ?? ''),
      exercises: [
        for (final exercise in (data['exercises'] as List? ?? []).cast<Map>())
          LiveWorkoutExercise(
            exercise['id'] as String,
            exercise['name'] as String,
            exercise['muscles'] as String,
            [
              for (final set in (exercise['sets'] as List).cast<Map>())
                LiveWorkoutSet(
                  (set['weight'] as num?)?.toDouble(),
                  set['reps'] as int,
                  completed: set['completed'] as bool,
                ),
            ],
          ),
      ],
    );
  }

  @override
  Future<void> saveDraft(WorkoutDraft draft) =>
      _repository.saveDraft(draft.id, {
        'name': draft.name,
        'versionId': draft.versionId,
        'scheduledSessionId': draft.scheduledSessionId,
        'plannedMinutes': draft.plannedMinutes,
        'elapsedSeconds': draft.elapsedSeconds,
        'runStartedAt': draft.runStartedAt?.toUtc().toIso8601String(),
        'exercises': [
          for (final exercise in draft.exercises)
            {
              'id': exercise.id,
              'name': exercise.name,
              'muscles': exercise.muscles,
              'sets': [
                for (final set in exercise.sets)
                  {
                    'weight': set.weight,
                    'reps': set.reps,
                    'completed': set.completed,
                  },
              ],
            },
        ],
      }, workoutId: draft.workoutId);

  @override
  Future<void> deleteDraft(String id) => _repository.deleteDraft(id);

  @override
  Future<void> finish({
    required WorkoutDraft draft,
    required DateTime performedAt,
  }) => _repository.finish(
    draftId: draft.id,
    workoutId: draft.workoutId,
    body: {
      'performedAtUtc': performedAt.toUtc().toIso8601String(),
      'programVersionId': draft.versionId,
      'scheduledSessionId': draft.scheduledSessionId,
      'sets': [
        for (final exercise in draft.exercises)
          for (final set in exercise.sets)
            if (set.completed)
              {
                'exerciseId': exercise.id,
                'repetitions': set.reps,
                'loadKg': set.weight,
              },
      ],
    },
  );

  @override
  Future<bool> hasPendingWrites() async =>
      (await _repository.pending()).isNotEmpty;

  @override
  Future<void> sync() => _repository.sync();
}
