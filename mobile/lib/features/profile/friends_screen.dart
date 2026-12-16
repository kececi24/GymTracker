import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/gym_theme.dart';
import '../../core/theme/gym_typography.dart';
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
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.gym.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => _FriendsSheet(
        title: 'Resume workout sharing?',
        icon: Icons.share_outlined,
        content: const Text(
          'Resuming restores access for friends who still have unrevoked workout summary shares. You can still revoke any individual share from that workout.',
        ),
        cancelLabel: 'Keep paused',
        onCancel: () => Navigator.pop(sheetContext, false),
        actionLabel: 'Resume sharing',
        actionKey: const Key('confirm-resume-sharing'),
        onAction: () => Navigator.pop(sheetContext, true),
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
    final submitted = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.gym.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => _FriendsSheet(
          title: 'Send friend request',
          icon: Icons.person_add_alt_1_outlined,
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Enter the code shared by the person you want to add.',
                style: GymTypography.body(
                  fontSize: 13,
                  color: context.gym.muted,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                autofocus: true,
                autocorrect: false,
                enableSuggestions: false,
                maxLength: 128,
                textInputAction: TextInputAction.send,
                style: GymTypography.body(color: context.gym.text),
                decoration: InputDecoration(
                  labelText: 'Friend code',
                  labelStyle: GymTypography.body(color: context.gym.muted),
                  floatingLabelStyle: GymTypography.body(
                    color: context.gym.accent,
                  ),
                  prefixIcon: Icon(Icons.tag, color: context.gym.accent),
                  filled: true,
                  fillColor: context.gym.fill,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: context.gym.hairline),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: context.gym.hairline),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: context.gym.accent,
                      width: 1.5,
                    ),
                  ),
                ),
                onChanged: (value) => setSheetState(() => code = value.trim()),
                onSubmitted: (_) {
                  if (code.isNotEmpty) Navigator.pop(sheetContext, code);
                },
              ),
            ],
          ),
          cancelLabel: 'Cancel',
          onCancel: () => Navigator.pop(sheetContext),
          actionLabel: 'Send request',
          onAction: () {
            if (code.isNotEmpty) Navigator.pop(sheetContext, code);
          },
        ),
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
        backgroundColor: context.gym.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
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
    var shouldReload = false;
    final summary = _repository
        .receivedWorkout(share.id)
        .then(
          (workout) => workout,
          onError: (Object error, StackTrace stackTrace) {
            shouldReload = true;
            Error.throwWithStackTrace(error, stackTrace);
          },
        );
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: context.gym.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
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
    if (shouldReload && mounted && _isSameAccount()) await _load();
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
    final colors = context.gym;
    final allowFriendRequests = _preferences?.allowFriendRequests ?? false;
    final allowWorkoutSharing = _preferences?.allowWorkoutSharing ?? false;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.background,
        surfaceTintColor: Colors.transparent,
        title: Text(
          'FRIENDS & SHARING',
          style: GymTypography.display(fontSize: 18, color: colors.text),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh friends and shares',
            onPressed: available ? _load : null,
            icon: Icon(Icons.refresh, color: colors.accent),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          if (available) await _load();
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            _FriendsCard(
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
                            widget.friendCode,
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
                          await Clipboard.setData(
                            ClipboardData(text: widget.friendCode),
                          );
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Friend code copied.'),
                            ),
                          );
                        },
                        icon: const Icon(Icons.copy_outlined),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: available ? _sendRequest : null,
                    style: _primaryButtonStyle(colors),
                    icon: const Icon(Icons.person_add_alt_1),
                    label: const Text('Add friend'),
                  ),
                ],
              ),
            ),
            if (_loading || _changing) ...[
              const SizedBox(height: 12),
              LinearProgressIndicator(color: colors.accent),
            ],
            if (_loadError case final error?) ...[
              const SizedBox(height: 12),
              _FriendsNotice(message: error, onRetry: available ? _load : null),
            ],
            if (_actionError case final error?) ...[
              const SizedBox(height: 12),
              _FriendsNotice(message: error),
            ],
            if (_loadError == null && !_loading) ...[
              const SizedBox(height: 12),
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
                      style: GymTypography.display(
                        fontSize: 16,
                        color: colors.text,
                      ),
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
                        style: _secondaryButtonStyle(colors),
                        onPressed: available
                            ? () => _setFriendRequestsEnabled(false)
                            : null,
                        child: const Text('Turn off requests'),
                      )
                    else
                      FilledButton(
                        key: const Key('friends-enable-requests'),
                        style: _primaryButtonStyle(colors),
                        onPressed: available
                            ? () => _setFriendRequestsEnabled(true)
                            : null,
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
                      style: GymTypography.display(
                        fontSize: 16,
                        color: colors.text,
                      ),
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
                        style: _secondaryButtonStyle(colors),
                        onPressed: available ? _pauseWorkoutSharing : null,
                        child: const Text('Pause sharing'),
                      )
                    else
                      FilledButton(
                        key: const Key('friends-resume-sharing'),
                        style: _primaryButtonStyle(colors),
                        onPressed: available ? _resumeWorkoutSharing : null,
                        child: const Text('Resume sharing'),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              _FriendsHeading('Request inbox', count: incoming.length),
              const SizedBox(height: 8),
              if (incoming.isEmpty)
                const _FriendsEmpty('No incoming requests.'),
              for (final request in incoming)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _FriendsCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _FriendsPerson(name: request.displayName),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            FilledButton(
                              style: _primaryButtonStyle(colors),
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
                            OutlinedButton(
                              style: _secondaryButtonStyle(colors),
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
                const SizedBox(height: 18),
                _FriendsHeading('Sent requests', count: outgoing.length),
                const SizedBox(height: 8),
                for (final request in outgoing)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _FriendsCard(
                      child: Row(
                        children: [
                          Expanded(
                            child: _FriendsPerson(name: request.displayName),
                          ),
                          IconButton(
                            tooltip: 'Cancel request to ${request.displayName}',
                            onPressed: available
                                ? () => _change(
                                    () => _repository.removeConnection(
                                      request.id,
                                    ),
                                  )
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
                        Expanded(
                          child: _FriendsPerson(name: friend.displayName),
                        ),
                        IconButton(
                          tooltip: 'Remove ${friend.displayName}',
                          onPressed: available ? () => _remove(friend) : null,
                          icon: const Icon(Icons.person_remove_outlined),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 18),
              _FriendsHeading('Shared with you', count: _received.length),
              const SizedBox(height: 8),
              if (_received.isEmpty)
                const _FriendsEmpty('No workout summaries shared with you.'),
              for (final workout in _received)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _FriendsCard(
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      onTap: available
                          ? () => _openSharedWorkout(workout)
                          : null,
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
                        _workoutDate(context, workout),
                        style: GymTypography.body(
                          fontSize: 11,
                          color: colors.muted,
                        ),
                      ),
                      trailing: Icon(Icons.chevron_right, color: colors.muted),
                    ),
                  ),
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

class _FriendsSheet extends StatelessWidget {
  const _FriendsSheet({
    required this.title,
    required this.icon,
    required this.content,
    required this.cancelLabel,
    required this.onCancel,
    required this.actionLabel,
    required this.onAction,
    this.actionKey,
  });

  final String title;
  final IconData icon;
  final Widget content;
  final String cancelLabel;
  final VoidCallback onCancel;
  final String actionLabel;
  final VoidCallback? onAction;
  final Key? actionKey;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final stackedActions =
        MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(1) >= 1.3;
    final cancel = OutlinedButton(
      style: _secondaryButtonStyle(colors),
      onPressed: onCancel,
      child: Text(cancelLabel),
    );
    final action = FilledButton(
      key: actionKey,
      style: _primaryButtonStyle(colors),
      onPressed: onAction,
      child: Text(actionLabel),
    );

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 18),
                  decoration: BoxDecoration(
                    color: colors.hairline,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: colors.accent.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: colors.accent, size: 20),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(
                      title,
                      style: GymTypography.display(
                        fontSize: 18,
                        color: colors.text,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              DefaultTextStyle(
                style: GymTypography.body(
                  fontSize: 13,
                  color: colors.muted,
                  height: 1.45,
                ),
                child: content,
              ),
              const SizedBox(height: 20),
              if (stackedActions)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [cancel, const SizedBox(height: 10), action],
                )
              else
                Row(
                  children: [
                    Expanded(child: cancel),
                    const SizedBox(width: 10),
                    Expanded(child: action),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

ButtonStyle _primaryButtonStyle(GymColors colors) => FilledButton.styleFrom(
  backgroundColor: colors.accent,
  foregroundColor: Colors.white,
  minimumSize: const Size(48, 48),
  shape: const StadiumBorder(),
);

ButtonStyle _secondaryButtonStyle(GymColors colors) => OutlinedButton.styleFrom(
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

class _FriendsNotice extends StatelessWidget {
  const _FriendsNotice({required this.message, this.onRetry});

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
        backgroundColor: context.gym.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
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
      backgroundColor: context.gym.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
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
