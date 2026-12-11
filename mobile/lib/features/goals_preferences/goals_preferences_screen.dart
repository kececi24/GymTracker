import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/gym_theme.dart';
import '../../core/theme/gym_typography.dart';
import '../../core/widgets/ai_request_sheet.dart';
import '../onboarding/data/onboarding_options.dart';
import '../onboarding/presentation/widgets/onboarding_widgets.dart';
import 'goals_preferences_models.dart';
import 'goals_preferences_repository.dart';
import 'privacy_access_scene.dart';

class GoalsPreferencesScreen extends ConsumerStatefulWidget {
  const GoalsPreferencesScreen({super.key});

  @override
  ConsumerState<GoalsPreferencesScreen> createState() =>
      _GoalsPreferencesScreenState();
}

class _GoalsPreferencesScreenState
    extends ConsumerState<GoalsPreferencesScreen> {
  UserPreferences? _preferences;
  List<UserGoal> _goals = const [];
  bool _loading = true;
  bool _savingPrefs = false;
  String? _error;
  String? _notice;

  String _experienceId = '';
  Set<String> _equipmentIds = <String>{};
  Set<String> _styleIds = <String>{};
  bool _remindersEnabled = true;
  int _reminderLeadMinutes = 30;
  final _timezoneController = TextEditingController(text: 'UTC');

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _timezoneController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(goalsPreferencesRepositoryProvider);
      final results = await Future.wait([
        repo.loadPreferences(),
        repo.listGoals(),
      ]);
      final prefs = results[0] as UserPreferences;
      final goals = results[1] as List<UserGoal>;
      if (!mounted) return;
      setState(() {
        _preferences = prefs;
        _goals = goals;
        _experienceId = experienceIdFromBackend(prefs.experienceLevel);
        _equipmentIds = equipmentIdsFromBackend(prefs.availableEquipment);
        _styleIds = trainingStyleIdsFromBackend(prefs.preferredTrainingStyles);
        _remindersEnabled = prefs.workoutRemindersEnabled;
        _reminderLeadMinutes =
            const [15, 30, 60].contains(prefs.defaultReminderLeadMinutes)
            ? prefs.defaultReminderLeadMinutes
            : 30;
        _timezoneController.text = prefs.displayTimezone;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error =
            'Could not load goals and preferences. Check your connection and retry.';
      });
    }
  }

  Future<void> _saveTrainingAndNotificationPreferences() async {
    final timezone = _timezoneController.text.trim();
    if (timezone.length > 64) {
      setState(
        () => _notice = 'Display timezone must not exceed 64 characters.',
      );
      return;
    }
    setState(() {
      _savingPrefs = true;
      _notice = null;
    });
    try {
      final saved = await ref
          .read(goalsPreferencesRepositoryProvider)
          .updatePreferences({
            if (_experienceId.isNotEmpty)
              'experienceLevel': experienceLevelForId(_experienceId),
            'availableEquipment': equipmentBackendValue(_equipmentIds),
            'preferredTrainingStyles': trainingStylesBackendValue(_styleIds),
            'workoutRemindersEnabled': _remindersEnabled,
            'defaultReminderLeadMinutes': _remindersEnabled
                ? _reminderLeadMinutes
                : 0,
            'displayTimezone': timezone.isEmpty ? 'UTC' : timezone,
          });
      if (!mounted) return;
      setState(() {
        _preferences = saved;
        _savingPrefs = false;
        _notice = 'Preferences saved.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _savingPrefs = false;
        _notice =
            'Could not save preferences. Please check your timezone and retry.';
      });
    }
  }

  Future<void> _suggestGoalWithAi() async {
    final suggestion = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.gym.background,
      builder: (_) => AiRequestSheet(
        key: const ValueKey('ai-goal-suggestion-sheet'),
        title: 'AI GOAL SUGGESTION',
        request: (cancelToken) => ref
            .read(goalsPreferencesRepositoryProvider)
            .suggestGoal(cancelToken: cancelToken),
        acceptLabel: 'REVIEW & EDIT',
        helperText:
            'AI output is a proposal. Nothing is saved until you review and confirm it.',
        manualFallbackMessage: 'You can still add or edit a manual goal.',
      ),
    );
    if (!mounted || suggestion == null || suggestion.isEmpty) return;
    await _openGoalEditor(initialTitle: suggestion, aiSuggestion: true);
  }

  Future<void> _openGoalEditor({
    UserGoal? existing,
    String? initialTitle,
    bool aiSuggestion = false,
  }) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.gym.background,
      builder: (_) => _GoalEditorSheet(
        existing: existing,
        initialTitle: initialTitle,
        aiSuggestion: aiSuggestion,
        defaultPrimary: existing?.isPrimary ?? _goals.isEmpty,
        onSave:
            ({
              required GoalType goalType,
              required String title,
              required String targetMetric,
              required bool isPrimary,
            }) async {
              final repo = ref.read(goalsPreferencesRepositoryProvider);
              if (existing == null) {
                await repo.createGoal(
                  goalType: goalType,
                  title: title,
                  targetMetric: targetMetric,
                  isPrimary: isPrimary,
                );
              } else {
                await repo.updateGoal(
                  goalId: existing.id,
                  goalType: goalType,
                  title: title,
                  targetMetric: targetMetric,
                  isPrimary: isPrimary,
                  isActive: existing.isActive,
                );
              }
            },
      ),
    );
    if (saved == true) {
      await _load();
    }
  }

  Future<void> _deleteGoal(UserGoal goal) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete goal?'),
        content: Text('Remove "${goal.title}" from your goals?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(goalsPreferencesRepositoryProvider).deleteGoal(goal.id);
      await _load();
    } catch (_) {
      if (mounted) {
        setState(() => _notice = 'Could not delete goal. Please try again.');
      }
    }
  }

  Future<void> _openPrivacyScene() async {
    final prefs = _preferences;
    final updated = await Navigator.of(context).push<UserPreferences>(
      MaterialPageRoute(
        builder: (_) => PrivacyAccessScreen(
          initialAllowTracking: prefs?.allowTracking ?? false,
          initialAllowFriendRequests: prefs?.allowFriendRequests ?? true,
          initialAllowWorkoutSharing: prefs?.allowWorkoutSharing ?? false,
        ),
      ),
    );
    if (updated != null && mounted) {
      setState(() {
        _preferences = updated;
        _notice = 'Privacy preferences updated.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Scaffold(
      key: const ValueKey('goals-preferences-screen'),
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(
          'GOALS & PREFERENCES',
          style: GymTypography.display(fontSize: 18, color: colors.text),
        ),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: GymTypography.body(color: colors.muted),
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: _load,
                        child: const Text('RETRY'),
                      ),
                    ],
                  ),
                ),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                children: [
                  if (_notice != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        _notice!,
                        style: GymTypography.body(
                          color: colors.accent,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  _SectionCard(
                    title: 'MANUAL TRAINING GOALS',
                    trailing: TextButton.icon(
                      key: const ValueKey('add-goal-button'),
                      onPressed: () => _openGoalEditor(),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Add'),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        OutlinedButton.icon(
                          key: const ValueKey('suggest-goal-button'),
                          onPressed: _suggestGoalWithAi,
                          icon: const Icon(Icons.auto_awesome, size: 18),
                          label: const Text('SUGGEST WITH AI'),
                        ),
                        const SizedBox(height: 10),
                        if (_goals.isEmpty)
                          Text(
                            'No manual goals yet. Add a Strength, Hypertrophy, or Endurance goal.',
                            style: GymTypography.body(
                              color: colors.muted,
                              fontSize: 12.5,
                            ),
                          ),
                        for (final goal in _goals) ...[
                          Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: colors.fill,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: goal.isPrimary
                                    ? colors.accent
                                    : colors.hairline,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  goalTypeOptionFor(
                                    goal.goalType.apiValue,
                                  ).icon,
                                  color: goal.isPrimary
                                      ? colors.accent
                                      : colors.text,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        goal.title,
                                        style: GymTypography.body(
                                          color: colors.text,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      Text(
                                        [
                                          goal.goalType.apiValue,
                                          if (goal.isPrimary) 'Primary',
                                          if (goal.targetMetric != null &&
                                              goal.targetMetric!.isNotEmpty)
                                            goal.targetMetric!,
                                        ].join(' · '),
                                        style: GymTypography.body(
                                          color: colors.muted,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Edit goal',
                                  onPressed: () =>
                                      _openGoalEditor(existing: goal),
                                  icon: Icon(
                                    Icons.edit_outlined,
                                    color: colors.text,
                                    size: 19,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Delete goal',
                                  onPressed: () => _deleteGoal(goal),
                                  icon: Icon(
                                    Icons.delete_outline,
                                    color: colors.muted,
                                    size: 19,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _SectionCard(
                    title: 'TRAINING & REMINDER PREFERENCES',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'EXPERIENCE LEVEL',
                          style: onboardingLabelStyle(context, 1.0),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: experienceLevels.map((level) {
                            final active = _experienceId == level.id;
                            return ChoiceChip(
                              avatar: Icon(level.icon, size: 16),
                              label: Text(level.title),
                              selected: active,
                              onSelected: (_) =>
                                  setState(() => _experienceId = level.id),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'AVAILABLE EQUIPMENT',
                          style: onboardingLabelStyle(context, 1.0),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: equipmentOptions.map((item) {
                            final active = _equipmentIds.contains(item.id);
                            return FilterChip(
                              avatar: Icon(item.icon, size: 16),
                              label: Text(item.title),
                              selected: active,
                              onSelected: (selected) => setState(() {
                                if (selected) {
                                  _equipmentIds.add(item.id);
                                } else {
                                  _equipmentIds.remove(item.id);
                                }
                              }),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'TRAINING STYLES (OPTIONAL, UP TO 3)',
                          style: onboardingLabelStyle(context, 1.0),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: exercisePreferenceOptions.map((item) {
                            final active = _styleIds.contains(item.id);
                            final disabled = !active && _styleIds.length >= 3;
                            return FilterChip(
                              avatar: Icon(item.icon, size: 16),
                              label: Text(item.title),
                              selected: active,
                              onSelected: disabled
                                  ? null
                                  : (selected) => setState(() {
                                      if (selected) {
                                        _styleIds.add(item.id);
                                      } else {
                                        _styleIds.remove(item.id);
                                      }
                                    }),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 14),
                        SwitchListTile(
                          key: const ValueKey('prefs-reminders-switch'),
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Workout reminders'),
                          subtitle: Text(
                            _remindersEnabled
                                ? 'Default lead time: $_reminderLeadMinutes min before session'
                                : 'Reminders are turned off',
                          ),
                          value: _remindersEnabled,
                          onChanged: (value) =>
                              setState(() => _remindersEnabled = value),
                        ),
                        if (_remindersEnabled) ...[
                          const SizedBox(height: 6),
                          SegmentedButton<int>(
                            segments: const [
                              ButtonSegment(value: 15, label: Text('15 min')),
                              ButtonSegment(value: 30, label: Text('30 min')),
                              ButtonSegment(value: 60, label: Text('60 min')),
                            ],
                            selected: {_reminderLeadMinutes},
                            onSelectionChanged: (values) => setState(
                              () => _reminderLeadMinutes = values.first,
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        TextField(
                          controller: _timezoneController,
                          maxLength: 64,
                          decoration: const InputDecoration(
                            labelText: 'Display timezone',
                            hintText: 'e.g. Europe/Istanbul or UTC',
                          ),
                        ),
                        const SizedBox(height: 10),
                        FilledButton(
                          key: const ValueKey('save-preferences-button'),
                          onPressed: _savingPrefs
                              ? null
                              : _saveTrainingAndNotificationPreferences,
                          child: Text(
                            _savingPrefs ? 'SAVING…' : 'SAVE PREFERENCES',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _SectionCard(
                    title: 'PRIVACY & ACCESS',
                    child: ListTile(
                      key: const ValueKey('open-privacy-scene-tile'),
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.verified_user_outlined,
                        color: colors.accent,
                      ),
                      title: const Text('Manage privacy & tracking choices'),
                      subtitle: Text(
                        'Tracking: ${_preferences?.allowTracking == true ? 'Allowed' : 'Off'} · '
                        'Friend requests: ${_preferences?.allowFriendRequests == false ? 'Off' : 'On'} · '
                        'Sharing: ${_preferences?.allowWorkoutSharing == true ? 'On' : 'Off'}',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _openPrivacyScene,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Material(
      color: colors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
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
                ?trailing,
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

class _GoalEditorSheet extends StatefulWidget {
  const _GoalEditorSheet({
    required this.existing,
    required this.defaultPrimary,
    required this.onSave,
    this.initialTitle,
    this.aiSuggestion = false,
  });

  final UserGoal? existing;
  final String? initialTitle;
  final bool aiSuggestion;
  final bool defaultPrimary;
  final Future<void> Function({
    required GoalType goalType,
    required String title,
    required String targetMetric,
    required bool isPrimary,
  })
  onSave;

  @override
  State<_GoalEditorSheet> createState() => _GoalEditorSheetState();
}

class _GoalEditorSheetState extends State<_GoalEditorSheet> {
  late GoalType _selectedType = widget.existing?.goalType ?? GoalType.strength;
  late final TextEditingController _titleController = TextEditingController(
    text:
        widget.existing?.title ??
        widget.initialTitle ??
        goalTypeOptionFor(_selectedType.apiValue).defaultTemplate,
  );
  late final TextEditingController _targetController = TextEditingController(
    text: widget.existing?.targetMetric ?? '',
  );
  late bool _isPrimary = widget.defaultPrimary;
  late bool _userEditedTitle =
      widget.existing != null || widget.initialTitle != null;
  bool _saving = false;
  String? _formError;

  @override
  void dispose() {
    _titleController.dispose();
    _targetController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final title = _titleController.text.trim();
    if (title.isEmpty || title.length > 64) {
      setState(
        () => _formError = 'Enter a goal title between 1 and 64 characters.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _formError = null;
    });
    try {
      await widget.onSave(
        goalType: _selectedType,
        title: title,
        targetMetric: _targetController.text.trim(),
        isPrimary: _isPrimary,
      );
      if (!mounted) return;
      Navigator.pop<bool>(context, true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _formError = 'Could not save goal. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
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
              Text(
                widget.existing != null
                    ? 'EDIT MANUAL GOAL'
                    : widget.aiSuggestion
                    ? 'REVIEW AI GOAL SUGGESTION'
                    : 'ADD MANUAL GOAL',
                style: GymTypography.display(fontSize: 22, color: colors.text),
              ),
              if (widget.aiSuggestion) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.fill,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colors.accent),
                  ),
                  child: Text(
                    'AI suggestion — edit anything below. It is saved only when you tap SAVE GOAL.',
                    style: GymTypography.body(
                      color: colors.muted,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Text(
                'Choose a goal type — the template text below can be edited freely.',
                style: GymTypography.body(color: colors.muted, fontSize: 12),
              ),
              const SizedBox(height: 12),
              ...goalTypeOptions.map((option) {
                final type = GoalType.fromApi(option.apiType);
                final active = _selectedType == type;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SelectablePanel(
                    key: ValueKey('goal-type-${option.apiType.toLowerCase()}'),
                    selected: active,
                    onTap: () => setState(() {
                      _selectedType = type;
                      if (!_userEditedTitle) {
                        _titleController.text = option.defaultTemplate;
                      }
                    }),
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Icon(
                          option.icon,
                          color: active ? colors.accent : colors.text,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                option.title,
                                style: GymTypography.body(
                                  color: colors.text,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                ),
                              ),
                              Text(
                                option.description,
                                style: GymTypography.body(
                                  color: colors.muted,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 8),
              TextField(
                key: const ValueKey('goal-title-input'),
                controller: _titleController,
                maxLength: 64,
                onChanged: (_) => _userEditedTitle = true,
                decoration: const InputDecoration(
                  labelText: 'Goal description (editable template)',
                ),
              ),
              TextField(
                key: const ValueKey('goal-target-input'),
                controller: _targetController,
                maxLength: 120,
                decoration: InputDecoration(
                  labelText: 'Target (optional)',
                  hintText: goalTypeOptionFor(
                    _selectedType.apiValue,
                  ).targetHint,
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Primary goal'),
                subtitle: const Text(
                  'Used to guide AI planning and dashboard focus.',
                ),
                value: _isPrimary,
                onChanged: (value) => setState(() => _isPrimary = value),
              ),
              if (_formError != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    _formError!,
                    style: GymTypography.body(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
                ),
              FilledButton(
                key: const ValueKey('goal-save-button'),
                onPressed: _saving ? null : _submit,
                child: Text(_saving ? 'SAVING…' : 'SAVE GOAL'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
