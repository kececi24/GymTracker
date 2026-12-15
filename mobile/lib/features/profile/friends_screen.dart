import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_controller.dart';
import '../goals_preferences/goals_preferences_models.dart';
import '../goals_preferences/goals_preferences_repository.dart';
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
  UserPreferences? _preferences;
  bool _loading = true;
  bool _changing = false;
  bool _promptOpen = false;
  bool _promptShownForAccount = false;
  String? _loadError;
  String? _actionError;

  FriendSharingRepository get _repository =>
      ref.read(friendSharingRepositoryProvider);

  GoalsPreferencesRepository get _preferencesRepository =>
      ref.read(goalsPreferencesRepositoryProvider);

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
      final (friends, received, prefs) = await (
        _repository.friends(),
        _repository.receivedWorkouts(),
        _preferencesRepository.loadPreferences(),
      ).wait;
      if (!mounted || !_isSameAccount()) return;
      setState(() {
        _connections = friends;
        _received = received;
        _preferences = prefs;
      });
      if (!prefs.friendRequestsPromptAnswered &&
          !_promptShownForAccount &&
          !_promptOpen) {
        _promptShownForAccount = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _isSameAccount()) {
            _showFirstVisitFriendRequestsPrompt();
          }
        });
      }
    } catch (_) {
      if (!mounted || !_isSameAccount()) return;
      setState(() {
        _received = const [];
        _loadError = 'Could not load friends and shared workouts.';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _showFirstVisitFriendRequestsPrompt() async {
    if (_promptOpen) return;
    _promptOpen = true;
    try {
      final updated = await showDialog<UserPreferences>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => _FriendRequestsPromptDialog(
          expectedUid: widget.friendCode,
          onChoose: (enable) async {
            if (!_isSameAccount()) {
              throw StateError('This session has ended.');
            }
            return _preferencesRepository.updatePreferences({
              'allowFriendRequests': enable,
              'friendRequestsPromptAnswered': true,
            });
          },
        ),
      );
      if (updated != null && mounted && _isSameAccount()) {
        setState(() {
          _preferences = updated;
          _actionError = null;
        });
      }
    } finally {
      _promptOpen = false;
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
      if (mounted && _isSameAccount()) await _load();
    } catch (error) {
      if (mounted && _isSameAccount()) {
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

  Future<void> _setFriendRequestsEnabled(bool enabled) async {
    await _change(() async {
      final updated = await _preferencesRepository.updatePreferences({
        'allowFriendRequests': enabled,
        'friendRequestsPromptAnswered': true,
      });
      if (mounted && _isSameAccount()) {
        setState(() => _preferences = updated);
      }
    });
  }

  Future<void> _pauseWorkoutSharing() async {
    await _change(() async {
      final updated = await _preferencesRepository.updatePreferences({
        'allowWorkoutSharing': false,
      });
      if (mounted && _isSameAccount()) {
        setState(() => _preferences = updated);
      }
    });
  }

  Future<void> _resumeWorkoutSharing() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: const Text('Resume workout sharing?'),
        content: const Text(
          'Resuming restores access for friends who still have unrevoked workout summary shares. You can still revoke any individual share from that workout.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep paused'),
          ),
          FilledButton(
            key: const Key('confirm-resume-sharing'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Resume sharing'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted && _isSameAccount()) {
      await _change(() async {
        final updated = await _preferencesRepository.updatePreferences({
          'allowWorkoutSharing': true,
        });
        if (mounted && _isSameAccount()) {
          setState(() => _preferences = updated);
        }
      });
    }
  }

  Future<void> _sendRequest() async {
    var code = '';
    final submitted = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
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
        scrollable: true,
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
        scrollable: true,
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
    final allowFriendRequests = _preferences?.allowFriendRequests ?? false;
    final allowWorkoutSharing = _preferences?.allowWorkoutSharing ?? false;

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
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        allowFriendRequests
                            ? 'Incoming friend requests are on'
                            : 'Incoming friend requests are off',
                        style: heading,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        allowFriendRequests
                            ? 'People with your friend code can send you requests. Becoming friends never grants workout access automatically.'
                            : 'New incoming requests are blocked. You can still send requests, respond to existing pending requests, manage friends, and read shared summaries.',
                      ),
                      const SizedBox(height: 10),
                      if (allowFriendRequests)
                        OutlinedButton(
                          key: const Key('friends-disable-requests'),
                          onPressed: available
                              ? () => _setFriendRequestsEnabled(false)
                              : null,
                          child: const Text('Turn off requests'),
                        )
                      else
                        FilledButton(
                          key: const Key('friends-enable-requests'),
                          onPressed: available
                              ? () => _setFriendRequestsEnabled(true)
                              : null,
                          child: const Text('Enable requests'),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        allowWorkoutSharing
                            ? 'Workout sharing is active'
                            : 'Workout sharing is paused',
                        style: heading,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        allowWorkoutSharing
                            ? 'Only specific completed workout summaries you explicitly share are visible. Pausing hides all existing grants until you resume.'
                            : 'Pausing hides existing unrevoked grants from friends. Resuming restores access to those unrevoked grants; individual shares can still be revoked from each workout.',
                      ),
                      const SizedBox(height: 10),
                      if (allowWorkoutSharing)
                        OutlinedButton(
                          key: const Key('friends-pause-sharing'),
                          onPressed: available ? _pauseWorkoutSharing : null,
                          child: const Text('Pause sharing'),
                        )
                      else
                        FilledButton(
                          key: const Key('friends-resume-sharing'),
                          onPressed: available ? _resumeWorkoutSharing : null,
                          child: const Text('Resume sharing'),
                        ),
                    ],
                  ),
                ),
              ),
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
      MaterialLocalizations.of(context)
          .formatMediumDate(workout.performedAt.toLocal());

  bool _isSameAccount() =>
      ref.read(authControllerProvider).uid == widget.friendCode;
}

class _FriendRequestsPromptDialog extends ConsumerStatefulWidget {
  const _FriendRequestsPromptDialog({
    required this.expectedUid,
    required this.onChoose,
  });

  final String expectedUid;
  final Future<UserPreferences> Function(bool enable) onChoose;

  @override
  ConsumerState<_FriendRequestsPromptDialog> createState() =>
      _FriendRequestsPromptDialogState();
}

class _FriendRequestsPromptDialogState
    extends ConsumerState<_FriendRequestsPromptDialog> {
  bool _saving = false;
  String? _error;

  Future<void> _submit(bool enable) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final updated = await widget.onChoose(enable);
      if (mounted) {
        Navigator.of(context).pop(updated);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Could not save your choice. Incoming requests remain off. Try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(authControllerProvider.select((state) => state.uid));
    if (uid != widget.expectedUid) {
      return AlertDialog(
        scrollable: true,
        content: const Text('This session has ended.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      );
    }

    return AlertDialog(
      scrollable: true,
      title: const Text('Allow incoming friend requests?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Enabling friend requests lets people who have your friend code send you requests. Becoming friends never grants access to your workouts automatically.',
          ),
          const SizedBox(height: 10),
          const Text(
            'You can turn incoming requests on or off anytime on this screen.',
          ),
          if (_saving) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
          ],
          if (_error case final error?) ...[
            const SizedBox(height: 10),
            Text(error),
          ],
        ],
      ),
      actions: [
        TextButton(
          key: const Key('friend-prompt-not-now'),
          onPressed: _saving ? null : () => _submit(false),
          child: const Text('Not now'),
        ),
        FilledButton(
          key: const Key('friend-prompt-enable'),
          onPressed: _saving ? null : () => _submit(true),
          child: const Text('Enable requests'),
        ),
      ],
    );
  }
}
