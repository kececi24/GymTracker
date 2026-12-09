import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/gym_theme.dart';
import '../../core/theme/gym_typography.dart';
import '../../core/widgets/gym_action_card.dart';
import '../auth/auth_controller.dart';
import '../history/progress_repository.dart';
import '../onboarding/data/onboarding_options.dart';
import '../workouts/workout_repository.dart';
import 'profile_repository.dart';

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

class ProfilePageState extends ConsumerState<ProfilePage> {
  Map<String, dynamic>? _profile;
  ProgressData? _progress;
  Map<String, String> _exerciseNames = {};
  String? _notice;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final profile = await ref.read(profileRepositoryProvider).load();
      if (mounted) {
        setState(() {
          _profile = profile;
          _notice = null;
        });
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
    final profile = _profile;
    if (profile == null) return;
    final displayName = (profile['displayName'] as String? ?? '').trim();
    if (displayName.isEmpty) return;
    try {
      final saved = await ref.read(profileRepositoryProvider).save({
        'displayName': displayName,
        'age': profile['age'],
        'heightCm': profile['heightCm'],
        'weightKg': profile['weightKg'],
        'experienceLevel': profile['experienceLevel'],
        'primaryGoal': profile['primaryGoal'],
        'preferredTrainingStyles': profile['preferredTrainingStyles'],
        'availableEquipment': profile['availableEquipment'],
        'themePreference': themeModeToBackend(mode),
        'workoutRemindersEnabled': profile['workoutRemindersEnabled'],
        'defaultReminderLeadMinutes': profile['defaultReminderLeadMinutes'],
        'displayTimezone': profile['displayTimezone'] ?? 'UTC',
      });
      if (mounted) {
        setState(() => _profile = saved);
      }
    } catch (_) {
      // Theme stays active locally even if offline.
    }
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

  String _recordValue((double, DateTime, String) record) {
    final value = record.$1 == record.$1.roundToDouble()
        ? record.$1.toInt().toString()
        : record.$1.toString();
    return '$value ${record.$3}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final auth = ref.watch(authControllerProvider);
    return ColoredBox(
      color: colors.background,
      child: SafeArea(
        bottom: false,
        child: ListView(
          key: const Key('profile-screen'),
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            SizedBox(
              height: 200,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: dark
                              ? const [Color(0xFF0D0D1E), Color(0xFF080810)]
                              : const [Color(0xFFF7F7FB), Color(0xFFF3F3F7)],
                        ),
                      ),
                      child: CustomPaint(
                        painter: _ProfileGridPainter(colors.accent),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const SizedBox(height: 24),
                        Container(
                          width: 80,
                          height: 80,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: dark
                                ? colors.accent
                                : colors.accent.withValues(alpha: 0.14),
                            border: Border.all(color: colors.accent, width: 2),
                            boxShadow: [
                              BoxShadow(
                                color: colors.accent.withValues(
                                  alpha: dark ? 0.5 : 0.28,
                                ),
                                blurRadius: 28,
                              ),
                            ],
                          ),
                          child: Text(
                            _initials,
                            style: GymTypography.display(
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              color: dark ? Colors.white : colors.accent,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _displayName.toUpperCase(),
                          style: GymTypography.display(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: colors.text,
                          ),
                        ),
                        Text(
                          '${_profile?['experienceLevel'] ?? 'Athlete'} · $_memberSince',
                          style: GymTypography.body(
                            fontSize: 12,
                            color: colors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: _MetricChip(
                      value: '${_progress?.history.length ?? 0}',
                      label: 'Workouts',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MetricChip(value: '$_streak', label: 'Streak'),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MetricChip(
                      value:
                          '${_progress?.weeks.fold<double>(0, (n, w) => n + w.volumeKg).round() ?? 0}',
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
                        value: _recordValue(record.value),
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
              padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: _ProfileCard(
                child: Column(
                  children: [
                    const _SectionHeading(title: 'Training Goals'),
                    const SizedBox(height: 12),
                    _GoalRow(
                      goal: _profile?['primaryGoal'] as String?,
                      loaded: _profile != null,
                      onEdit: _profile == null ? null : _editProfile,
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
                      'Height',
                      _profile?['heightCm'] == null
                          ? '—'
                          : '${_profile?['heightCm']} cm',
                    ),
                    _profileValue(
                      'Weight',
                      _profile?['weightKg'] == null
                          ? '—'
                          : '${_profile?['weightKg']} kg',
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
          ],
        ),
      ),
    );
  }

  Widget _profileValue(String label, String value) {
    final colors = context.gym;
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
    final name = TextEditingController(
      text: profile['displayName'] as String? ?? '',
    );
    final age = TextEditingController(text: '${profile['age'] ?? ''}');
    final height = TextEditingController(text: '${profile['heightCm'] ?? ''}');
    final weight = TextEditingController(text: '${profile['weightKg'] ?? ''}');
    final goal = TextEditingController(
      text: profile['primaryGoal'] as String? ?? '',
    );
    final styles = TextEditingController(
      text: profile['preferredTrainingStyles'] as String? ?? '',
    );
    final equipment = TextEditingController(
      text: profile['availableEquipment'] as String? ?? '',
    );
    final timezone = TextEditingController(
      text: profile['displayTimezone'] as String? ?? 'UTC',
    );
    String? experience = profile['experienceLevel'] as String?;
    var remindersEnabled = profile['workoutRemindersEnabled'] as bool? ?? true;
    final rawLead = (profile['defaultReminderLeadMinutes'] as num?)?.round();
    var reminderLeadMinutes = const [15, 30, 60].contains(rawLead)
        ? rawLead!
        : 30;
    String? error;
    var saving = false;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.gym.background,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, update) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              18,
              18,
              MediaQuery.viewInsetsOf(sheetContext).bottom + 18,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'EDIT PROFILE',
                    style: GymTypography.display(
                      fontSize: 22,
                      color: sheetContext.gym.text,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: name,
                    maxLength: 120,
                    decoration: const InputDecoration(
                      labelText: 'Display name',
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: age,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Age'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: height,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Height cm',
                          ),
                        ),
                      ),
                    ],
                  ),
                  TextField(
                    controller: weight,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: 'Weight kg'),
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: experience,
                    decoration: const InputDecoration(labelText: 'Experience'),
                    items: const [
                      DropdownMenuItem(
                        value: 'Beginner',
                        child: Text('Beginner'),
                      ),
                      DropdownMenuItem(
                        value: 'Intermediate',
                        child: Text('Intermediate'),
                      ),
                      DropdownMenuItem(
                        value: 'Advanced',
                        child: Text('Advanced'),
                      ),
                    ],
                    onChanged: (value) => update(() => experience = value),
                  ),
                  TextField(
                    controller: goal,
                    decoration: const InputDecoration(
                      labelText: 'Primary goal',
                    ),
                  ),
                  TextField(
                    controller: styles,
                    maxLength: 256,
                    decoration: const InputDecoration(
                      labelText: 'Preferred training styles',
                    ),
                  ),
                  TextField(
                    controller: equipment,
                    decoration: const InputDecoration(
                      labelText: 'Available equipment',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Workout reminders'),
                    value: remindersEnabled,
                    onChanged: (value) =>
                        update(() => remindersEnabled = value),
                  ),
                  if (remindersEnabled)
                    DropdownButtonFormField<int>(
                      initialValue: reminderLeadMinutes,
                      decoration: const InputDecoration(
                        labelText: 'Remind me before',
                      ),
                      items: const [15, 30, 60]
                          .map(
                            (m) => DropdownMenuItem(
                              value: m,
                              child: Text('$m minutes'),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          update(() => reminderLeadMinutes = value);
                        }
                      },
                    ),
                  TextField(
                    controller: timezone,
                    maxLength: 64,
                    decoration: const InputDecoration(
                      labelText: 'Display timezone',
                    ),
                  ),
                  if (error != null)
                    Text(
                      error!,
                      style: GymTypography.body(color: sheetContext.gym.accent),
                    ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: saving
                        ? null
                        : () async {
                            final parsedAge = age.text.trim().isEmpty
                                ? null
                                : int.tryParse(age.text.trim());
                            final parsedHeight = height.text.trim().isEmpty
                                ? null
                                : double.tryParse(height.text.trim());
                            final parsedWeight = weight.text.trim().isEmpty
                                ? null
                                : double.tryParse(weight.text.trim());
                            if (name.text.trim().isEmpty ||
                                (age.text.trim().isNotEmpty &&
                                    (parsedAge == null ||
                                        parsedAge < 16 ||
                                        parsedAge > 120)) ||
                                (height.text.trim().isNotEmpty &&
                                    (parsedHeight == null ||
                                        parsedHeight <= 0 ||
                                        parsedHeight > 300)) ||
                                (weight.text.trim().isNotEmpty &&
                                    (parsedWeight == null ||
                                        parsedWeight <= 0 ||
                                        parsedWeight > 500))) {
                              update(
                                () => error =
                                    'Check the name, age, height, and weight values.',
                              );
                              return;
                            }
                            update(() {
                              saving = true;
                              error = null;
                            });
                            try {
                              final saved = await ref
                                  .read(profileRepositoryProvider)
                                  .save({
                                    'displayName': name.text.trim(),
                                    'age': parsedAge,
                                    'heightCm': parsedHeight,
                                    'weightKg': parsedWeight,
                                    'experienceLevel': experience,
                                    'primaryGoal': goal.text.trim(),
                                    'preferredTrainingStyles': styles.text
                                        .trim(),
                                    'availableEquipment': equipment.text.trim(),
                                    'themePreference': themeModeToBackend(
                                      widget.themeMode,
                                    ),
                                    'workoutRemindersEnabled': remindersEnabled,
                                    'defaultReminderLeadMinutes':
                                        remindersEnabled
                                        ? reminderLeadMinutes
                                        : 0,
                                    'displayTimezone':
                                        timezone.text.trim().isEmpty
                                        ? 'UTC'
                                        : timezone.text.trim(),
                                  });
                              if (!sheetContext.mounted) return;
                              Navigator.pop(sheetContext);
                              if (mounted) {
                                setState(() {
                                  _profile = saved;
                                  _notice = null;
                                });
                              }
                            } catch (_) {
                              update(() {
                                saving = false;
                                error = 'Could not save profile. Try again.';
                              });
                            }
                          },
                    child: Text(saving ? 'SAVING…' : 'SAVE PROFILE'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    name.dispose();
    age.dispose();
    height.dispose();
    weight.dispose();
    goal.dispose();
    styles.dispose();
    equipment.dispose();
    timezone.dispose();
  }

  Future<void> _confirmSignOut() async {
    final shouldSignOut = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
          'Unsynchronized drafts and queued writes for this account will be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sign out'),
          ),
        ],
      ),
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
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.hairline),
      ),
      child: child,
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
          Text(
            value,
            style: GymTypography.display(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: colors.text,
            ),
          ),
          Text(
            label,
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
    return InkWell(
      onTap: () => onTap(mode),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: selected ? colors.accent.withValues(alpha: 0.10) : colors.fill,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? colors.accent : colors.hairline),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: foreground),
            const SizedBox(width: 8),
            Text(
              label,
              style: GymTypography.display(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: foreground,
              ),
            ),
          ],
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
