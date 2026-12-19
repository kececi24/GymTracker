import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/media/avatar_webp_encoder.dart';
import '../../core/theme/gym_theme.dart';
import '../../core/theme/gym_typography.dart';
import '../../core/widgets/gym_action_card.dart';
import '../auth/auth_controller.dart';
import '../auth/widgets/auth_widgets.dart';
import '../goals_preferences/goals_preferences_repository.dart';
import '../goals_preferences/goals_preferences_screen.dart';
import '../progress/data/progress_repository.dart';
import '../progress/domain/progress_models.dart';
import '../onboarding/data/onboarding_options.dart';
import '../onboarding/presentation/widgets/onboarding_widgets.dart';
import '../workouts/workout_repository.dart';
import 'friends_screen.dart';
import 'profile_repository.dart';
import 'unit_preference.dart';

class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({
    required this.themeMode,
    required this.onThemeChanged,
    super.key,
  });

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeChanged;

  @override
  ConsumerState<ProfilePage> createState() => ProfilePageState();
}

class ProfilePageState extends ConsumerState<ProfilePage>
    with WidgetsBindingObserver {
  Map<String, dynamic>? _profile;
  ProgressData? _progress;
  Map<String, String> _exerciseNames = {};
  String? _notice;
  bool _showOneTimeGymStory = false;
  bool _gymStoryAcknowledgedThisSession = false;
  bool _photoPromptDismissed = false;

  String get _eightWeekVolume {
    final weeks = _progress?.weeks;
    if (weeks == null ||
        weeks.isEmpty ||
        weeks.any((week) => week.volumeKg == null)) {
      return '—';
    }
    return weeks
        .fold<double>(0, (total, week) => total + week.volumeKg!)
        .round()
        .toString();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final profile = await ref.read(profileRepositoryProvider).load();
      if (mounted) {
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
      if (mounted) {
        setState(
          () => _notice = 'Account details are unavailable. Tap to retry.',
        );
      }
    }
    try {
      final progress = await ref.read(progressRepositoryProvider).load();
      if (mounted) setState(() => _progress = progress);
    } catch (_) {
      if (mounted && _profile != null) {
        setState(
          () => _notice = 'Training stats are unavailable. Tap to retry.',
        );
      }
    }
    try {
      final exercises = await ref.read(workoutRepositoryProvider).exercises();
      if (mounted) {
        setState(
          () => _exerciseNames = {
            for (final exercise in exercises)
              exercise['id'] as String: exercise['name'] as String,
          },
        );
      }
    } catch (_) {
      /* Record IDs remain readable without the catalogue. */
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

  Future<void> _openGoalsAndPreferences() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const GoalsPreferencesScreen()),
    );
    await _load();
  }

  String get _remindersSummary {
    final enabled = _profile?['workoutRemindersEnabled'] as bool?;
    if (enabled == false) return 'Off';
    final lead = (_profile?['defaultReminderLeadMinutes'] as num?)?.round();
    if (lead == null) return '—';
    return lead == 0 ? 'Off' : '$lead min before';
  }

  String get _displayName =>
      _profile?['displayName'] as String? ??
      ref.read(authControllerProvider).displayName ??
      'Athlete';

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

  Map<String, (double, DateTime, String)> get _records {
    final records = <String, (double, DateTime, String)>{};
    for (final workout in _progress?.history ?? <WorkoutHistory>[]) {
      for (final set in workout.sets) {
        for (final (value, unit) in [
          (set.repetitions.toDouble(), 'reps'),
          if (set.loadKg != null) (set.loadKg!, 'kg'),
        ]) {
          final key = '${set.exerciseId}|$unit';
          final current = records[key];
          if (current == null || value > current.$1) {
            records[key] = (value, workout.performedAtUtc, unit);
          }
        }
      }
    }
    return records;
  }

  int get _streak {
    final days = {
      for (final workout in _progress?.history ?? <WorkoutHistory>[])
        DateTime(
          workout.performedAtUtc.toLocal().year,
          workout.performedAtUtc.toLocal().month,
          workout.performedAtUtc.toLocal().day,
        ),
    };
    final now = DateTime.now();
    var day = DateTime(now.year, now.month, now.day);
    if (!days.contains(day)) day = day.subtract(const Duration(days: 1));
    var count = 0;
    while (days.contains(day)) {
      count++;
      day = day.subtract(const Duration(days: 1));
    }
    return count;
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

  String _recordValue(
    (double, DateTime, String) record, {
    required bool imperial,
  }) {
    if (record.$3 == 'kg') {
      return formatWeightLoad(record.$1, imperial: imperial);
    }
    final value = record.$1 == record.$1.roundToDouble()
        ? record.$1.toInt().toString()
        : record.$1.toString();
    return '$value ${record.$3}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final imperial = resolveImperialUnits(ref.watch(unitPreferenceProvider));
    final auth = ref.watch(authControllerProvider);
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final stackMetrics = textScale >= 1.5;
    final stackPhotoPrompt = textScale >= 1.4;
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
                  child: _ProfileHeroCard(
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
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: stackMetrics
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _MetricChip(
                          value: '${_progress?.history.length ?? 0}',
                          label: 'Workouts',
                        ),
                        const SizedBox(height: 8),
                        _MetricChip(value: '$_streak', label: 'Streak'),
                        const SizedBox(height: 8),
                        _MetricChip(
                          value: _eightWeekVolume,
                          label: 'Volume · 8w',
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: _MetricChip(
                            value: '${_progress?.history.length ?? 0}',
                            label: 'Workouts',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _MetricChip(
                            value: '$_streak',
                            label: 'Streak',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _MetricChip(
                            value: _eightWeekVolume,
                            label: 'Volume · 8w',
                          ),
                        ),
                      ],
                    ),
            ),
            if (_notice != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: TextButton(onPressed: _load, child: Text(_notice!)),
              ),
            if (_profile != null &&
                _avatarBytes == null &&
                !_photoPromptDismissed)
              Padding(
                key: const Key('profile-add-photo-prompt'),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: _ProfileCard(
                  child: Builder(
                    builder: (context) {
                      final iconBox = Container(
                        width: 42,
                        height: 42,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: colors.accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.add_a_photo_outlined,
                          color: colors.accent,
                          size: 20,
                        ),
                      );
                      final promptText = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Add a profile photo',
                            style: GymTypography.body(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: colors.text,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Personalize your profile card anytime.',
                            style: GymTypography.body(
                              fontSize: 11.5,
                              color: colors.muted,
                            ),
                          ),
                        ],
                      );
                      final laterButton = TextButton(
                        key: const Key('profile-dismiss-photo-prompt'),
                        onPressed: () =>
                            setState(() => _photoPromptDismissed = true),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        child: Text(
                          'Later',
                          style: GymTypography.body(
                            fontSize: 12,
                            color: colors.muted,
                          ),
                        ),
                      );
                      final addButton = FilledButton(
                        key: const Key('profile-add-photo-action'),
                        onPressed: _changeAvatar,
                        style: FilledButton.styleFrom(
                          backgroundColor: colors.accent,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(48, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        child: Text(
                          'Add',
                          style: GymTypography.display(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      );
                      if (stackPhotoPrompt) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                iconBox,
                                const SizedBox(width: 12),
                                Expanded(child: promptText),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Align(
                              alignment: Alignment.centerRight,
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [laterButton, addButton],
                              ),
                            ),
                          ],
                        );
                      }
                      return Row(
                        children: [
                          iconBox,
                          const SizedBox(width: 12),
                          Expanded(child: promptText),
                          laterButton,
                          addButton,
                        ],
                      );
                    },
                  ),
                ),
              ),
            if (_showOneTimeGymStory &&
                ((_profile?['gymStory'] as String? ?? '').trim().isNotEmpty))
              Padding(
                key: const Key('profile-gym-story-card'),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: _ProfileCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _SectionHeading(
                        title: 'Your Gym Story',
                        trailing: 'Shown once',
                      ),
                      const SizedBox(height: 10),
                      Text(
                        (_profile!['gymStory'] as String).trim(),
                        style: GymTypography.body(
                          fontSize: 13.5,
                          color: colors.text,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Icon(
                            Icons.auto_awesome_outlined,
                            size: 16,
                            color: colors.accent,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Used privately by AI Coach to personalize your progress.',
                              style: GymTypography.body(
                                fontSize: 11.5,
                                color: colors.muted,
                              ),
                            ),
                          ),
                          TextButton(
                            key: const Key('profile-dismiss-gym-story'),
                            onPressed: () {
                              setState(() {
                                _showOneTimeGymStory = false;
                                if (_profile != null) {
                                  _profile = {
                                    ..._profile!,
                                    'gymStoryProfileViewed': true,
                                  };
                                }
                              });
                            },
                            child: const Text('Got it'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: _ProfileCard(
                child: Column(
                  children: [
                    const _SectionHeading(
                      title: 'Personal Records',
                      trailing: 'All time',
                    ),
                    const SizedBox(height: 12),
                    if (_records.isEmpty)
                      Text(
                        'No records yet',
                        style: GymTypography.body(color: colors.muted),
                      ),
                    for (final record
                        in (_records.entries.toList()..sort(
                              (a, b) => b.value.$2.compareTo(a.value.$2),
                            ))
                            .take(4))
                      _RecordRow(
                        name:
                            _exerciseNames[record.key.split('|').first] ??
                            record.key.split('|').first.replaceAll('-', ' '),
                        value: _recordValue(record.value, imperial: imperial),
                        date: record.value.$2
                            .toLocal()
                            .toString()
                            .split(' ')
                            .first,
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: _ProfileCard(
                child: Column(
                  children: [
                    const _SectionHeading(title: 'Appearance'),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _ThemeButton(
                            mode: ThemeMode.dark,
                            label: 'Dark',
                            icon: Icons.dark_mode_outlined,
                            selected: widget.themeMode == ThemeMode.dark,
                            onTap: _selectTheme,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _ThemeButton(
                            mode: ThemeMode.light,
                            label: 'Light',
                            icon: Icons.light_mode_outlined,
                            selected: widget.themeMode == ThemeMode.light,
                            onTap: _selectTheme,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _ThemeButton(
                            mode: ThemeMode.system,
                            label: 'System',
                            icon: Icons.devices_outlined,
                            selected: widget.themeMode == ThemeMode.system,
                            onTap: _selectTheme,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: _ProfileCard(
                child: Column(
                  children: [
                    const _SectionHeading(title: 'Goals & Preferences'),
                    const SizedBox(height: 12),
                    _GoalRow(
                      goal: _profile?['primaryGoal'] as String?,
                      loaded: _profile != null,
                      onEdit: _profile == null
                          ? null
                          : _openGoalsAndPreferences,
                    ),
                    const SizedBox(height: 10),
                    GymActionCard(
                      actionKey: const ValueKey('profile-manage-goals-prefs'),
                      title: 'GOALS & PREFERENCES',
                      subtitle: 'Manage goals, equipment & reminders',
                      icon: Icons.tune_outlined,
                      onTap: _profile == null ? null : _openGoalsAndPreferences,
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: _ProfileCard(
                child: Column(
                  children: [
                    const _SectionHeading(title: 'Friends & Sharing'),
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
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: _ProfileCard(
                child: Column(
                  children: [
                    const _SectionHeading(title: 'Account Profile'),
                    const SizedBox(height: 12),
                    _profileValue(
                      'Email',
                      auth.email ?? _profile?['email'] as String? ?? '—',
                    ),
                    _profileValue('Age', '${_profile?['age'] ?? '—'}'),
                    _profileValue(
                      'Sex',
                      sexLabelForId(_profile?['sex'] as String? ?? ''),
                    ),
                    _profileValue(
                      'Height',
                      displayHeight(
                        _profile?['heightCm'] as num?,
                        imperial: imperial,
                      ),
                    ),
                    _profileValue(
                      'Weight',
                      displayWeight(
                        _profile?['weightKg'] as num?,
                        imperial: imperial,
                      ),
                    ),
                    _profileValue(
                      'Equipment',
                      _profile?['availableEquipment'] as String? ?? '—',
                    ),
                    _profileValue(
                      'Styles',
                      (_profile?['preferredTrainingStyles'] as String?)
                                  ?.trim()
                                  .isNotEmpty ==
                              true
                          ? _profile!['preferredTrainingStyles'] as String
                          : '—',
                    ),
                    _profileValue('Reminders', _remindersSummary),
                    _profileValue(
                      'Timezone',
                      _profile?['displayTimezone'] as String? ?? 'UTC',
                    ),
                    const SizedBox(height: 10),
                    GymActionCard(
                      title: 'EDIT PROFILE',
                      subtitle: 'Update your account details',
                      icon: Icons.edit_outlined,
                      onTap: _profile == null ? null : _editProfile,
                    ),
                  ],
                ),
              ),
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

  Widget _profileValue(String label, String value) {
    final colors = context.gym;
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    if (stacked) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GymTypography.body(fontSize: 11, color: colors.muted),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: GymTypography.body(fontSize: 12, color: colors.text),
              ),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 84,
            child: Text(
              label,
              style: GymTypography.body(fontSize: 11, color: colors.muted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GymTypography.body(fontSize: 12, color: colors.text),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editProfile() async {
    final profile = _profile;
    if (profile == null) return;
    final initialImperial = resolveImperialUnits(
      ref.read(unitPreferenceProvider),
    );
    final saved = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.gym.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => FractionallySizedBox(
        heightFactor: .96,
        child: _EditProfileSheet(
          profile: profile,
          themeMode: widget.themeMode,
          initialImperial: initialImperial,
          onUnitPreferenceChanged: (imperial) =>
              ref.read(unitPreferenceProvider.notifier).setImperial(imperial),
          onSave: (payload) =>
              ref.read(profileRepositoryProvider).save(payload),
        ),
      ),
    );
    if (saved != null && mounted) {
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
      builder: (_) => const _SignOutSheet(),
    );
    if (shouldSignOut != true) return;
    final didSignOut = await ref
        .read(authControllerProvider.notifier)
        .signOut();
    if (!didSignOut && mounted) {
      setState(
        () => _notice =
            ref.read(authControllerProvider).errorMessage ?? 'Sign-out failed.',
      );
    }
  }

  Future<void> _confirmDeleteAccount() async {
    final auth = ref.read(authControllerProvider);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.gym.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _DeleteAccountSheet(
        requiresPassword: auth.hasPasswordProvider || !auth.hasGoogleProvider,
        onConfirmDelete: ({String? password}) => ref
            .read(authControllerProvider.notifier)
            .deleteAccount(password: password),
      ),
    );
  }
}

class _ProfileHeroCard extends StatelessWidget {
  const _ProfileHeroCard({
    required this.photo,
    required this.displayName,
    required this.initials,
    required this.age,
    required this.subtitle,
    required this.onEditPhoto,
  });

  final Uint8List? photo;
  final String displayName;
  final String initials;
  final int? age;
  final String subtitle;
  final VoidCallback? onEditPhoto;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final hasPhoto = photo != null;
    final title = age != null && age! > 0 ? '$displayName, $age' : displayName;
    final foreground = hasPhoto ? Colors.white : colors.text;

    return AspectRatio(
      aspectRatio: 4 / 5,
      child: Container(
        key: const Key('profile-hero-card'),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: colors.hairline),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? .25 : .09),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasPhoto)
              Image.memory(
                photo!,
                key: const Key('profile-hero-photo'),
                fit: BoxFit.cover,
                gaplessPlayback: true,
              )
            else
              Container(
                key: const Key('profile-hero-fallback'),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: dark
                        ? const [Color(0xFF17172A), Color(0xFF090912)]
                        : const [Color(0xFFFFF1EA), Color(0xFFF1F1F7)],
                  ),
                ),
                child: CustomPaint(
                  painter: _ProfileGridPainter(colors.accent),
                  child: Center(
                    child: Text(
                      initials,
                      maxLines: 1,
                      style: GymTypography.display(
                        fontSize: 110,
                        fontWeight: FontWeight.w700,
                        color: colors.accent.withValues(
                          alpha: dark ? .18 : .14,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (hasPhoto)
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Color(0x18000000),
                      Color(0xE6000000),
                    ],
                    stops: [0.38, 0.60, 1],
                  ),
                ),
              ),
            Positioned(
              top: 16,
              right: 16,
              child: IconButton(
                key: const ValueKey('profile-avatar-button'),
                tooltip: 'Change profile photo',
                onPressed: onEditPhoto,
                style: IconButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  backgroundColor: hasPhoto
                      ? const Color(0x99000000)
                      : colors.card.withValues(alpha: .92),
                  foregroundColor: hasPhoto ? Colors.white : colors.accent,
                ),
                icon: const Icon(Icons.photo_camera_outlined),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 20,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    key: const Key('profile-hero-title'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GymTypography.display(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: foreground,
                      height: 1.12,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GymTypography.body(
                      fontSize: 12,
                      color: hasPhoto
                          ? Colors.white.withValues(alpha: .86)
                          : colors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileGridPainter extends CustomPainter {
  const _ProfileGridPainter(this.accent);

  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = accent.withValues(alpha: 0.04)
      ..strokeWidth = 1;
    for (double x = 0; x <= size.width; x += 30) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y <= size.height; y += 30) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ProfileGridPainter oldDelegate) =>
      oldDelegate.accent != accent;
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.child});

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

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, this.trailing});

  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Row(
      children: [
        Expanded(
          child: Text(
            title.toUpperCase(),
            style: GymTypography.display(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.2,
              color: colors.muted,
            ),
          ),
        ),
        if (trailing != null)
          Text(
            trailing!,
            style: GymTypography.body(fontSize: 12, color: colors.accent),
          ),
      ],
    );
  }
}

class _MetricChip extends StatelessWidget {
  const _MetricChip({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.hairline),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: GymTypography.display(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: colors.text,
              ),
            ),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: GymTypography.body(fontSize: 12, color: colors.muted),
          ),
        ],
      ),
    );
  }
}

class _RecordRow extends StatelessWidget {
  const _RecordRow({
    required this.name,
    required this.value,
    required this.date,
  });

  final String name;
  final String value;
  final String date;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.track)),
      ),
      child: Row(
        children: [
          Icon(Icons.emoji_events_outlined, size: 18, color: colors.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              name,
              style: GymTypography.display(fontSize: 14, color: colors.text),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                value,
                style: GymTypography.display(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: colors.accent,
                ),
              ),
              Text(
                date,
                style: GymTypography.body(fontSize: 10, color: colors.muted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ThemeButton extends StatelessWidget {
  const _ThemeButton({
    required this.mode,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final ThemeMode mode;
  final String label;
  final IconData icon;
  final bool selected;
  final ValueChanged<ThemeMode> onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final foreground = selected ? colors.accent : colors.muted;
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= 1.4;
    return Semantics(
      button: true,
      container: true,
      excludeSemantics: true,
      selected: selected,
      label: '$label theme',
      child: InkWell(
        onTap: () => onTap(mode),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? colors.accent.withValues(alpha: 0.10)
                : colors.fill,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? colors.accent : colors.hairline,
            ),
          ),
          child: stacked
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 16, color: foreground),
                    const SizedBox(height: 4),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      style: GymTypography.display(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: foreground,
                      ),
                    ),
                  ],
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 16, color: foreground),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        label,
                        overflow: TextOverflow.ellipsis,
                        style: GymTypography.display(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: foreground,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _GoalRow extends StatelessWidget {
  const _GoalRow({
    required this.goal,
    required this.loaded,
    required this.onEdit,
  });

  final String? goal;
  final bool loaded;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final savedGoal = goal?.trim();
    final hasGoal = savedGoal != null && savedGoal.isNotEmpty;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                !loaded
                    ? 'Goal unavailable'
                    : hasGoal
                    ? savedGoal
                    : 'No training goal set',
                style: GymTypography.display(fontSize: 14, color: colors.text),
              ),
              const SizedBox(height: 6),
              Text(
                hasGoal
                    ? 'Saved to your profile'
                    : 'Add a goal in your profile',
                style: GymTypography.body(fontSize: 10, color: colors.muted),
              ),
            ],
          ),
        ),
        if (onEdit != null)
          TextButton(
            onPressed: onEdit,
            child: Text(
              hasGoal ? 'EDIT' : 'ADD',
              style: GymTypography.display(fontSize: 11, color: colors.accent),
            ),
          ),
      ],
    );
  }
}

class _EditProfileSheet extends StatefulWidget {
  const _EditProfileSheet({
    required this.profile,
    required this.themeMode,
    required this.initialImperial,
    required this.onSave,
    this.onUnitPreferenceChanged,
  });

  final Map<String, dynamic> profile;
  final ThemeMode themeMode;
  final bool initialImperial;
  final ValueChanged<bool>? onUnitPreferenceChanged;
  final Future<Map<String, dynamic>> Function(Map<String, Object?> payload)
  onSave;

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  late final TextEditingController _name;
  late final TextEditingController _age;
  late final TextEditingController _height;
  late final TextEditingController _heightInches;
  late final TextEditingController _weight;
  late String _heightUnit;
  late String _weightUnit;
  bool? _selectedImperial;
  String? _sex;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final profile = widget.profile;
    _name = TextEditingController(
      text: profile['displayName'] as String? ?? '',
    );
    _age = TextEditingController(text: '${profile['age'] ?? ''}');
    final imperial = widget.initialImperial;
    _heightUnit = imperial ? 'ft' : 'cm';
    _weightUnit = imperial ? 'lb' : 'kg';
    final heightCm = profile['heightCm'] as num?;
    final totalInches = heightCm == null ? null : (heightCm / 2.54).round();
    _height = TextEditingController(
      text: heightCm == null
          ? ''
          : (imperial ? '${totalInches! ~/ 12}' : heightCm.toString()),
    );
    _heightInches = TextEditingController(
      text: totalInches == null ? '' : '${totalInches % 12}',
    );
    final weightKg = profile['weightKg'] as num?;
    _weight = TextEditingController(
      text: weightKg == null
          ? ''
          : (imperial
                ? '${(weightKg * 2.20462).round()}'
                : weightKg.toString()),
    );
    final rawSex = sexIdFromBackend(profile['sex'] as String?);
    _sex = rawSex.isEmpty ? null : rawSex;
  }

  @override
  void dispose() {
    _name.dispose();
    _age.dispose();
    _height.dispose();
    _heightInches.dispose();
    _weight.dispose();
    super.dispose();
  }

  void _changeHeightUnit(String unit) {
    if (unit == _heightUnit) return;
    final height = double.tryParse(_height.text.trim());
    if (unit == 'ft') {
      final totalInches = height == null ? null : (height / 2.54).round();
      _height.text = totalInches == null ? '' : '${totalInches ~/ 12}';
      _heightInches.text = totalInches == null ? '' : '${totalInches % 12}';
    } else {
      final feet = int.tryParse(_height.text.trim());
      final inchesInput = _heightInches.text.trim();
      final inches = inchesInput.isEmpty ? 0 : int.tryParse(inchesInput);
      _height.text =
          feet == null || inches == null || inches < 0 || inches >= 12
          ? ''
          : cmFromFeetAndInches(feet, inches).toString();
    }
    _selectedImperial = unit == 'ft';
    setState(() => _heightUnit = unit);
  }

  void _changeWeightUnit(String unit) {
    if (unit == _weightUnit) return;
    final value = double.tryParse(_weight.text.trim());
    _weight.text = value == null
        ? ''
        : (unit == 'lb'
              ? '${(value * 2.20462).round()}'
              : '${((value / 2.20462) * 10).round() / 10}');
    _selectedImperial = unit == 'lb';
    setState(() => _weightUnit = unit);
  }

  Future<void> _submit() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final parsedAge = _age.text.trim().isEmpty
        ? null
        : int.tryParse(_age.text.trim());
    final heightInput = _height.text.trim();
    final inchesInput = _heightInches.text.trim();
    double? parsedHeight;
    if (heightInput.isNotEmpty) {
      if (_heightUnit == 'cm') {
        parsedHeight = double.tryParse(heightInput);
      } else {
        final feet = int.tryParse(heightInput);
        final inches = inchesInput.isEmpty ? 0 : int.tryParse(inchesInput);
        if (feet != null && inches != null && inches >= 0 && inches < 12) {
          parsedHeight = cmFromFeetAndInches(feet, inches);
        }
      }
    }
    final weightInput = _weight.text.trim();
    final inputWeight = double.tryParse(weightInput);
    final parsedWeight = inputWeight == null
        ? null
        : _weightUnit == 'kg'
        ? inputWeight
        : ((inputWeight / 2.20462) * 10).round() / 10;
    if (_name.text.trim().isEmpty ||
        (_age.text.trim().isNotEmpty &&
            (parsedAge == null || parsedAge < 16 || parsedAge > 120)) ||
        (heightInput.isNotEmpty &&
            (parsedHeight == null ||
                parsedHeight <= 0 ||
                parsedHeight > 300)) ||
        (_heightUnit == 'ft' &&
            heightInput.isEmpty &&
            inchesInput.isNotEmpty) ||
        (weightInput.isNotEmpty &&
            (parsedWeight == null ||
                parsedWeight <= 0 ||
                parsedWeight > 500))) {
      setState(
        () => _error = 'Check the name, age, height, and weight values.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await widget.onSave({
        'displayName': _name.text.trim(),
        'age': parsedAge,
        if (_sex != null) 'sex': _sex,
        'heightCm': parsedHeight,
        'weightKg': parsedWeight,
        'themePreference': themeModeToBackend(widget.themeMode),
      });
      if (!mounted) return;
      if (_selectedImperial != null) {
        widget.onUnitPreferenceChanged?.call(_selectedImperial!);
      }
      Navigator.pop(context, saved);
    } catch (error) {
      if (!mounted) return;
      var message = 'Could not save profile. Try again.';
      if (error is DioException) {
        final data = error.response?.data;
        if (data is Map) {
          final backendError = data['error'];
          if (backendError is String && backendError.trim().isNotEmpty) {
            message = backendError.trim();
          }
        }
      }
      setState(() {
        _saving = false;
        _error = message;
      });
    }
  }

  InputDecoration _fieldDecoration(String label, IconData icon) {
    final colors = context.gym;
    return InputDecoration(
      labelText: label,
      labelStyle: GymTypography.body(fontSize: 12, color: colors.muted),
      floatingLabelStyle: GymTypography.body(
        fontSize: 12,
        color: colors.accent,
      ),
      prefixIcon: Icon(icon, size: 19, color: colors.muted),
      filled: true,
      fillColor: colors.fill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(color: colors.hairline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(color: colors.accent, width: 1.5),
      ),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
    );
  }

  Widget _textField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    Key? key,
    int? maxLength,
    TextInputType? keyboardType,
  }) => TextField(
    key: key,
    controller: controller,
    maxLength: maxLength,
    keyboardType: keyboardType,
    style: GymTypography.body(fontSize: 14, color: context.gym.text),
    decoration: _fieldDecoration(label, icon),
  );

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(12, 14, 18, 14),
              decoration: BoxDecoration(
                color: colors.background,
                border: Border(bottom: BorderSide(color: colors.hairline)),
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Back to profile',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.arrow_back, color: colors.text),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'EDIT PROFILE',
                      style: GymTypography.display(
                        fontSize: 21,
                        color: colors.text,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _ProfileCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const _SectionHeading(title: 'Account Details'),
                          const SizedBox(height: 16),
                          _textField(
                            key: const ValueKey('edit-profile-name'),
                            controller: _name,
                            label: 'Display name',
                            icon: Icons.badge_outlined,
                            maxLength: 120,
                          ),
                          const SizedBox(height: 12),
                          _textField(
                            key: const ValueKey('edit-profile-age'),
                            controller: _age,
                            label: 'Age',
                            icon: Icons.cake_outlined,
                            keyboardType: TextInputType.number,
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            key: const ValueKey('edit-profile-sex'),
                            initialValue: _sex,
                            style: GymTypography.body(
                              fontSize: 14,
                              color: colors.text,
                            ),
                            dropdownColor: colors.card,
                            decoration: _fieldDecoration(
                              'Sex (Body map view)',
                              Icons.person_outline,
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'male',
                                child: Text('Male'),
                              ),
                              DropdownMenuItem(
                                value: 'female',
                                child: Text('Female'),
                              ),
                            ],
                            onChanged: (value) => setState(() => _sex = value),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _ProfileCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const _SectionHeading(title: 'Body Metrics'),
                          const SizedBox(height: 14),
                          _EditUnitHeading(
                            label: 'HEIGHT',
                            toggle: InlineUnitToggle(
                              values: const ['cm', 'ft'],
                              selected: _heightUnit,
                              onSelected: _changeHeightUnit,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _textField(
                                  key: const ValueKey('edit-profile-height'),
                                  controller: _height,
                                  label: _heightUnit == 'cm'
                                      ? 'Height cm'
                                      : 'Feet',
                                  icon: Icons.height,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                ),
                              ),
                              if (_heightUnit == 'ft') ...[
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _textField(
                                    key: const ValueKey(
                                      'edit-profile-height-inches',
                                    ),
                                    controller: _heightInches,
                                    label: 'Inches',
                                    icon: Icons.straighten,
                                    keyboardType: TextInputType.number,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 18),
                          _EditUnitHeading(
                            label: 'WEIGHT',
                            toggle: InlineUnitToggle(
                              values: const ['kg', 'lb'],
                              selected: _weightUnit,
                              onSelected: _changeWeightUnit,
                            ),
                          ),
                          const SizedBox(height: 10),
                          _textField(
                            key: const ValueKey('edit-profile-weight'),
                            controller: _weight,
                            label: 'Weight $_weightUnit',
                            icon: Icons.monitor_weight_outlined,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _ProfileCard(
                      child: Row(
                        children: [
                          Icon(
                            Icons.tune_outlined,
                            size: 18,
                            color: colors.muted,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Edit training goals, experience, equipment, and reminders in Goals & Preferences.',
                              style: GymTypography.body(
                                fontSize: 12,
                                color: colors.muted,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      _ProfileCard(
                        child: Row(
                          children: [
                            Icon(Icons.error_outline, color: colors.accent),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _error!,
                                style: GymTypography.body(
                                  fontSize: 12,
                                  color: colors.accent,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    FilledButton(
                      key: const ValueKey('edit-profile-save'),
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.accent,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 52),
                        shape: const StadiumBorder(),
                      ),
                      onPressed: _saving ? null : _submit,
                      child: Text(
                        _saving ? 'SAVING…' : 'SAVE PROFILE',
                        style: GymTypography.display(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: .8,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditUnitHeading extends StatelessWidget {
  const _EditUnitHeading({required this.label, required this.toggle});

  final String label;
  final Widget toggle;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: 8,
      children: [
        Text(
          label,
          style: GymTypography.display(
            fontSize: 12,
            letterSpacing: 1.2,
            color: colors.muted,
          ),
        ),
        toggle,
      ],
    );
  }
}

class _SignOutSheet extends StatelessWidget {
  const _SignOutSheet();

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final stackedActions = MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    final cancelButton = OutlinedButton(
      key: const ValueKey('sign-out-sheet-cancel'),
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.text,
        side: BorderSide(color: colors.hairline),
        shape: const StadiumBorder(),
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
      onPressed: () => Navigator.of(context).pop(false),
      child: Text(
        'CANCEL',
        style: GymTypography.display(
          fontSize: 13,
          color: colors.text,
          letterSpacing: .8,
        ),
      ),
    );
    final confirmButton = FilledButton(
      key: const ValueKey('sign-out-sheet-confirm'),
      style: FilledButton.styleFrom(
        backgroundColor: colors.accent,
        foregroundColor: Colors.white,
        shape: const StadiumBorder(),
        elevation: 0,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
      onPressed: () => Navigator.of(context).pop(true),
      child: Text(
        'SIGN OUT',
        style: GymTypography.display(
          fontSize: 13,
          color: Colors.white,
          letterSpacing: .8,
        ),
      ),
    );

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          18,
          18,
          18,
          MediaQuery.viewInsetsOf(context).bottom + 18,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: colors.hairline,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: colors.accent.withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: colors.accent.withValues(alpha: .24),
                      ),
                    ),
                    child: Icon(
                      Icons.logout_rounded,
                      size: 19,
                      color: colors.accent,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(
                      'SIGN OUT',
                      key: const ValueKey('sign-out-sheet-title'),
                      style: GymTypography.display(
                        fontSize: 18,
                        color: colors.text,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colors.card,
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(color: colors.hairline),
                ),
                child: Text(
                  'Unsynchronized drafts and queued writes for this account will be deleted.',
                  style: GymTypography.body(
                    fontSize: 12,
                    color: colors.text,
                    height: 1.45,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (stackedActions)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    cancelButton,
                    const SizedBox(height: 10),
                    confirmButton,
                  ],
                )
              else
                Row(
                  children: [
                    Expanded(child: cancelButton),
                    const SizedBox(width: 10),
                    Expanded(child: confirmButton),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeleteAccountSheet extends StatefulWidget {
  const _DeleteAccountSheet({
    required this.requiresPassword,
    required this.onConfirmDelete,
  });

  final bool requiresPassword;
  final Future<AccountDeletionResult> Function({String? password})
  onConfirmDelete;

  @override
  State<_DeleteAccountSheet> createState() => _DeleteAccountSheetState();
}

class _DeleteAccountSheetState extends State<_DeleteAccountSheet> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _deleting = false;
  String? _error;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (widget.requiresPassword &&
        !(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _deleting = true;
      _error = null;
    });

    final result = await widget.onConfirmDelete(
      password: widget.requiresPassword ? _passwordController.text : null,
    );

    if (!mounted) {
      return;
    }

    if (result.succeeded) {
      Navigator.of(context).pop();
      return;
    }

    setState(() {
      _deleting = false;
      _error = result.cancelled ? null : result.errorMessage;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final errorColor = Theme.of(context).colorScheme.error;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          18,
          18,
          18,
          MediaQuery.viewInsetsOf(context).bottom + 18,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: colors.hairline,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: errorColor.withValues(alpha: .1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: errorColor.withValues(alpha: .24),
                        ),
                      ),
                      child: Icon(
                        Icons.delete_forever_outlined,
                        size: 19,
                        color: errorColor,
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Text(
                        'DELETE ACCOUNT',
                        key: const ValueKey('delete-account-sheet-title'),
                        style: GymTypography.display(
                          fontSize: 18,
                          color: errorColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colors.card,
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(color: colors.hairline),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'This permanently deletes your profile, avatar, workouts, PRs, programs, schedules, transformation photos, AI coach chats, friends, and login credentials.',
                        style: GymTypography.body(
                          fontSize: 12,
                          color: colors.text,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'This action cannot be undone.',
                        style: GymTypography.body(
                          fontSize: 11,
                          color: colors.muted,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (widget.requiresPassword) ...[
                  AuthField(
                    fieldKey: const ValueKey('delete-account-password-field'),
                    label: 'ENTER YOUR PASSWORD TO CONFIRM',
                    hint: 'Password',
                    icon: Icons.lock_outline,
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    autocorrect: false,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) {
                      if (!_deleting) {
                        _submit();
                      }
                    },
                    validator: (value) {
                      if ((value ?? '').isEmpty) {
                        return 'Enter your password to confirm deletion.';
                      }
                      return null;
                    },
                    suffix: IconButton(
                      tooltip: _obscurePassword
                          ? 'Show password'
                          : 'Hide password',
                      onPressed: _deleting
                          ? null
                          : () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ] else ...[
                  Text(
                    'Verify your Google account to permanently delete your GymVia account.',
                    style: GymTypography.body(
                      fontSize: 12,
                      color: colors.muted,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (_error != null) ...[
                  Container(
                    key: const ValueKey('delete-account-error-banner'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: errorColor.withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: errorColor.withValues(alpha: .35),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.error_outline, size: 18, color: errorColor),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _error!,
                            style: GymTypography.body(
                              fontSize: 12,
                              color: errorColor,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Builder(
                  builder: (context) {
                    final stackedActions =
                        MediaQuery.textScalerOf(context).scale(1) >= 1.5;
                    final cancelButton = OutlinedButton(
                      key: const ValueKey('delete-account-cancel'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colors.text,
                        side: BorderSide(color: colors.hairline),
                        shape: const StadiumBorder(),
                        minimumSize: const Size(0, 48),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                      onPressed: _deleting
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: Text(
                        'CANCEL',
                        textAlign: TextAlign.center,
                        style: GymTypography.display(
                          fontSize: 13,
                          color: colors.text,
                          letterSpacing: .8,
                        ),
                      ),
                    );
                    final confirmButton = FilledButton(
                      key: const ValueKey('delete-account-confirm'),
                      style: FilledButton.styleFrom(
                        backgroundColor: errorColor,
                        foregroundColor: Colors.white,
                        shape: const StadiumBorder(),
                        elevation: 0,
                        minimumSize: const Size(0, 48),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                      onPressed: _deleting ? null : _submit,
                      child: Text(
                        _deleting
                            ? 'DELETING…'
                            : widget.requiresPassword
                            ? 'DELETE ACCOUNT'
                            : 'VERIFY WITH GOOGLE',
                        textAlign: TextAlign.center,
                        style: GymTypography.display(
                          fontSize: 13,
                          color: Colors.white,
                          letterSpacing: .8,
                        ),
                      ),
                    );
                    if (stackedActions) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          cancelButton,
                          const SizedBox(height: 10),
                          confirmButton,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: cancelButton),
                        const SizedBox(width: 10),
                        Expanded(child: confirmButton),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
