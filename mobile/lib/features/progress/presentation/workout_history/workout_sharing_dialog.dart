import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../profile/domain/goals_preferences_models.dart';
import '../../../profile/data/goals_preferences_repository.dart';
import '../../../profile/data/friend_sharing_repository.dart';
import '../../../profile/domain/friend_sharing_models.dart';

class WorkoutSharingDialog extends ConsumerStatefulWidget {
  const WorkoutSharingDialog({required this.workoutId, super.key});

  final String workoutId;

  @override
  ConsumerState<WorkoutSharingDialog> createState() =>
      _WorkoutSharingDialogState();
}

class _WorkoutSharingDialogState extends ConsumerState<WorkoutSharingDialog> {
  WorkoutSharing? _sharing;
  UserPreferences? _preferences;
  List<FriendConnection> _friends = const [];
  String? _recipient;
  String? _error;
  bool _loading = true;
  bool _saving = false;
  bool _explanationDismissedThisOpen = false;
  bool _dontShowAgain = false;
  late final String? _ownerUid;

  FriendSharingRepository get _repository =>
      ref.read(friendSharingRepositoryProvider);

  GoalsPreferencesRepository get _preferencesRepository =>
      ref.read(goalsPreferencesRepositoryProvider);

  bool get _showingExplanation =>
      _sharing != null &&
      _preferences != null &&
      !_preferences!.workoutSharingPromptDismissed &&
      !_explanationDismissedThisOpen;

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
      final (sharing, connections, prefs) = await (
        _repository.workoutSharing(widget.workoutId),
        _repository.friends(),
        _preferencesRepository.loadPreferences(),
      ).wait;
      if (!mounted || !_isSameAccount()) return;
      setState(() {
        _sharing = sharing;
        _preferences = prefs;
        _friends = connections
            .where((x) => x.status == FriendStatus.friend)
            .toList();
        _recipient = null;
      });
    } catch (error) {
      if (mounted && _isSameAccount()) {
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
      if (mounted && _isSameAccount()) await _load();
    } catch (error) {
      if (mounted && _isSameAccount()) {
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

  Future<bool> _confirmResumeExistingGrants() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: const Text('Resume workout sharing?'),
        content: const Text(
          'Resuming restores access for friends who still have unrevoked workout summary shares across your workouts. You can still revoke any individual share from its workout.',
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
    return confirmed == true;
  }

  Future<void> _keepPrivate() async {
    if (_saving) return;
    if (_dontShowAgain && _isSameAccount()) {
      setState(() {
        _saving = true;
        _error = null;
      });
      try {
        await _preferencesRepository.updatePreferences({
          'workoutSharingPromptDismissed': true,
        });
      } catch (_) {
        // Keep workout private even if dismissing the hint fails to save.
      } finally {
        if (mounted) setState(() => _saving = false);
      }
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _continueToSharing() async {
    if (_saving) return;
    final sharing = _sharing;
    if (sharing == null || !_isSameAccount()) return;

    if (!sharing.enabled &&
        (sharing.shares.isNotEmpty || sharing.hasUnrevokedShares)) {
      final confirmed = await _confirmResumeExistingGrants();
      if (!confirmed || !mounted || !_isSameAccount()) return;
    }

    final patch = <String, Object?>{
      if (_dontShowAgain) 'workoutSharingPromptDismissed': true,
      if (!sharing.enabled) 'allowWorkoutSharing': true,
    };

    if (patch.isEmpty) {
      setState(() => _explanationDismissedThisOpen = true);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final updated = await _preferencesRepository.updatePreferences(patch);
      if (!mounted || !_isSameAccount()) return;
      final refreshedSharing = await _repository.workoutSharing(
        widget.workoutId,
      );
      if (!mounted || !_isSameAccount()) return;
      setState(() {
        _preferences = updated;
        _sharing = refreshedSharing;
        _explanationDismissedThisOpen = true;
      });
    } catch (error) {
      if (mounted && _isSameAccount()) {
        setState(
          () => _error = friendSharingError(
            error,
            'Could not save your sharing preference. This workout remains private.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _resumeFromPausedDialog() async {
    if (_saving || !_isSameAccount()) return;
    final confirmed = await _confirmResumeExistingGrants();
    if (!confirmed || !mounted || !_isSameAccount()) return;
    await _save(() async {
      final updated = await _preferencesRepository.updatePreferences({
        'allowWorkoutSharing': true,
      });
      if (mounted && _isSameAccount()) {
        setState(() => _preferences = updated);
      }
    });
  }

  Future<void> _revoke(WorkoutShareRecipient share) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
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
    if (confirmed == true && mounted && _isSameAccount()) {
      await _save(() => _repository.revokeShare(widget.workoutId, share.id));
    }
  }

  bool _isSameAccount() => ref.read(authControllerProvider).uid == _ownerUid;

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(authControllerProvider.select((state) => state.uid));
    if (uid != _ownerUid) {
      return AlertDialog(
        scrollable: true,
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
    final available = !_loading && !_saving;

    if (!_loading && _showingExplanation) {
      return AlertDialog(
        title: const Text('Share a workout summary?'),
        scrollable: true,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!available) const LinearProgressIndicator(),
            if (_error case final error?) ...[
              Semantics(liveRegion: true, child: Text(error)),
              const SizedBox(height: 10),
            ],
            const Text(
              'Sharing sends only a limited summary of this completed workout (date, exercise count, set count, and total reps) to the specific friend you choose next.',
            ),
            const SizedBox(height: 10),
            const Text(
              'Your full workout record remains private, becoming friends never shares workouts automatically, and you can revoke access anytime.',
            ),
            if (sharing != null &&
                !sharing.enabled &&
                (sharing.shares.isNotEmpty || sharing.hasUnrevokedShares)) ...[
              const SizedBox(height: 10),
              const Text(
                'Workout sharing is currently paused. Continuing will ask to resume access to previously unrevoked shares across your workouts.',
              ),
            ],
            const SizedBox(height: 8),
            CheckboxListTile(
              key: const Key('sharing-dont-show-again'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _dontShowAgain,
              onChanged: available
                  ? (value) => setState(() => _dontShowAgain = value ?? false)
                  : null,
              title: const Text("Don't show this explanation again"),
              subtitle: const Text(
                'Hides this message only — you will still choose a friend and confirm every share.',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            key: const Key('sharing-keep-private'),
            onPressed: available ? _keepPrivate : null,
            child: const Text('Keep this workout private'),
          ),
          FilledButton(
            key: const Key('sharing-continue'),
            onPressed: available ? _continueToSharing : null,
            child: const Text('Continue to sharing'),
          ),
        ],
      );
    }

    final recipient = _recipient;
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
          if (_error case final error?)
            Semantics(liveRegion: true, child: Text(error)),
          if (sharing == null && available)
            TextButton(onPressed: _load, child: const Text('Retry')),
          if (sharing != null && !_loading) ...[
            if (!sharing.enabled) ...[
              const Text(
                'Workout sharing is paused. Existing unrevoked shares across your workouts are hidden until you resume, and can still be revoked individually from each workout.',
              ),
              const SizedBox(height: 8),
              FilledButton(
                key: const Key('workout-sharing-resume'),
                onPressed: available ? _resumeFromPausedDialog : null,
                child: const Text('Resume sharing'),
              ),
            ] else if (_friends.isEmpty)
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
