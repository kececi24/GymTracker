import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/local_workout_repository.dart';
import '../application/coach_models.dart';
import 'coach_logging_draft_store.dart';

final coachHistoryImportStoreProvider = Provider<CoachHistoryImportStore>(
  (ref) => CoachHistoryImportStore(ref.watch(localWorkoutRepositoryProvider)),
);

class CoachHistoryWorkout {
  const CoachHistoryWorkout(this.name, this.session);

  factory CoachHistoryWorkout.fromDraft(String name, CoachLoggingDraft draft) =>
      CoachHistoryWorkout(
        name,
        CoachLoggingSession(
          note: draft.originalText,
          requestedDate: draft.proposedWorkoutDate!,
          operationId: LocalWorkoutRepository.newOperationId(),
          draft: draft,
        ),
      );

  factory CoachHistoryWorkout.fromJson(Map<String, dynamic> json) =>
      CoachHistoryWorkout(
        json['name'] as String,
        CoachLoggingSession.fromJson(json['session'] as Map<String, dynamic>),
      );

  final String name;
  final CoachLoggingSession session;

  String get draftId =>
      '${LocalWorkoutRepository.coachHistoryImportPrefix}${session.operationId}';

  String get date =>
      session.reviewEdits?['workoutDate'] as String? ?? session.requestedDate;

  Map<String, dynamic> toJson() => {'name': name, 'session': session.toJson()};
}

class CoachHistoryImportStore {
  CoachHistoryImportStore(this._local);

  final LocalWorkoutRepository _local;
  Future<void> _pendingWrite = Future.value();

  Future<List<CoachHistoryWorkout>> read(String owner) async {
    await _pendingWrite;
    final drafts = await _local.draftsFor(owner);
    return drafts
        .where(
          (row) => row.draftId.startsWith(
            LocalWorkoutRepository.coachHistoryImportPrefix,
          ),
        )
        .map((row) => CoachHistoryWorkout.fromJson(row.payload))
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  Future<void> add(String owner, List<CoachHistoryWorkout> workouts) =>
      _queueWrite(
        () => _local.saveDraftBatch(owner, {
          for (final workout in workouts) workout.draftId: workout.toJson(),
        }),
      );

  Future<void> remove(String owner, String draftId) =>
      _queueWrite(() => _local.deleteDraft(ownerUid: owner, draftId: draftId));

  Future<void> _queueWrite(Future<void> Function() action) {
    final write = _pendingWrite.then((_) => action());
    _pendingWrite = write.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return write;
  }
}
