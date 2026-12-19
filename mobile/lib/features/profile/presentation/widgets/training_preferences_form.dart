import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../onboarding/data/onboarding_options.dart';
import '../../../onboarding/presentation/widgets/onboarding_widgets.dart';
import '../../domain/goals_preferences_models.dart';
import 'goals_preferences_fields.dart';

class TrainingPreferencesForm extends StatefulWidget {
  const TrainingPreferencesForm({
    super.key,
    required this.preferences,
    required this.saving,
    required this.notice,
    required this.noticeIsError,
    required this.onSave,
  });

  final UserPreferences preferences;
  final bool saving;
  final String? notice;
  final bool noticeIsError;
  final ValueChanged<Map<String, Object?>> onSave;

  @override
  State<TrainingPreferencesForm> createState() =>
      _TrainingPreferencesFormState();
}

class _TrainingPreferencesFormState extends State<TrainingPreferencesForm>
    with AutomaticKeepAliveClientMixin {
  late String _experienceId;
  late final Set<String> _equipmentIds;
  late final Set<String> _styleIds;
  late bool _remindersEnabled;
  late int _reminderLeadMinutes;
  late final TextEditingController _timezoneController;
  String? _validationError;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    final prefs = widget.preferences;
    _experienceId = experienceIdFromBackend(prefs.experienceLevel);
    _equipmentIds = equipmentIdsFromBackend(prefs.availableEquipment);
    _styleIds = trainingStyleIdsFromBackend(prefs.preferredTrainingStyles);
    _remindersEnabled = prefs.workoutRemindersEnabled;
    _reminderLeadMinutes =
        const [15, 30, 60].contains(prefs.defaultReminderLeadMinutes)
        ? prefs.defaultReminderLeadMinutes
        : 30;
    _timezoneController = TextEditingController(text: prefs.displayTimezone);
  }

  @override
  void dispose() {
    _timezoneController.dispose();
    super.dispose();
  }

  void _save() {
    FocusManager.instance.primaryFocus?.unfocus();
    final timezone = _timezoneController.text.trim();
    if (timezone.length > 64) {
      setState(
        () => _validationError =
            'Display timezone must not exceed 64 characters.',
      );
      return;
    }
    if (_validationError != null) setState(() => _validationError = null);
    widget.onSave({
      if (_experienceId.isNotEmpty)
        'experienceLevel': experienceLevelForId(_experienceId),
      'availableEquipment': equipmentBackendValue(_equipmentIds),
      'preferredTrainingStyles': trainingStylesBackendValue(_styleIds),
      'workoutRemindersEnabled': _remindersEnabled,
      'defaultReminderLeadMinutes': _reminderLeadMinutes,
      'displayTimezone': timezone.isEmpty ? 'UTC' : timezone,
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final colors = context.gym;
    final notice = _validationError ?? widget.notice;
    final noticeIsError = _validationError != null || widget.noticeIsError;
    return PreferencesSectionCard(
      title: 'TRAINING & REMINDER PREFERENCES',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('EXPERIENCE LEVEL', style: onboardingLabelStyle(context, 1.0)),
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
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    color: active ? colors.accent : colors.text,
                  ),
                ),
                selected: active,
                showCheckmark: false,
                backgroundColor: colors.fill,
                selectedColor: colors.accent.withValues(alpha: 0.14),
                side: BorderSide(
                  color: active ? colors.accent : colors.hairline,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
                onSelected: (_) => setState(() => _experienceId = level.id),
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
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    color: active ? colors.accent : colors.text,
                  ),
                ),
                selected: active,
                showCheckmark: false,
                backgroundColor: colors.fill,
                selectedColor: colors.accent.withValues(alpha: 0.14),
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
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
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
                selectedColor: colors.accent.withValues(alpha: 0.14),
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
              style: GymTypography.body(fontSize: 12, color: colors.muted),
            ),
            value: _remindersEnabled,
            onChanged: (value) => setState(() => _remindersEnabled = value),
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
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                        color: active ? colors.accent : colors.text,
                      ),
                    ),
                    selected: active,
                    showCheckmark: false,
                    backgroundColor: colors.fill,
                    selectedColor: colors.accent.withValues(alpha: 0.14),
                    side: BorderSide(
                      color: active ? colors.accent : colors.hairline,
                    ),
                    onSelected: (_) =>
                        setState(() => _reminderLeadMinutes = minutes),
                  );
                }).toList(),
              )
            else
              SegmentedButton<int>(
                style: ButtonStyle(
                  backgroundColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.selected)) {
                      return colors.accent.withValues(alpha: 0.16);
                    }
                    return colors.fill;
                  }),
                  foregroundColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.selected)) {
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
                onSelectionChanged: (values) =>
                    setState(() => _reminderLeadMinutes = values.first),
              ),
          ],
          const SizedBox(height: 16),
          TextField(
            controller: _timezoneController,
            maxLength: 64,
            style: GymTypography.body(fontSize: 14, color: colors.text),
            decoration: goalsFieldDecoration(
              context,
              label: 'Display timezone',
              icon: Icons.schedule_outlined,
              hint: 'e.g. Europe/Istanbul or UTC',
            ),
          ),
          if (notice != null) ...[
            const SizedBox(height: 12),
            PreferencesStatusBanner(
              key: const ValueKey('prefs-status-banner'),
              message: notice,
              isError: noticeIsError,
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
            onPressed: widget.saving ? null : _save,
            child: Text(
              widget.saving ? 'SAVING…' : 'SAVE PREFERENCES',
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
    );
  }
}
