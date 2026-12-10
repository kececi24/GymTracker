import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_controller.dart';
import 'friend_sharing_repository.dart';

class FriendsScreen extends ConsumerStatefulWidget {
  const FriendsScreen({required this.friendCode, super.key});

  final String friendCode;

  @override
  ConsumerState<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends ConsumerState<FriendsScreen> {
  List<FriendConnection> _connections = const [];
  List<SharedWorkout> _received = const [];
  bool _loading = true;
  bool _changing = false;
  String? _loadError;
  String? _actionError;

  FriendSharingRepository get _repository =>
      ref.read(friendSharingRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final (friends, received) = await (
        _repository.friends(),
        _repository.receivedWorkouts(),
      ).wait;
      if (!mounted) return;
      setState(() {
        _connections = friends;
        _received = received;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _received = const [];
        _loadError = 'Could not load friends and shared workouts.';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _change(Future<void> Function() action) async {
    if (_changing) return;
    setState(() {
      _changing = true;
      _actionError = null;
    });
    try {
      await action();
      if (mounted) await _load();
    } catch (error) {
      if (mounted) {
        setState(
          () => _actionError = friendSharingError(
            error,
            'Could not save the change. Try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _changing = false);
    }
  }

  Future<void> _sendRequest() async {
    var code = '';
    final submitted = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Send friend request'),
        content: TextField(
          autofocus: true,
          autocorrect: false,
          enableSuggestions: false,
          decoration: const InputDecoration(labelText: 'Friend code'),
          onChanged: (value) => code = value.trim(),
          onSubmitted: (_) {
            if (code.isNotEmpty) Navigator.pop(dialogContext, code);
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              if (code.isNotEmpty) Navigator.pop(dialogContext, code);
            },
            child: const Text('Send request'),
          ),
        ],
      ),
    );
    if (submitted != null && mounted && _isSameAccount()) {
      await _change(() => _repository.sendRequest(submitted));
    }
  }

  Future<void> _remove(FriendConnection friend) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Remove ${friend.displayName}?'),
        content: const Text(
          'Workout shares between both accounts will be revoked.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep friend'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove friend'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted && _isSameAccount()) {
      await _change(() => _repository.removeConnection(friend.id));
    }
  }

  Future<void> _openSharedWorkout(SharedWorkout share) async {
    final summary = _repository.receivedWorkout(share.id);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Shared workout'),
        content: Consumer(
          builder: (context, ref, _) {
            final uid = ref.watch(
              authControllerProvider.select((state) => state.uid),
            );
            if (uid != widget.friendCode) {
              return const Text('This session has ended.');
            }
            return FutureBuilder<SharedWorkout>(
              future: summary,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Text(
                    friendSharingError(
                      snapshot.error!,
                      'Could not load this summary. Try again.',
                    ),
                  );
                }
                final workout = snapshot.data;
                if (workout == null) return const LinearProgressIndicator();
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(workout.ownerName),
                    Text(_workoutDate(context, workout)),
                    const SizedBox(height: 12),
                    Text('Exercises: ${workout.exerciseCount}'),
                    Text('Sets: ${workout.setCount}'),
                    Text('Repetitions: ${workout.totalRepetitions}'),
                  ],
                );
              },
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
    if (mounted && _isSameAccount()) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(authControllerProvider.select((state) => state.uid));
    if (uid != widget.friendCode) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('This session has ended.')),
      );
    }
    final available = !_loading && !_changing;
    final incoming = _connections.where(
      (x) => x.status == FriendStatus.incoming,
    );
    final outgoing = _connections.where(
      (x) => x.status == FriendStatus.outgoing,
    );
    final friends = _connections.where((x) => x.status == FriendStatus.friend);
    final heading = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Friends & Sharing'),
        actions: [
          IconButton(
            tooltip: 'Refresh friends and shares',
            onPressed: available ? _load : null,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          if (available) await _load();
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            const Text('Your friend code'),
            Row(
              children: [
                Expanded(child: SelectableText(widget.friendCode)),
                IconButton(
                  tooltip: 'Copy your friend code',
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(text: widget.friendCode),
                    );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Friend code copied.')),
                    );
                  },
                  icon: const Icon(Icons.copy),
                ),
              ],
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: available ? _sendRequest : null,
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Add friend'),
            ),
            if (_loading || _changing) const LinearProgressIndicator(),
            if (_loadError case final error?) ...[
              Text(error),
              TextButton(
                onPressed: available ? _load : null,
                child: const Text('Retry'),
              ),
            ],
            if (_actionError case final error?) Text(error),
            if (_loadError == null && !_loading) ...[
              const SizedBox(height: 16),
              Text('Request inbox', style: heading),
              if (incoming.isEmpty) const Text('No incoming requests.'),
              for (final request in incoming)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(request.displayName),
                        Wrap(
                          children: [
                            TextButton(
                              onPressed: available
                                  ? () => _change(
                                      () => _repository.respond(
                                        request.id,
                                        accept: true,
                                      ),
                                    )
                                  : null,
                              child: const Text('Accept'),
                            ),
                            TextButton(
                              onPressed: available
                                  ? () => _change(
                                      () => _repository.respond(
                                        request.id,
                                        accept: false,
                                      ),
                                    )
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
                const SizedBox(height: 16),
                Text('Sent requests', style: heading),
                for (final request in outgoing)
                  ListTile(
                    title: Text(request.displayName),
                    trailing: IconButton(
                      tooltip: 'Cancel request to ${request.displayName}',
                      onPressed: available
                          ? () => _change(
                              () => _repository.removeConnection(request.id),
                            )
                          : null,
                      icon: const Icon(Icons.close),
                    ),
                  ),
              ],
              const SizedBox(height: 16),
              Text('Friends', style: heading),
              if (friends.isEmpty) const Text('No friends yet.'),
              for (final friend in friends)
                ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: Text(friend.displayName),
                  trailing: IconButton(
                    tooltip: 'Remove ${friend.displayName}',
                    onPressed: available ? () => _remove(friend) : null,
                    icon: const Icon(Icons.person_remove_outlined),
                  ),
                ),
              const SizedBox(height: 16),
              Text('Shared with you', style: heading),
              if (_received.isEmpty)
                const Text('No workout summaries shared with you.'),
              for (final workout in _received)
                ListTile(
                  title: Text(workout.ownerName),
                  subtitle: Text(_workoutDate(context, workout)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: available ? () => _openSharedWorkout(workout) : null,
                ),
            ],
          ],
        ),
      ),
    );
  }

  String _workoutDate(BuildContext context, SharedWorkout workout) =>
      MaterialLocalizations.of(
        context,
      ).formatMediumDate(workout.performedAt.toLocal());

  bool _isSameAccount() =>
      ref.read(authControllerProvider).uid == widget.friendCode;
}
