import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/ai_request_sheet.dart';
import '../../../../core/widgets/gym_mode_switch.dart';
import '../../domain/goals_preferences_models.dart';
import '../../data/goals_preferences_repository.dart';
import '../unit_preference.dart';
import '../widgets/goal_editor_sheet.dart';
import '../widgets/goals_preferences_fields.dart';
import '../widgets/training_goals_section.dart';
import '../widgets/training_preferences_form.dart';

class GoalsPreferencesScreen extends ConsumerStatefulWidget {
  const GoalsPreferencesScreen({
    super.key,
    this.initiallyShowPreferences = true,
  });

  final bool initiallyShowPreferences;

  @override
  ConsumerState<GoalsPreferencesScreen> createState() =>
      _GoalsPreferencesScreenState();
}

class _GoalsPreferencesScreenState
    extends ConsumerState<GoalsPreferencesScreen> {
  List<UserGoal> _goals = const [];
  bool _loading = true;
  bool _savingPrefs = false;
  late bool _showPreferences = widget.initiallyShowPreferences;
  String? _error;
  String? _goalsNotice;
  bool _goalsNoticeIsError = false;
  String? _prefsError;
  Map<String, Object?>? _pendingPreferences;

  UserPreferences _preferences = const UserPreferences();

  @override
  void initState() {
    super.initState();
    _load();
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
        _preferences = prefs;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = goalsPreferencesError(
          error,
          'Could not load goals and preferences. Check your connection and retry.',
        );
      });
    }
  }

  Future<void> _saveTrainingAndNotificationPreferences(
    Map<String, Object?> patch, {
    bool leaving = false,
  }) async {
    if (_savingPrefs) return;
    setState(() {
      _savingPrefs = true;
      _prefsError = null;
      _showPreferences = true;
    });
    try {
      await ref
          .read(goalsPreferencesRepositoryProvider)
          .updatePreferences(patch);
    } catch (error) {
      if (!mounted) return;
      final message = goalsPreferencesError(
        error,
        'Could not save preferences. Please try again.',
      );
      setState(() {
        _savingPrefs = false;
        _prefsError = message;
      });
      if (leaving) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
      return;
    }
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    Navigator.pop(context, true);
  }

  Future<void> _reloadGoals() async {
    try {
      final goals = await ref
          .read(goalsPreferencesRepositoryProvider)
          .listGoals();
      if (mounted) setState(() => _goals = goals);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _goalsNotice = goalsPreferencesError(error, 'Could not refresh goals.');
        _goalsNoticeIsError = true;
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
      builder: (_) => GoalEditorSheet(
        imperial: ref.read(useImperialUnitsProvider),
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
    if (saved == true && mounted) {
      setState(() {
        _goalsNotice = existing == null ? 'Goal added.' : 'Goal updated.';
        _goalsNoticeIsError = false;
      });
      await _reloadGoals();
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
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(goalsPreferencesRepositoryProvider).deleteGoal(goal.id);
      if (mounted) {
        setState(() {
          _goalsNotice = 'Goal deleted.';
          _goalsNoticeIsError = false;
        });
      }
      await _reloadGoals();
    } catch (error) {
      if (mounted) {
        setState(() {
          _goalsNotice = goalsPreferencesError(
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
    final screen = Scaffold(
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
                  child: PreferencesSectionCard(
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
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: GymModeSwitch(
                      first: const (
                        label: 'Goals',
                        semanticLabel: 'Goals view',
                        key: Key('goals-preferences-mode-goals'),
                        width: 80,
                      ),
                      second: const (
                        label: 'Preferences',
                        semanticLabel: 'Preferences view',
                        key: Key('goals-preferences-mode-preferences'),
                        width: 120,
                      ),
                      secondSelected: _showPreferences,
                      onChanged: (showPreferences) {
                        if (_savingPrefs ||
                            _showPreferences == showPreferences) {
                          return;
                        }
                        FocusManager.instance.primaryFocus?.unfocus();
                        setState(() => _showPreferences = showPreferences);
                      },
                    ),
                  ),
                  Expanded(
                    child: IndexedStack(
                      index: _showPreferences ? 1 : 0,
                      sizing: StackFit.expand,
                      children: [
                        ExcludeFocus(
                          excluding: _showPreferences,
                          child: ListView(
                            primary: false,
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                            children: [
                              TrainingGoalsSection(
                                goals: _goals,
                                notice: _goalsNotice,
                                noticeIsError: _goalsNoticeIsError,
                                onAdd: () => _openGoalEditor(),
                                onSuggest: _suggestGoalWithAi,
                                onEdit: (goal) =>
                                    _openGoalEditor(existing: goal),
                                onDelete: _deleteGoal,
                              ),
                            ],
                          ),
                        ),
                        ExcludeFocus(
                          excluding: !_showPreferences,
                          child: ListView(
                            primary: false,
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                            children: [
                              TrainingPreferencesForm(
                                preferences: _preferences,
                                saving: _savingPrefs,
                                error: _prefsError,
                                onSave: _saveTrainingAndNotificationPreferences,
                                onDraftChanged: (patch) =>
                                    setState(() => _pendingPreferences = patch),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
    return PopScope<bool>(
      canPop: !_savingPrefs && _pendingPreferences == null,
      onPopInvokedWithResult: (didPop, _) {
        final patch = _pendingPreferences;
        if (!didPop && !_savingPrefs && patch != null) {
          _saveTrainingAndNotificationPreferences(patch, leaving: true);
        }
      },
      child: screen,
    );
  }
}
