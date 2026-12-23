import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../moderation/data/moderation_repository.dart';
import '../../../moderation/presentation/report_dialog.dart';
import '../../domain/goals_preferences_models.dart';
import '../../data/goals_preferences_repository.dart';
import '../../data/friend_sharing_repository.dart';

import '../../domain/friend_sharing_models.dart';
import '../widgets/community_safety.dart';
import '../widgets/friends_dialogs.dart';
import '../widgets/friends_sections.dart';
import 'group_chats.dart';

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
        builder: (dialogContext) => FriendRequestsPromptDialog(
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
      builder: (sheetContext) => FriendsSheet(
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
        builder: (context, setSheetState) => FriendsSheet(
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
                    Text(sharedWorkoutDate(context, workout)),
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
            FilledButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => GroupChats(uid: widget.friendCode),
                ),
              ),
              icon: const Icon(Icons.forum_outlined),
              label: const Text('Group chats'),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: BlockedUsersButton(
                uid: widget.friendCode,
                onChanged: _load,
              ),
            ),
            const SizedBox(height: 12),
            FriendCodeCard(
              friendCode: widget.friendCode,
              available: available,
              onSendRequest: _sendRequest,
            ),
            if (_loading || _changing) ...[
              const SizedBox(height: 12),
              LinearProgressIndicator(color: colors.accent),
            ],
            if (_loadError case final error?) ...[
              const SizedBox(height: 12),
              FriendsNotice(message: error, onRetry: available ? _load : null),
            ],
            if (_actionError case final error?) ...[
              const SizedBox(height: 12),
              FriendsNotice(message: error),
            ],
            if (_loadError == null && !_loading) ...[
              const SizedBox(height: 12),

              FriendSharingSettings(
                available: available,
                allowFriendRequests: allowFriendRequests,
                allowWorkoutSharing: allowWorkoutSharing,
                onRequestsChanged: _setFriendRequestsEnabled,
                onPauseSharing: _pauseWorkoutSharing,
                onResumeSharing: _resumeWorkoutSharing,
              ),
              const SizedBox(height: 22),
              FriendsDirectory(
                available: available,
                incoming: incoming,
                outgoing: outgoing,
                friends: friends,
                received: _received,
                onRespond: (request, accept) => _change(
                  () => _repository.respond(request.id, accept: accept),
                ),
                onCancelRequest: (request) =>
                    _change(() => _repository.removeConnection(request.id)),
                onRemove: _remove,
                onReport: _report,
                onBlock: _block,
                onOpenWorkout: _openSharedWorkout,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _report(FriendConnection user) => showModerationReportDialog(
    context,
    reporterUid: widget.friendCode,
    target: ReportTarget.user(id: user.userUid),
  );

  Future<void> _block(FriendConnection user) async {
    final blocked = await confirmBlockUser(
      context,
      ref,
      uid: widget.friendCode,
      targetUid: user.userUid,
      displayName: friendDisplayName(user.displayName),
    );
    if (mounted && blocked && _isSameAccount()) {
      // Clear prior social data before refreshing from the server.
      setState(() {
        _connections = const [];
        _received = const [];
      });
      await _load();
    }
  }

  bool _isSameAccount() =>
      ref.read(authControllerProvider).uid == widget.friendCode;
}
