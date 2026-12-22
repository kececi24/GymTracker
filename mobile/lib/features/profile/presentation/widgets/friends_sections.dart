import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../domain/friend_sharing_models.dart';

class FriendCodeCard extends StatelessWidget {
  const FriendCodeCard({
    super.key,
    required this.friendCode,
    required this.available,
    required this.onSendRequest,
  });

  final String friendCode;
  final bool available;
  final VoidCallback onSendRequest;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return _FriendsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _FriendsHeading('Your friend code'),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: SelectionArea(
                  child: Text(
                    friendCode,
                    style: GymTypography.display(
                      fontSize: 17,
                      color: colors.text,
                    ),
                  ),
                ),
              ),
              IconButton.filledTonal(
                tooltip: 'Copy your friend code',
                style: IconButton.styleFrom(
                  foregroundColor: colors.accent,
                  backgroundColor: colors.accent.withValues(alpha: .12),
                ),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: friendCode));
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Friend code copied.')),
                  );
                },
                icon: const Icon(Icons.copy_outlined),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: available ? onSendRequest : null,
            style: primaryButtonStyle(colors),
            icon: const Icon(Icons.person_add_alt_1),
            label: const Text('Add friend'),
          ),
        ],
      ),
    );
  }
}

class FriendSharingSettings extends StatelessWidget {
  const FriendSharingSettings({
    super.key,
    required this.available,
    required this.allowFriendRequests,
    required this.allowWorkoutSharing,
    required this.onRequestsChanged,
    required this.onPauseSharing,
    required this.onResumeSharing,
  });

  final bool available;
  final bool allowFriendRequests;
  final bool allowWorkoutSharing;
  final ValueChanged<bool> onRequestsChanged;
  final VoidCallback onPauseSharing;
  final VoidCallback onResumeSharing;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _FriendsCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _FriendsHeading('REQUEST SETTINGS'),
              const SizedBox(height: 12),
              _FriendsStatusIcon(
                icon: Icons.mark_email_unread_outlined,
                active: allowFriendRequests,
              ),
              const SizedBox(height: 8),
              Text(
                allowFriendRequests
                    ? 'Incoming friend requests are on'
                    : 'Incoming friend requests are off',
                style: GymTypography.display(fontSize: 16, color: colors.text),
              ),
              const SizedBox(height: 6),
              Text(
                allowFriendRequests
                    ? 'People with your friend code can send you requests. Becoming friends never grants workout access automatically.'
                    : 'New incoming requests are blocked. You can still send requests, respond to existing pending requests, manage friends, and read shared summaries.',
                style: GymTypography.body(
                  fontSize: 12,
                  color: colors.muted,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              if (allowFriendRequests)
                OutlinedButton(
                  key: const Key('friends-disable-requests'),
                  style: secondaryButtonStyle(colors),
                  onPressed: available ? () => onRequestsChanged(false) : null,
                  child: const Text('Turn off requests'),
                )
              else
                FilledButton(
                  key: const Key('friends-enable-requests'),
                  style: primaryButtonStyle(colors),
                  onPressed: available ? () => onRequestsChanged(true) : null,
                  child: const Text('Enable requests'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _FriendsCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _FriendsHeading('WORKOUT SHARING'),
              const SizedBox(height: 12),
              _FriendsStatusIcon(
                icon: Icons.share_outlined,
                active: allowWorkoutSharing,
              ),
              const SizedBox(height: 8),
              Text(
                allowWorkoutSharing
                    ? 'Workout sharing is active'
                    : 'Workout sharing is paused',
                style: GymTypography.display(fontSize: 16, color: colors.text),
              ),
              const SizedBox(height: 6),
              Text(
                allowWorkoutSharing
                    ? 'Only specific completed workout summaries you explicitly share are visible. Pausing hides all existing grants until you resume.'
                    : 'Pausing hides existing unrevoked grants from friends. Resuming restores access to those unrevoked grants; individual shares can still be revoked from each workout.',
                style: GymTypography.body(
                  fontSize: 12,
                  color: colors.muted,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              if (allowWorkoutSharing)
                OutlinedButton(
                  key: const Key('friends-pause-sharing'),
                  style: secondaryButtonStyle(colors),
                  onPressed: available ? onPauseSharing : null,
                  child: const Text('Pause sharing'),
                )
              else
                FilledButton(
                  key: const Key('friends-resume-sharing'),
                  style: primaryButtonStyle(colors),
                  onPressed: available ? onResumeSharing : null,
                  child: const Text('Resume sharing'),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class FriendsDirectory extends StatelessWidget {
  const FriendsDirectory({
    super.key,
    required this.available,
    required this.incoming,
    required this.outgoing,
    required this.friends,
    required this.received,
    required this.onRespond,
    required this.onCancelRequest,
    required this.onRemove,
    required this.onOpenWorkout,
    this.onReport,
    this.onBlock,
  });

  final bool available;
  final Iterable<FriendConnection> incoming;
  final Iterable<FriendConnection> outgoing;
  final Iterable<FriendConnection> friends;
  final List<SharedWorkout> received;
  final void Function(FriendConnection, bool) onRespond;
  final ValueChanged<FriendConnection> onCancelRequest;
  final ValueChanged<FriendConnection> onRemove;
  final ValueChanged<SharedWorkout> onOpenWorkout;
  final ValueChanged<FriendConnection>? onReport;
  final ValueChanged<FriendConnection>? onBlock;

  Widget _userActions(FriendConnection user) => PopupMenuButton<bool>(
    enabled: available,
    tooltip: 'Actions for ${friendDisplayName(user.displayName)}',
    onSelected: (report) => (report ? onReport : onBlock)?.call(user),
    itemBuilder: (_) => [
      if (onReport != null)
        const PopupMenuItem(value: true, child: Text('Report user')),
      if (onBlock != null)
        const PopupMenuItem(value: false, child: Text('Block user')),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _FriendsHeading('Request inbox', count: incoming.length),
        const SizedBox(height: 8),
        if (incoming.isEmpty) const _FriendsEmpty('No incoming requests.'),
        for (final request in incoming)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _FriendsCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _FriendsPerson(name: request.displayName),
                      ),
                      if (onReport != null || onBlock != null)
                        _userActions(request),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      FilledButton(
                        style: primaryButtonStyle(colors),
                        onPressed: available
                            ? () => onRespond(request, true)
                            : null,
                        child: const Text('Accept'),
                      ),
                      OutlinedButton(
                        style: secondaryButtonStyle(colors),
                        onPressed: available
                            ? () => onRespond(request, false)
                            : null,
                        child: const Text('Reject'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        if (outgoing.isNotEmpty) ...[
          const SizedBox(height: 18),
          _FriendsHeading('Sent requests', count: outgoing.length),
          const SizedBox(height: 8),
          for (final request in outgoing)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _FriendsCard(
                child: Row(
                  children: [
                    Expanded(child: _FriendsPerson(name: request.displayName)),
                    if (onReport != null || onBlock != null)
                      _userActions(request),
                    IconButton(
                      tooltip: 'Cancel request to ${request.displayName}',
                      onPressed: available
                          ? () => onCancelRequest(request)
                          : null,
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
            ),
        ],
        const SizedBox(height: 18),
        _FriendsHeading('FRIENDS', count: friends.length),
        const SizedBox(height: 8),
        if (friends.isEmpty) const _FriendsEmpty('No friends yet.'),
        for (final friend in friends)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _FriendsCard(
              child: Row(
                children: [
                  Expanded(child: _FriendsPerson(name: friend.displayName)),
                  if (onReport != null || onBlock != null) _userActions(friend),
                  IconButton(
                    tooltip: 'Remove ${friend.displayName}',
                    onPressed: available ? () => onRemove(friend) : null,
                    icon: const Icon(Icons.person_remove_outlined),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 18),
        _FriendsHeading('Shared with you', count: received.length),
        const SizedBox(height: 8),
        if (received.isEmpty)
          const _FriendsEmpty('No workout summaries shared with you.'),
        for (final workout in received)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _FriendsCard(
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                onTap: available ? () => onOpenWorkout(workout) : null,
                leading: CircleAvatar(
                  backgroundColor: colors.accent.withValues(alpha: .12),
                  child: Icon(
                    Icons.fitness_center_outlined,
                    color: colors.accent,
                  ),
                ),
                title: Text(
                  workout.ownerName,
                  style: GymTypography.body(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: colors.text,
                  ),
                ),
                subtitle: Text(
                  sharedWorkoutDate(context, workout),
                  style: GymTypography.body(fontSize: 11, color: colors.muted),
                ),
                trailing: Icon(Icons.chevron_right, color: colors.muted),
              ),
            ),
          ),
      ],
    );
  }
}

ButtonStyle primaryButtonStyle(GymColors colors) => FilledButton.styleFrom(
  backgroundColor: colors.accent,
  foregroundColor: Colors.white,
  minimumSize: const Size(48, 48),
  shape: const StadiumBorder(),
);

ButtonStyle secondaryButtonStyle(GymColors colors) => OutlinedButton.styleFrom(
  foregroundColor: colors.text,
  side: BorderSide(color: colors.hairline),
  minimumSize: const Size(48, 48),
  shape: const StadiumBorder(),
);

class _FriendsCard extends StatelessWidget {
  const _FriendsCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Material(
      color: colors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.hairline),
      ),
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );
  }
}

class _FriendsHeading extends StatelessWidget {
  const _FriendsHeading(this.title, {this.count});

  final String title;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: GymTypography.display(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.2,
              color: colors.muted,
            ),
          ),
        ),
        if (count != null)
          Text(
            '$count',
            style: GymTypography.body(fontSize: 12, color: colors.accent),
          ),
      ],
    );
  }
}

class _FriendsStatusIcon extends StatelessWidget {
  const _FriendsStatusIcon({required this.icon, required this.active});

  final IconData icon;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final color = active ? colors.accent : colors.muted;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, size: 20, color: color),
    );
  }
}

class _FriendsPerson extends StatelessWidget {
  const _FriendsPerson({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Row(
      children: [
        CircleAvatar(
          radius: 19,
          backgroundColor: colors.accent.withValues(alpha: .12),
          child: Icon(Icons.person_outline, size: 19, color: colors.accent),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Text(
            name,
            style: GymTypography.body(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: colors.text,
            ),
          ),
        ),
      ],
    );
  }
}

class _FriendsEmpty extends StatelessWidget {
  const _FriendsEmpty(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return _FriendsCard(
      child: Row(
        children: [
          Icon(Icons.info_outline, size: 18, color: colors.muted),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: GymTypography.body(fontSize: 12, color: colors.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class FriendsNotice extends StatelessWidget {
  const FriendsNotice({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Semantics(
      liveRegion: true,
      child: _FriendsCard(
        child: Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Icon(Icons.error_outline, color: colors.accent, size: 18),
            Text(
              message,
              style: GymTypography.body(fontSize: 12, color: colors.text),
            ),
            if (onRetry != null)
              TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}

String sharedWorkoutDate(BuildContext context, SharedWorkout workout) =>
    MaterialLocalizations.of(context)
        .formatMediumDate(workout.performedAt.toLocal());
