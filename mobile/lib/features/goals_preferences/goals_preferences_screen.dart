import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/gym_theme.dart';
import '../../core/theme/gym_typography.dart';
import '../../core/widgets/ai_request_sheet.dart';
import '../onboarding/data/onboarding_options.dart';
import '../onboarding/presentation/widgets/onboarding_widgets.dart';
import 'goals_preferences_models.dart';
import 'goals_preferences_repository.dart';

String _extractApiError(Object error, String fallback) {
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map) {
      final backendError = data['error'];
      if (backendError is String && backendError.trim().isNotEmpty) {
        return backendError.trim();
      }
    }
  }
  return fallback;
}

InputDecoration _goalsFieldDecoration(
  BuildContext context, {
  required String label,
  required IconData icon,
  String? hint,
}) {
  final colors = context.gym;
  return InputDecoration(
    labelText: label,
    hintText: hint,
    labelStyle: GymTypography.body(fontSize: 12, color: colors.muted),
    floatingLabelStyle: GymTypography.body(fontSize: 12, color: colors.accent),
    hintStyle: GymTypography.body(fontSize: 13, color: colors.muted),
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

class GoalsPreferencesScreen extends ConsumerStatefulWidget {
  const GoalsPreferencesScreen({super.key});

  @override
  ConsumerState<GoalsPreferencesScreen> createState() =>
      _GoalsPreferencesScreenState();
}

class _GoalsPreferencesScreenState
    extends ConsumerState<GoalsPreferencesScreen> {
  List<UserGoal> _goals = const [];
  bool _loading = true;
  bool _savingPrefs = false;
  String? _error;
  String? _goalsNotice;
  bool _goalsNoticeIsError = false;
  String? _prefsNotice;
  bool _prefsNoticeIsError = false;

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
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _extractApiError(
          error,
          'Could not load goals and preferences. Check your connection and retry.',
        );
      });
    }
  }

  Future<void> _saveTrainingAndNotificationPreferences() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final timezone = _timezoneController.text.trim();
    if (timezone.length > 64) {
      setState(() {
        _prefsNotice = 'Display timezone must not exceed 64 characters.';
        _prefsNoticeIsError = true;
      });
      return;
    }
    setState(() {
      _savingPrefs = true;
      _prefsNotice = null;
      _prefsNoticeIsError = false;
    });
    try {
      await ref.read(goalsPreferencesRepositoryProvider).updatePreferences({
        if (_experienceId.isNotEmpty)
          'experienceLevel': experienceLevelForId(_experienceId),
        'availableEquipment': equipmentBackendValue(_equipmentIds),
        'preferredTrainingStyles': trainingStylesBackendValue(_styleIds),
        'workoutRemindersEnabled': _remindersEnabled,
        'defaultReminderLeadMinutes': _reminderLeadMinutes,
        'displayTimezone': timezone.isEmpty ? 'UTC' : timezone,
      });
      if (!mounted) return;
      setState(() {
        _savingPrefs = false;
        _prefsNotice = 'Preferences saved.';
        _prefsNoticeIsError = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _savingPrefs = false;
        _prefsNotice = _extractApiError(
          error,
          'Could not save preferences. Please check your timezone and retry.',
        );
        _prefsNoticeIsError = true;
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
        helperText: 'AI output is a proposal. Nothing is saved until you review and confirm it.',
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
      setState(() {
        _goalsNotice = existing == null ? 'Goal added.' : 'Goal updated.';
        _goalsNoticeIsError = false;
      });
      await _load();
    }
  }

  Future<void> _deleteGoal(UserGoal goal) async {
    final colors = context.gym;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: colors.hairline),
        ),
        scrollable: true,
        title: Text(
          'Delete goal?',
          style: GymTypography.display(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: colors.text,
          ),
        ),
        content: Text(
          'Remove "${goal.title}" from your goals?',
          style: GymTypography.body(fontSize: 13.5, color: colors.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancel',
              style: GymTypography.body(color: colors.muted),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: colors.accent,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Delete',
              style: GymTypography.display(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(goalsPreferencesRepositoryProvider).deleteGoal(goal.id);
      if (mounted) {
        setState(() {
          _goalsNotice = 'Goal deleted.';
          _goalsNoticeIsError = false;
        });
      }
      await _load();
    } catch (error) {
      if (mounted) {
        setState(() {
          _goalsNotice = _extractApiError(
            error,
            'Could not delete goal. Please try again.',
          );
          _goalsNoticeIsError = true;
        });
      }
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
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: colors.text,
        title: Text(
          'GOALS & PREFERENCES',
          style: GymTypography.display(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
            color: colors.text,
          ),
        ),
      ),
      body: SafeArea(
        child: _loading
            ? Center(child: CircularProgressIndicator(color: colors.accent))
            : _error != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: _SectionCard(
                    title: 'COULD NOT LOAD',
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: GymTypography.body(
                            color: colors.muted,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 14),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: colors.accent,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 48),
                            shape: const StadiumBorder(),
                          ),
                          onPressed: _load,
                          child: Text(
                            'RETRY',
                            style: GymTypography.display(
                              fontSize: 13,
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
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                children: [
                  _SectionCard(
                    title: 'MANUAL TRAINING GOALS',
                    trailing: TextButton.icon(
                      key: const ValueKey('add-goal-button'),
                      style: TextButton.styleFrom(
                        foregroundColor: colors.accent,
                        minimumSize: const Size(48, 48),
                      ),
                      onPressed: () => _openGoalEditor(),
                      icon: const Icon(Icons.add, size: 18),
                      label: Text(
                        'Add',
                        style: GymTypography.display(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: colors.accent,
                        ),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        OutlinedButton.icon(
                          key: const ValueKey('suggest-goal-button'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: colors.accent,
                            side: BorderSide(
                              color: colors.accent.withValues(alpha: 0.45),
                            ),
                            backgroundColor: colors.accent.withValues(
                              alpha: 0.08,
                            ),
                            minimumSize: const Size(0, 48),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(13),
                            ),
                          ),
                          onPressed: _suggestGoalWithAi,
                          icon: const Icon(Icons.auto_awesome, size: 18),
                          label: Text(
                            'SUGGEST WITH AI',
                            style: GymTypography.display(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: colors.accent,
                              letterSpacing: .8,
                            ),
                          ),
                        ),
                        if (_goalsNotice != null) ...[
                          const SizedBox(height: 10),
                          _InlineStatusBanner(
                            key: const ValueKey('goals-status-banner'),
                            message: _goalsNotice!,
                            isError: _goalsNoticeIsError,
                          ),
                        ],
                        const SizedBox(height: 12),
                        if (_goals.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: colors.fill,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(color: colors.hairline),
                            ),
                            child: Text(
                              'No manual goals yet. Add a training goal to guide your plan.',
                              style: GymTypography.body(
                                color: colors.muted,
                                fontSize: 12.5,
                                height: 1.4,
                              ),
                            ),
                          ),
                        for (final goal in _goals) ...[
                          Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                            decoration: BoxDecoration(
                              color: goal.isPrimary
                                  ? colors.accent.withValues(alpha: 0.08)
                                  : colors.fill,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: goal.isPrimary
                                    ? colors.accent.withValues(alpha: 0.55)
                                    : colors.hairline,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: goal.isPrimary
                                        ? colors.accent.withValues(alpha: 0.16)
                                        : colors.card,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: goal.isPrimary
                                          ? colors.accent.withValues(alpha: 0.4)
                                          : colors.hairline,
                                    ),
                                  ),
                                  child: Icon(
                                    goalTypeOptionFor(goal.goalType.apiValue)
                                        .icon,
                                    color: goal.isPrimary
                                        ? colors.accent
                                        : colors.text,
                                    size: 18,
                                  ),
                                ),
                                const SizedBox(width: 12),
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
                                      const SizedBox(height: 2),
                                      Text(
                                        [
                                          goal.goalType.displayLabel,
                                          if (goal.isPrimary) 'Primary',
                                          if (goal.targetMetric != null &&
                                              goal.targetMetric!.isNotEmpty)
                                            goal.targetMetric!,
                                        ].join(' · '),
                                        style: GymTypography.body(
                                          color: goal.isPrimary
                                              ? colors.accent
                                              : colors.muted,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Edit goal',
                                  constraints: const BoxConstraints(
                                    minWidth: 48,
                                    minHeight: 48,
                                  ),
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
                                  constraints: const BoxConstraints(
                                    minWidth: 48,
                                    minHeight: 48,
                                  ),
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
                              avatar: Icon(
                                level.icon,
                                size: 16,
                                color: active ? colors.accent : colors.muted,
                              ),
                              label: Text(
                                level.title,
                                style: GymTypography.body(
                                  fontSize: 12.5,
                                  fontWeight: active
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: active ? colors.accent : colors.text,
                                ),
                              ),
                              selected: active,
                              showCheckmark: false,
                              backgroundColor: colors.fill,
                              selectedColor: colors.accent.withValues(
                                alpha: 0.14,
                              ),
                              side: BorderSide(
                                color: active ? colors.accent : colors.hairline,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(11),
                              ),
                              onSelected: (_) =>
                                  setState(() => _experienceId = level.id),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 16),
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
                              avatar: Icon(
                                item.icon,
                                size: 16,
                                color: active ? colors.accent : colors.muted,
                              ),
                              label: Text(
                                item.title,
                                style: GymTypography.body(
                                  fontSize: 12.5,
                                  fontWeight: active
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: active ? colors.accent : colors.text,
                                ),
                              ),
                              selected: active,
                              showCheckmark: false,
                              backgroundColor: colors.fill,
                              selectedColor: colors.accent.withValues(
                                alpha: 0.14,
                              ),
                              side: BorderSide(
                                color: active ? colors.accent : colors.hairline,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(11),
                              ),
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
                        const SizedBox(height: 16),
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
                              avatar: Icon(
                                item.icon,
                                size: 16,
                                color: active
                                    ? colors.accent
                                    : disabled
                                    ? colors.muted.withValues(alpha: 0.5)
                                    : colors.muted,
                              ),
                              label: Text(
                                item.title,
                                style: GymTypography.body(
                                  fontSize: 12.5,
                                  fontWeight: active
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: active
                                      ? colors.accent
                                      : disabled
                                      ? colors.muted
                                      : colors.text,
                                ),
                              ),
                              selected: active,
                              showCheckmark: false,
                              backgroundColor: colors.fill,
                              disabledColor: colors.fill.withValues(alpha: 0.5),
                              selectedColor: colors.accent.withValues(
                                alpha: 0.14,
                              ),
                              side: BorderSide(
                                color: active ? colors.accent : colors.hairline,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(11),
                              ),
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
                        const SizedBox(height: 16),
                        Divider(height: 1, color: colors.hairline),
                        const SizedBox(height: 8),
                        SwitchListTile(
                          key: const ValueKey('prefs-reminders-switch'),
                          contentPadding: EdgeInsets.zero,
                          activeThumbColor: colors.accent,
                          title: Text(
                            'Workout reminders',
                            style: GymTypography.body(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: colors.text,
                            ),
                          ),
                          subtitle: Text(
                            _remindersEnabled
                                ? 'Default lead time: $_reminderLeadMinutes min before session'
                                : 'Reminders are turned off',
                            style: GymTypography.body(
                              fontSize: 12,
                              color: colors.muted,
                            ),
                          ),
                          value: _remindersEnabled,
                          onChanged: (value) =>
                              setState(() => _remindersEnabled = value),
                        ),
                        if (_remindersEnabled) ...[
                          const SizedBox(height: 8),
                          if (MediaQuery.textScalerOf(context).scale(1) >= 1.5)
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: const [15, 30, 60].map((minutes) {
                                final active = _reminderLeadMinutes == minutes;
                                return ChoiceChip(
                                  label: Text(
                                    '$minutes min',
                                    style: GymTypography.body(
                                      fontSize: 12.5,
                                      fontWeight: active
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: active
                                          ? colors.accent
                                          : colors.text,
                                    ),
                                  ),
                                  selected: active,
                                  showCheckmark: false,
                                  backgroundColor: colors.fill,
                                  selectedColor: colors.accent.withValues(
                                    alpha: 0.14,
                                  ),
                                  side: BorderSide(
                                    color: active
                                        ? colors.accent
                                        : colors.hairline,
                                  ),
                                  onSelected: (_) => setState(
                                    () => _reminderLeadMinutes = minutes,
                                  ),
                                );
                              }).toList(),
                            )
                          else
                            SegmentedButton<int>(
                              style: ButtonStyle(
                                backgroundColor:
                                    WidgetStateProperty.resolveWith((states) {
                                      if (states.contains(
                                        WidgetState.selected,
                                      )) {
                                        return colors.accent.withValues(
                                          alpha: 0.16,
                                        );
                                      }
                                      return colors.fill;
                                    }),
                                foregroundColor:
                                    WidgetStateProperty.resolveWith((states) {
                                      if (states.contains(
                                        WidgetState.selected,
                                      )) {
                                        return colors.accent;
                                      }
                                      return colors.text;
                                    }),
                                side: WidgetStatePropertyAll(
                                  BorderSide(color: colors.hairline),
                                ),
                              ),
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
                        const SizedBox(height: 16),
                        TextField(
                          controller: _timezoneController,
                          maxLength: 64,
                          style: GymTypography.body(
                            fontSize: 14,
                            color: colors.text,
                          ),
                          decoration: _goalsFieldDecoration(
                            context,
                            label: 'Display timezone',
                            icon: Icons.schedule_outlined,
                            hint: 'e.g. Europe/Istanbul or UTC',
                          ),
                        ),
                        if (_prefsNotice != null) ...[
                          const SizedBox(height: 12),
                          _InlineStatusBanner(
                            key: const ValueKey('prefs-status-banner'),
                            message: _prefsNotice!,
                            isError: _prefsNoticeIsError,
                          ),
                        ],
                        const SizedBox(height: 14),
                        FilledButton(
                          key: const ValueKey('save-preferences-button'),
                          style: FilledButton.styleFrom(
                            backgroundColor: colors.accent,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 52),
                            shape: const StadiumBorder(),
                          ),
                          onPressed: _savingPrefs
                              ? null
                              : _saveTrainingAndNotificationPreferences,
                          child: Text(
                            _savingPrefs ? 'SAVING…' : 'SAVE PREFERENCES',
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
                ],
              ),
      ),
    );
  }
}

class _InlineStatusBanner extends StatelessWidget {
  const _InlineStatusBanner({
    required this.message,
    required this.isError,
    super.key,
  });

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final tint = isError ? colors.accent : colors.green;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: tint.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: tint.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              size: 18,
              color: tint,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: GymTypography.body(
                  color: isError ? colors.accent : colors.text,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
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
    FocusManager.instance.primaryFocus?.unfocus();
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
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _formError = _extractApiError(
          error,
          'Could not save goal. Please try again.',
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          MediaQuery.viewInsetsOf(context).bottom + 18,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.existing != null
                        ? 'EDIT MANUAL GOAL'
                        : widget.aiSuggestion
                        ? 'REVIEW AI GOAL SUGGESTION'
                        : 'ADD MANUAL GOAL',
                    style: GymTypography.display(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                      color: colors.text,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close goal editor',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  onPressed: _saving
                      ? null
                      : () => Navigator.pop<bool>(context, false),
                  icon: Icon(Icons.close, color: colors.muted),
                ),
              ],
            ),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.aiSuggestion) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colors.accent.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: colors.accent.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Text(
                          'AI suggestion — edit anything below. It is saved only when you tap SAVE GOAL.',
                          style: GymTypography.body(
                            color: colors.text,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Text(
                      'Choose a goal type — the template text below can be edited freely.',
                      style: GymTypography.body(
                        color: colors.muted,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ...goalTypeOptions.map((option) {
                      final type = GoalType.fromApi(option.apiType);
                      final active = _selectedType == type;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: SelectablePanel(
                          key: ValueKey(
                            'goal-type-${option.apiType.toLowerCase()}',
                          ),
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
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: active
                                      ? colors.accent.withValues(alpha: 0.16)
                                      : colors.card,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  option.icon,
                                  color: active ? colors.accent : colors.text,
                                  size: 19,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      option.title,
                                      style: GymTypography.body(
                                        color: active
                                            ? colors.accent
                                            : colors.text,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    Text(
                                      option.description,
                                      style: GymTypography.body(
                                        color: colors.muted,
                                        fontSize: 11.5,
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
                    const SizedBox(height: 10),
                    TextField(
                      key: const ValueKey('goal-title-input'),
                      controller: _titleController,
                      maxLength: 64,
                      style: GymTypography.body(
                        fontSize: 14,
                        color: colors.text,
                      ),
                      onChanged: (_) => _userEditedTitle = true,
                      decoration: _goalsFieldDecoration(
                        context,
                        label: 'Goal description (editable template)',
                        icon: Icons.flag_outlined,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const ValueKey('goal-target-input'),
                      controller: _targetController,
                      maxLength: 120,
                      style: GymTypography.body(
                        fontSize: 14,
                        color: colors.text,
                      ),
                      decoration: _goalsFieldDecoration(
                        context,
                        label: 'Target (optional)',
                        icon: Icons.track_changes_outlined,
                        hint: goalTypeOptionFor(_selectedType.apiValue)
                            .targetHint,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: colors.accent,
                      title: Text(
                        'Primary goal',
                        style: GymTypography.body(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: colors.text,
                        ),
                      ),
                      subtitle: Text(
                        'Used to guide AI planning and dashboard focus.',
                        style: GymTypography.body(
                          fontSize: 12,
                          color: colors.muted,
                        ),
                      ),
                      value: _isPrimary,
                      onChanged: (value) => setState(() => _isPrimary = value),
                    ),
                    if (_formError != null) ...[
                      const SizedBox(height: 10),
                      _InlineStatusBanner(message: _formError!, isError: true),
                    ],
                    const SizedBox(height: 14),
                    FilledButton(
                      key: const ValueKey('goal-save-button'),
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.accent,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 52),
                        shape: const StadiumBorder(),
                      ),
                      onPressed: _saving ? null : _submit,
                      child: Text(
                        _saving ? 'SAVING…' : 'SAVE GOAL',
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
