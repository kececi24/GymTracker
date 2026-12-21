import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/local_workout_repository.dart';

typedef CoachProgramDraft = ({String id, Map<String, dynamic> proposal});

final coachProgramDraftStoreProvider = Provider<CoachProgramDraftStore>(
  (ref) => CoachProgramDraftStore(ref.watch(localWorkoutRepositoryProvider)),
);

class CoachProgramDraftStore {
  CoachProgramDraftStore(this._local);

  final LocalWorkoutRepository _local;
  Future<void> _pendingWrite = Future.value();

  Future<List<CoachProgramDraft>> read(String owner) async {
    await _pendingWrite;
    final draft = await _local.draftFor(
      owner,
      LocalWorkoutRepository.coachProgramDraftId,
    );
    return [
      for (final entry
          in (draft?.payload['programs'] as List? ?? []).cast<Map>())
        (
          id: entry['id'] as String,
          proposal: entry['proposal'] as Map<String, dynamic>,
        ),
    ];
  }

  Future<void> write(String owner, List<CoachProgramDraft> drafts) {
    const id = LocalWorkoutRepository.coachProgramDraftId;
    final write = _pendingWrite.then(
      (_) => drafts.isEmpty
          ? _local.deleteDraft(ownerUid: owner, draftId: id)
          : _local.saveDraft(
              ownerUid: owner,
              draftId: id,
              payload: {
                'programs': [
                  for (final draft in drafts)
                    {'id': draft.id, 'proposal': draft.proposal},
                ],
              },
            ),
    );
    _pendingWrite = write.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return write;
  }
}
