import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/local_workout_repository.dart';
import '../application/coach_models.dart';

typedef CoachProgramDraft = ({
  String id,
  String? conversationId,
  Map<String, dynamic> proposal,
});

final coachProgramDraftStoreProvider = Provider<CoachProgramDraftStore>(
  (ref) => CoachProgramDraftStore(ref.watch(localWorkoutRepositoryProvider)),
);

class CoachProgramDraftStore {
  CoachProgramDraftStore(this._local);

  final LocalWorkoutRepository _local;
  Future<void> _pendingWrite = Future.value();

  Future<List<CoachProgramDraft>> read(String owner) async {
    await _pendingWrite;
    final payload = await _readPayload(owner);
    return [
      for (final entry in (payload['programs'] as List? ?? []).cast<Map>())
        (
          id: entry['id'] as String,
          conversationId: entry['conversationId'] as String?,
          proposal: entry['proposal'] as Map<String, dynamic>,
        ),
    ];
  }

  Future<List<CoachProgramReceipt>> readReceipts(String owner) async {
    await _pendingWrite;
    final payload = await _readPayload(owner);
    return [
      for (final receipt in (payload['receipts'] as List? ?? []).cast<Map>())
        (
          id: receipt['id'] as String,
          name: receipt['name'] as String,
          exercises: (receipt['exercises'] as List).cast<String>(),
          savedAt: DateTime.parse(receipt['savedAt'] as String),
        ),
    ];
  }

  Future<Map<String, dynamic>> _readPayload(String owner) async =>
      (await _local.draftFor(
        owner,
        LocalWorkoutRepository.coachProgramDraftId,
      ))?.payload ??
      {};

  Future<void> write(
    String owner,
    List<CoachProgramDraft> drafts, {
    CoachProgramReceipt? saved,
  }) {
    const id = LocalWorkoutRepository.coachProgramDraftId;
    final write = _pendingWrite.then((_) async {
      final payload = await _readPayload(owner);
      final receipts = (payload['receipts'] as List? ?? const [])
          .cast<Map>()
          .toList();
      if (saved != null && !receipts.any((entry) => entry['id'] == saved.id)) {
        receipts.add({
          'id': saved.id,
          'name': saved.name,
          'exercises': saved.exercises,
          'savedAt': saved.savedAt.toUtc().toIso8601String(),
        });
      }
      if (drafts.isEmpty && receipts.isEmpty) {
        await _local.deleteDraft(ownerUid: owner, draftId: id);
      } else {
        await _local.saveDraft(
          ownerUid: owner,
          draftId: id,
          payload: {
            'programs': [
              for (final draft in drafts)
                {
                  'id': draft.id,
                  'conversationId': ?draft.conversationId,
                  'proposal': draft.proposal,
                },
            ],
            'receipts': receipts,
          },
        );
      }
    });
    _pendingWrite = write.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return write;
  }
}
