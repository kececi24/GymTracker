import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/media/avatar_webp_encoder.dart';
import '../../../../core/theme/gym_theme.dart';
import '../../../../core/widgets/gym_action_card.dart';
import '../../../auth/presentation/controllers/account_session_controller.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../../core/formatters/compact_volume.dart';
import '../../../home/presentation/widgets/achievement_badges_card.dart';
import '../../../onboarding/data/onboarding_options.dart';
import '../../../progress/data/progress_repository.dart';
import '../../../progress/domain/progress_models.dart';
import '../../../progress/presentation/exercise_record_selection.dart';
import '../../../workouts/data/workout_repository.dart';
import '../../../workouts/presentation/widgets/exercise_picker.dart';
import '../../data/goals_preferences_repository.dart';
import '../../data/profile_repository.dart';
import '../../domain/profile_training_metrics.dart';
import '../../domain/weight_formatters.dart';
import '../unit_preference.dart';
import '../widgets/edit_profile_sheet.dart';
import '../widgets/goals_preferences_fields.dart';
import '../widgets/profile_account_sheets.dart';
import '../widgets/profile_card.dart';
import '../widgets/profile_hero_card.dart';
import '../widgets/profile_sections.dart';
import '../widgets/profile_training_summary.dart';
import 'friends_screen.dart';
import 'goals_preferences_screen.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({
    required this.themeMode,
    required this.onThemeChanged,
    super.key,
  });

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeChanged;

  @override
  ConsumerState<ProfileScreen> createState() => ProfileScreenState();
}

class ProfileScreenState extends ConsumerState<ProfileScreen>
    with WidgetsBindingObserver {
  Map<String, dynamic>? _profile;
  ProgressData? _progress;
  Map<String, String> _exerciseNames = {};
  Set<String> _unweightedExerciseIds = {};
  String? _notice;
  String? _personalRecordsError;
  bool _showOneTimeGymStory = false;
  bool _gymStoryAcknowledgedThisSession = false;
  bool _photoPromptDismissed = false;
  int _profileRevision = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    if (mounted) ref.invalidate(useImperialUnitsProvider);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _selectPersonalRecords() async {
    final uid = ref.read(authControllerProvider).uid;
    late final List<Map<String, dynamic>> catalogue;
    try {
      catalogue = await ref.read(workoutRepositoryProvider).exercises();
    } catch (_) {
      if (mounted && ref.read(authControllerProvider).uid == uid) {
        setState(
          () => _personalRecordsError =
              'Could not load the exercise catalogue. Try again.',
        );
      }
      return;
    }
    if (!mounted || ref.read(authControllerProvider).uid != uid) return;
    setState(() {
      _exerciseNames = {
        for (final exercise in catalogue)
          exercise['id'] as String: exercise['name'] as String,
      };
    });
    final currentIds = ref.read(exerciseRecordSelectionsProvider).profileIds;
    final picked = await pickCatalogueExercises(
      context,
      catalogue,
      initialSelectedIds: currentIds,
      maxSelection: maxSelectedExerciseRecords,
      title: 'Personal records',
    );
    if (picked == null ||
        !mounted ||
        ref.read(authControllerProvider).uid != uid) {
      return;
    }
    setState(() => _personalRecordsError = null);
    try {
      await ref
          .read(exerciseRecordSelectionsProvider.notifier)
          .saveSelection(
            uid: uid,
            scope: ExerciseRecordSelectionScope.profile,
            ids: picked,
          );
    } catch (_) {
      if (mounted) {
        setState(
          () => _personalRecordsError =
              'Could not save personal record selection. Try again.',
        );
      }
    }
  }

  bool _isCurrentLoad(int revision, String? requestUid) {
    if (!mounted || revision != _profileRevision) return false;
    // A session restored while loading (null -> uid) still owns this
    // profile; only a switch away from the requesting account is stale.
    final currentUid = ref.read(authControllerProvider).uid;
    return requestUid == null || currentUid == requestUid;
  }

  Future<void> _load() async {
    final revision = ++_profileRevision;
    final uid = ref.read(authControllerProvider).uid;
    unawaited(
      ref.read(exerciseRecordSelectionsProvider.notifier).loadForAccount(uid),
    );
    try {
      final profile = await ref.read(profileRepositoryProvider).load();
      if (_isCurrentLoad(revision, uid)) {
        final currentUid = ref.read(authControllerProvider).uid;
        if (profile[measurementUnitPreferenceKey] case final preference?) {
          unawaited(
            ref
                .read(unitPreferenceProvider.notifier)
                .rememberAccountPreference(currentUid, preference),
          );
        }
        final rawStory = (profile['gymStory'] as String? ?? '').trim();
        final viewed = profile['gymStoryProfileViewed'] == true;
        final shouldShowOnce =
            rawStory.isNotEmpty && !viewed && !_gymStoryAcknowledgedThisSession;
        setState(() {
          _profile = profile;
          _notice = null;
          if (shouldShowOnce) {
            _showOneTimeGymStory = true;
            _gymStoryAcknowledgedThisSession = true;
          } else if (rawStory.isEmpty || viewed) {
            _showOneTimeGymStory = false;
          }
        });
        if (shouldShowOnce) {
          unawaited(
            ref
                .read(goalsPreferencesRepositoryProvider)
                .acknowledgeGymStoryViewed()
                .catchError((_) {}),
          );
        }
      }
    } catch (_) {
      if (_isCurrentLoad(revision, uid)) {
        setState(
          () => _notice = 'Account details are unavailable. Tap to retry.',
        );
      }
    }
    if (!_isCurrentLoad(revision, uid)) return;
    ProgressData? progress;
    try {
      progress = await ref.read(progressRepositoryProvider).load();
    } catch (_) {
      if (_isCurrentLoad(revision, uid) && _profile != null) {
        setState(
          () => _notice = 'Training stats are unavailable. Tap to retry.',
        );
      }
    }
    if (!_isCurrentLoad(revision, uid)) return;
    try {
      final exercises = await ref.read(workoutRepositoryProvider).exercises();
      if (_isCurrentLoad(revision, uid)) {
        setState(() {
          _exerciseNames = {
            for (final exercise in exercises)
              exercise['id'] as String: exercise['name'] as String,
          };
          _unweightedExerciseIds = {
            for (final exercise in exercises)
              if (exercise['category'] case final String category)
                if (category.isNotEmpty &&
                    category.toLowerCase() != 'resistance')
                  exercise['id'] as String,
          };
        });
      }
    } catch (_) {
      /* Record IDs remain readable without the catalogue. */
    }
    if (_isCurrentLoad(revision, uid) && progress != null) {
      setState(() => _progress = progress);
    }
  }

  Future<void> refresh() => _load();

  Future<void> _selectTheme(ThemeMode mode) async {
    widget.onThemeChanged(mode);
    try {
      await ref.read(goalsPreferencesRepositoryProvider).updatePreferences({
        'themePreference': themeModeToBackend(mode),
      });
      if (mounted && _profile != null) {
        setState(() {
          _profile = {
            ..._profile!,
            'themePreference': themeModeToBackend(mode),
          };
        });
      }
    } catch (_) {
      // Theme stays active locally even if offline.
    }
  }

  Uint8List? get _avatarBytes {
    final raw = _profile?['avatarData'] as String?;
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      return base64Decode(raw);
    } catch (_) {
      return null;
    }
  }

  Future<void> _changeAvatar() async {
    final picker = ImagePicker();
    final hasAvatar = _avatarBytes != null;
    final action = hasAvatar
        ? await showModalBottomSheet<String>(
            context: context,
            backgroundColor: context.gym.background,
            builder: (ctx) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    leading: const Icon(Icons.photo_library_outlined),
                    title: const Text('Choose from gallery'),
                    onTap: () => Navigator.pop(ctx, 'gallery'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.photo_camera_outlined),
                    title: const Text('Take a photo'),
                    onTap: () => Navigator.pop(ctx, 'camera'),
                  ),
                  if (hasAvatar)
                    ListTile(
                      leading: const Icon(Icons.delete_outline),
                      title: const Text('Remove photo'),
                      onTap: () => Navigator.pop(ctx, 'remove'),
                    ),
                ],
              ),
            ),
          )
        : 'gallery';
    if (action == null) return;
    if (action == 'remove') {
      try {
        await ref.read(goalsPreferencesRepositoryProvider).deleteAvatar();
        if (mounted && _profile != null) {
          setState(() => _profile = {..._profile!, 'avatarData': null});
        }
      } catch (_) {
        if (mounted) {
          setState(() => _notice = 'Could not remove photo. Try again.');
        }
      }
      return;
    }
    try {
      final picked = await picker.pickImage(
        source: action == 'camera' ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );
      if (picked == null) return;
      final rawBytes = await picked.readAsBytes();
      final webpBytes = await AvatarWebpEncoder.compressToWebp(rawBytes);
      if (webpBytes.length > 1000000) {
        if (mounted) {
          setState(() => _notice = 'Please choose an image smaller than 1 MB.');
        }
        return;
      }
      final savedBase64 = await ref
          .read(goalsPreferencesRepositoryProvider)
          .uploadAvatar(base64Encode(webpBytes));
      if (mounted && _profile != null) {
        setState(() {
          _profile = {..._profile!, 'avatarData': savedBase64};
          _notice = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _notice = 'Could not update profile photo. Try again.');
      }
    }
  }

  Future<void> _openGoalsAndPreferences({bool showPreferences = true}) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) =>
            GoalsPreferencesScreen(initiallyShowPreferences: showPreferences),
      ),
    );
    if (!mounted) return;
    if (saved == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: context.gym.card,
          padding: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          content: const PreferencesStatusBanner(
            key: ValueKey('profile-prefs-saved-banner'),
            message: 'Preferences saved.',
            isError: false,
          ),
        ),
      );
    }
    await _load();
  }

  String get _remindersSummary {
    final enabled = _profile?['workoutRemindersEnabled'] as bool?;
    if (enabled == false) return 'Off';
    final lead = (_profile?['defaultReminderLeadMinutes'] as num?)?.round();
    if (lead == null) return '—';
    return lead == 0 ? 'Off' : '$lead min before';
  }

  String? get accountDisplayName =>
      _profile?['displayName'] as String? ??
      ref.read(authControllerProvider).displayName;

  String get _displayName => accountDisplayName ?? 'Athlete';

  String get _initials {
    final parts = _displayName.trim().split(RegExp(r'\s+'));
    return parts
        .take(2)
        .map((part) => part.isEmpty ? '' : part[0].toUpperCase())
        .join();
  }

  int? get _profileAge {
    final value = _profile?['age'];
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  String get _memberSince {
    final created = DateTime.tryParse(
      _profile?['createdAtUtc'] as String? ?? '',
    );
    return created == null ? '' : 'Member since ${created.toLocal().year}';
  }

  String get _subtitle {
    final rawLevel = (_profile?['experienceLevel'] as String? ?? '').trim();
    final level = rawLevel.isEmpty ? 'Athlete' : rawLevel;
    final memberSince = _memberSince;
    return memberSince.isEmpty ? level : '$level · $memberSince';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final imperial = ref.watch(useImperialUnitsProvider);
    final auth = ref.watch(authControllerProvider);
    final history = _progress?.history ?? const <WorkoutHistory>[];
    final volumeKg = totalTrainingVolume(
      _progress?.weeks.map((week) => week.volumeKg) ?? const [],
    );
    final gymStory = (_profile?['gymStory'] as String? ?? '').trim();
    return ColoredBox(
      color: colors.background,
      child: SafeArea(
        bottom: false,
        child: ListView(
          key: const Key('profile-screen'),
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: ProfileHeroCard(
                    photo: _avatarBytes,
                    displayName: _displayName,
                    initials: _initials,
                    age: _profileAge,
                    subtitle: _subtitle,
                    onEditPhoto: _profile == null ? null : _changeAvatar,
                  ),
                ),
              ),
            ),

            ProfileTrainingStats(
              workoutCount: history.length,
              streak: workoutStreak(
                history.map((workout) => workout.performedAtUtc.toLocal()),
                today: DateTime.now(),
              ),
              volume: volumeKg == null
                  ? '?'
                  : formatCompactVolume(
                      weightForDisplay(volumeKg, imperial: imperial),
                    ),
              volumeUnit: volumeUnit(imperial: imperial),
            ),
            if (_notice != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: TextButton(onPressed: _load, child: Text(_notice!)),
              ),
            if (_profile != null &&
                _avatarBytes == null &&
                !_photoPromptDismissed)
              ProfilePhotoPrompt(
                onDismiss: () => setState(() => _photoPromptDismissed = true),
                onAdd: _changeAvatar,
              ),
            if (_showOneTimeGymStory && gymStory.isNotEmpty)
              ProfileGymStory(story: gymStory, onDismiss: _dismissGymStory),
            ProfilePersonalRecords(
              progress: _progress,
              exerciseNames: _exerciseNames,
              unweightedExerciseIds: _unweightedExerciseIds,
              imperial: imperial,
              selectedExerciseIds: ref
                  .watch(exerciseRecordSelectionsProvider)
                  .profileIds,
              onSelectExercises: _selectPersonalRecords,
              selectionError: _personalRecordsError,
            ),
            if (_progress?.badges.isNotEmpty == true)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: AchievementBadgesCard(
                  key: const Key('profile-achievement-badges-card'),
                  badges: _progress!.badges,
                ),
              ),
            ProfileAppearance(
              themeMode: widget.themeMode,
              onThemeSelected: _selectTheme,
            ),
            ProfileGoalsSummary(
              goal: _profile?['primaryGoal'] as String?,
              loaded: _profile != null,
              onManage: _profile == null ? null : _openGoalsAndPreferences,
              onEditGoal: _profile == null
                  ? null
                  : () => _openGoalsAndPreferences(showPreferences: false),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: ProfileCard(
                child: Column(
                  children: [
                    const SectionHeading(title: 'Friends & Sharing'),
                    const SizedBox(height: 8),
                    GymActionCard(
                      actionKey: const ValueKey('profile-open-friends'),
                      title: 'FRIENDS & SHARING',
                      subtitle: 'Control incoming requests, pause sharing & view shared summaries',
                      icon: Icons.people_outline,
                      onTap: auth.uid == null
                          ? null
                          : () => Navigator.of(context).push<void>(
                              MaterialPageRoute(
                                builder: (_) =>
                                    FriendsScreen(friendCode: auth.uid!),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),

            ProfileAccountDetails(
              profile: _profile,
              email: auth.email,
              imperial: imperial,
              remindersSummary: _remindersSummary,
              onEdit: _profile == null ? null : _editProfile,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: GymActionCard(
                actionKey: const ValueKey('profile-sign-out'),
                title: 'SIGN OUT',
                subtitle: 'Leave this account',
                icon: Icons.logout,
                onTap: _confirmSignOut,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: GymActionCard(
                actionKey: const ValueKey('profile-delete-account'),
                title: 'DELETE ACCOUNT',
                subtitle: 'Permanently erase your account and data',
                icon: Icons.delete_forever_outlined,
                destructive: true,
                onTap: _confirmDeleteAccount,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _dismissGymStory() {
    setState(() {
      _showOneTimeGymStory = false;
      if (_profile != null) {
        _profile = {..._profile!, 'gymStoryProfileViewed': true};
      }
    });
  }

  Future<void> _editProfile() async {
    final profile = _profile;
    if (profile == null) return;
    final uid = ref.read(authControllerProvider).uid;
    final initialPreference = ref.read(unitPreferenceProvider);
    final saved = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: context.gym.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => FractionallySizedBox(
        heightFactor: .96,
        child: EditProfileSheet(
          profile: profile,
          themeMode: widget.themeMode,
          initialPreference: initialPreference,
          onSave: (payload) async {
            final saved = await ref
                .read(profileRepositoryProvider)
                .save(payload);
            if (mounted && ref.read(authControllerProvider).uid == uid) {
              _profileRevision++;
              final preference =
                  saved[measurementUnitPreferenceKey] ??
                  payload[measurementUnitPreferenceKey];
              if (preference != null) {
                await ref
                    .read(unitPreferenceProvider.notifier)
                    .rememberAccountPreference(uid, preference);
              }
            }
            return saved;
          },
        ),
      ),
    );
    if (saved != null &&
        mounted &&
        ref.read(authControllerProvider).uid == uid) {
      setState(() {
        _profile = saved;
        _notice = null;
      });
    }
  }

  Future<void> _confirmSignOut() async {
    final shouldSignOut = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.gym.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => const SignOutSheet(),
    );
    if (shouldSignOut != true || !mounted) return;
    final error = await ref
        .read(accountSessionControllerProvider.notifier)
        .signOut();
    if (error != null && mounted) {
      setState(() => _notice = error);
    }
  }

  Future<void> _confirmDeleteAccount() async {
    final auth = ref.read(authControllerProvider);
    final uid = auth.uid;
    if (uid == null) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.gym.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => DeleteAccountSheet(
        requiresPassword: auth.requiresPasswordForDeletion,
        onConfirmDelete: ({String? password}) => ref
            .read(accountSessionControllerProvider.notifier)
            .deleteAccount(uid: uid, password: password),
      ),
    );
  }
}
