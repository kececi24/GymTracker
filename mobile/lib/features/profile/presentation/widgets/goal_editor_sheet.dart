import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../onboarding/data/onboarding_options.dart';
import '../../../onboarding/presentation/widgets/onboarding_widgets.dart';
import '../../data/goals_preferences_repository.dart'
    show goalsPreferencesError;
import '../../domain/goals_preferences_models.dart';
import 'goals_preferences_fields.dart';

class GoalEditorSheet extends StatefulWidget {
  const GoalEditorSheet({
    super.key,
    required this.existing,
    required this.defaultPrimary,
    required this.onSave,
    this.initialTitle,
    this.aiSuggestion = false,
    this.imperial = false,
  });

  final UserGoal? existing;
  final String? initialTitle;
  final bool aiSuggestion;
  final bool imperial;
  final bool defaultPrimary;
  final Future<void> Function({
    required GoalType goalType,
    required String title,
    required String targetMetric,
    required bool isPrimary,
  })
  onSave;

  @override
  State<GoalEditorSheet> createState() => _GoalEditorSheetState();
}

class _GoalEditorSheetState extends State<GoalEditorSheet> {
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
        _formError = goalsPreferencesError(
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
                      decoration: goalsFieldDecoration(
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
                      decoration: goalsFieldDecoration(
                        context,
                        label: 'Target (optional)',
                        icon: Icons.track_changes_outlined,
                        hint: goalTypeOptionFor(_selectedType.apiValue)
                            .targetHintFor(imperial: widget.imperial),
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
                      PreferencesStatusBanner(
                        message: _formError!,
                        isError: true,
                      ),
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
