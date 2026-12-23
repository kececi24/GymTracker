import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/local_workout_repository.dart';
import '../application/coach_models.dart';

final coachLoggingDraftStoreProvider = Provider<CoachLoggingDraftStore>(
  (ref) => CoachLoggingDraftStore(ref.watch(localWorkoutRepositoryProvider)),
);

class CoachLoggingSession {
  const CoachLoggingSession({
    required this.note,
    required this.requestedDate,
    required this.operationId,
    required this.draft,
    this.reviewEdits,
  });

  final String note;
  final String requestedDate;
  final String operationId;
  final CoachLoggingDraft draft;
  final Map<String, dynamic>? reviewEdits;

  CoachLoggingSession copyWith({
    CoachLoggingDraft? draft,
    Map<String, dynamic>? reviewEdits,
  }) => CoachLoggingSession(
    note: note,
    requestedDate: requestedDate,
    operationId: operationId,
    draft: draft ?? this.draft,
    reviewEdits: reviewEdits ?? this.reviewEdits,
  );

  factory CoachLoggingSession.fromJson(Map<String, dynamic> json) =>
      CoachLoggingSession(
        note: json['note'] as String,
        requestedDate: json['requestedDate'] as String,
        operationId: json['operationId'] as String,
        draft: CoachLoggingDraft.fromJson(
          json['draft'] as Map<String, dynamic>,
        ),
        reviewEdits: json['reviewEdits'] as Map<String, dynamic>?,
      );

  Map<String, dynamic> toJson() => {
    'note': note,
    'requestedDate': requestedDate,
    'operationId': operationId,
    'draft': draft.toJson(),
    'reviewEdits': reviewEdits,
  };
}

class CoachLoggingDraftStore {
  CoachLoggingDraftStore(this._local);

  final LocalWorkoutRepository _local;
  Future<void> _pendingWrite = Future.value();

  Future<List<CoachWorkoutReceipt>> readReceipts(String ownerUid) async =>
      (await _local.coachWorkoutReceipts(ownerUid))
          .map(CoachWorkoutReceipt.fromJson)
          .toList();

  Future<CoachLoggingSession?> read(String ownerUid) async {
    await _pendingWrite;
    final draft = await _local.draftFor(
      ownerUid,
      LocalWorkoutRepository.coachLoggingDraftId,
    );
    return draft == null ? null : CoachLoggingSession.fromJson(draft.payload);
  }

  Future<void> write(String ownerUid, CoachLoggingSession session) =>
      _queueWrite(
        () => _local.saveDraft(
          ownerUid: ownerUid,
          draftId: LocalWorkoutRepository.coachLoggingDraftId,
          payload: session.toJson(),
        ),
      );

  Future<void> remove(String ownerUid) => _queueWrite(
    () => _local.deleteDraft(
      ownerUid: ownerUid,
      draftId: LocalWorkoutRepository.coachLoggingDraftId,
    ),
  );

  Future<void> _queueWrite(Future<void> Function() action) {
    final write = _pendingWrite.then((_) => action());
    _pendingWrite = write.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return write;
  }
}
