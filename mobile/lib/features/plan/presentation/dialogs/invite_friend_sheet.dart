import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../profile/domain/friend_sharing_models.dart';
import '../../domain/joint_workouts.dart';
import '../widgets/plan_styles.dart';

/// Lets an organizer pick a friend. Resolves to the invited friend's name.
Future<String?> showInviteFriendSheet(
  BuildContext context, {
  required Future<List<FriendConnection>> Function() loadFriends,
  required List<JointInvitation> invited,
  required Future<String?> Function(String friendUid) onInvite,
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: context.gym.background,
  builder: (_) => InviteFriendSheet(
    loadFriends: loadFriends,
    invited: invited,
    onInvite: onInvite,
  ),
);

class InviteFriendSheet extends StatefulWidget {
  const InviteFriendSheet({
    required this.loadFriends,
    required this.invited,
    required this.onInvite,
    super.key,
  });

  final Future<List<FriendConnection>> Function() loadFriends;
  final List<JointInvitation> invited;

  /// Returns `null` on success or a message to show.
  final Future<String?> Function(String friendUid) onInvite;

  @override
  State<InviteFriendSheet> createState() => _InviteFriendSheetState();
}

class _InviteFriendSheetState extends State<InviteFriendSheet> {
  List<FriendConnection>? _friends;
  bool _loadFailed = false;
  String? _invitingUid;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    if (_loadFailed) setState(() => _loadFailed = false);
    try {
      final friends = await widget.loadFriends();
      if (!mounted) return;
      setState(
        () => _friends = [
          for (final friend in friends)
            if (friend.status == FriendStatus.friend) friend,
        ],
      );
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  Future<void> _invite(FriendConnection friend) async {
    setState(() {
      _invitingUid = friend.userUid;
      _error = null;
    });
    final error = await widget.onInvite(friend.userUid);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(friend.displayName);
      return;
    }
    setState(() {
      _invitingUid = null;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final friends = _friends;
    final statuses = {
      for (final invitation in widget.invited)
        invitation.participantUid: invitation.statusLabel,
    };
    return ListView(
      key: const Key('joint-invite-sheet'),
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      children: [
        Text('INVITE A FRIEND', style: planDisplay(context, 20)),
        const SizedBox(height: 6),
        Text(
          'They can accept or decline. Each of you keeps a separate workout '
          'log.',
          style: planBody(context, 13),
        ),
        const SizedBox(height: 12),
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                error,
                style: planBody(context, 13, color: context.gym.text),
              ),
            ),
          ),
        if (_loadFailed) ...[
          Text('Could not load your friends.', style: planBody(context, 13)),
          TextButton(onPressed: _load, child: const Text('Try again')),
        ] else if (friends == null)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Loading friends',
              ),
            ),
          )
        else if (friends.isEmpty)
          Text(
            'Add a friend from your profile first, then invite them here.',
            style: planBody(context, 13),
          )
        else
          for (final friend in friends)
            ListTile(
              key: ValueKey('joint-invite-friend-${friend.userUid}'),
              contentPadding: EdgeInsets.zero,
              minTileHeight: 56,
              enabled:
                  _invitingUid == null && !statuses.containsKey(friend.userUid),
              title: Text(friend.displayName),
              trailing: _invitingUid == friend.userUid
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : statuses.containsKey(friend.userUid)
                  ? Tooltip(
                      message: statuses[friend.userUid]!,
                      child: Text(
                        statuses[friend.userUid] == 'Pending'
                            ? '✓ Invited'
                            : statuses[friend.userUid]!,
                        semanticsLabel: 'Invited: ${statuses[friend.userUid]}',
                        style: TextStyle(color: context.gym.accent),
                      ),
                    )
                  : Text(
                      'Invite',
                      style: TextStyle(
                        color: context.gym.accent,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
              onTap: () => _invite(friend),
            ),
      ],
    );
  }
}
