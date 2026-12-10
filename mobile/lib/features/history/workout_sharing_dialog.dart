import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_controller.dart';
import '../profile/friend_sharing_repository.dart';

class WorkoutSharingDialog extends ConsumerStatefulWidget {
  const WorkoutSharingDialog({required this.workoutId, super.key});

  final String workoutId;

  @override
  ConsumerState<WorkoutSharingDialog> createState() =>
      _WorkoutSharingDialogState();
}

class _WorkoutSharingDialogState extends ConsumerState<WorkoutSharingDialog> {
  WorkoutSharing? _sharing;
  List<FriendConnection> _friends = const [];
  String? _recipient;
  String? _error;
  bool _loading = true;
  bool _saving = false;
  late final String? _ownerUid;

  FriendSharingRepository get _repository =>
      ref.read(friendSharingRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _ownerUid = ref.read(authControllerProvider).uid;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final (sharing, connections) = await (
        _repository.workoutSharing(widget.workoutId),
        _repository.friends(),
      ).wait;
      if (!mounted) return;
      setState(() {
        _sharing = sharing;
        _friends = connections
            .where((x) => x.status == FriendStatus.friend)
            .toList();
        _recipient = null;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _sharing = null;
          _error = friendSharingError(
            error,
            'Could not load sharing settings.',
          );
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save(Future<void> Function() action) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await action();
      if (mounted) await _load();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = friendSharingError(
            error,
            'Could not update this share. Try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _revoke(WorkoutShareRecipient share) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Revoke access for ${share.displayName}?'),
        content: const Text(
          'This friend will lose access to the workout summary.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Revoke access'),
          ),
        ],
      ),
    );
    if (confirmed == true &&
        mounted &&
        ref.read(authControllerProvider).uid == _ownerUid) {
      await _save(() => _repository.revokeShare(widget.workoutId, share.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(authControllerProvider.select((state) => state.uid));
    if (uid != _ownerUid) {
      return AlertDialog(
        content: const Text('This session has ended.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      );
    }
    final sharing = _sharing;
    final recipient = _recipient;
    final available = !_loading && !_saving;
    final candidates = _friends
        .where(
          (friend) =>
              !(sharing?.shares.any(
                    (share) => share.recipientUid == friend.userUid,
                  ) ??
                  false),
        )
        .toList();
    return AlertDialog(
      title: const Text('Share workout summary'),
      scrollable: true,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!available) const LinearProgressIndicator(),
          if (_error case final error?) Text(error),
          if (sharing == null && available)
            TextButton(onPressed: _load, child: const Text('Retry')),
          if (sharing != null && !_loading) ...[
            if (!sharing.enabled)
              const Text(
                'Private workout sharing is off. Turn it on in Profile > Privacy Settings. Existing shares are paused and can still be revoked.',
              )
            else if (_friends.isEmpty)
              const Text('Add a friend from Profile > Friends & Sharing first.')
            else if (candidates.isEmpty)
              const Text('Already shared with all of your friends.')
            else
              DropdownButtonFormField<String>(
                initialValue: _recipient,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Choose a friend'),
                items: [
                  for (final friend in candidates)
                    DropdownMenuItem(
                      value: friend.userUid,
                      child: Text(
                        _friendLabel(friend),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: available
                    ? (value) => setState(() => _recipient = value)
                    : null,
              ),
            const SizedBox(height: 16),
            const Text('People with a share'),
            if (sharing.shares.isEmpty)
              const Text('You haven’t shared this workout.'),
            for (final share in sharing.shares)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(share.displayName),
                trailing: IconButton(
                  tooltip: 'Revoke access for ${share.displayName}',
                  onPressed: available ? () => _revoke(share) : null,
                  icon: const Icon(Icons.link_off),
                ),
              ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
        FilledButton(
          onPressed: available && sharing?.enabled == true && recipient != null
              ? () => _save(
                  () => _repository.shareWorkout(widget.workoutId, recipient),
                )
              : null,
          child: const Text('Share summary'),
        ),
      ],
    );
  }

  String _friendLabel(FriendConnection friend) =>
      _friends.where((x) => x.displayName == friend.displayName).length > 1
      ? '${friend.displayName} (${friend.userUid})'
      : friend.displayName;
}
