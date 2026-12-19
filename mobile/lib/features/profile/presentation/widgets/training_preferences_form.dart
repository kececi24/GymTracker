import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../onboarding/data/onboarding_options.dart';
import '../../domain/goals_preferences_models.dart';
import 'goals_preferences_fields.dart';
import 'training_preferences_cards.dart';

class TrainingPreferencesForm extends StatefulWidget {
  const TrainingPreferencesForm({
    super.key,
    required this.preferences,
    required this.saving,
    required this.error,
    required this.onSave,
  });

  final UserPreferences preferences;
  final bool saving;
  final String? error;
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
  }

  void _updateSelection(Set<String> ids, String id, bool selected) {
    setState(() {
      if (selected) {
        ids.add(id);
      } else {
        ids.remove(id);
      }
    });
  }

  void _save() {
    widget.onSave({
      if (_experienceId.isNotEmpty)
        'experienceLevel': experienceLevelForId(_experienceId),
      'availableEquipment': equipmentBackendValue(_equipmentIds),
      'preferredTrainingStyles': trainingStylesBackendValue(_styleIds),
      'workoutRemindersEnabled': _remindersEnabled,
      'defaultReminderLeadMinutes': _reminderLeadMinutes,
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final colors = context.gym;
    final error = widget.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            'TRAINING & REMINDER PREFERENCES',
            style: GymTypography.display(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.2,
              color: colors.muted,
            ),
          ),
        ),
        const SizedBox(height: 12),
        ExperienceLevelCard(
          selectedId: _experienceId,
          onSelected: (id) => setState(() => _experienceId = id),
        ),
        const SizedBox(height: 12),
        TrainingOptionsCard(
          title: 'AVAILABLE EQUIPMENT',
          options: equipmentOptions,
          selectedIds: _equipmentIds,
          onChanged: (id, selected) =>
              _updateSelection(_equipmentIds, id, selected),
        ),
        const SizedBox(height: 12),
        TrainingOptionsCard(
          title: 'TRAINING STYLES (OPTIONAL, UP TO 3)',
          options: exercisePreferenceOptions,
          selectedIds: _styleIds,
          selectionLimit: 3,
          onChanged: (id, selected) =>
              _updateSelection(_styleIds, id, selected),
        ),
        const SizedBox(height: 12),
        WorkoutRemindersCard(
          enabled: _remindersEnabled,
          leadMinutes: _reminderLeadMinutes,
          onEnabledChanged: (enabled) =>
              setState(() => _remindersEnabled = enabled),
          onLeadChanged: (minutes) =>
              setState(() => _reminderLeadMinutes = minutes),
        ),
        if (error != null) ...[
          const SizedBox(height: 12),
          PreferencesStatusBanner(
            key: const ValueKey('prefs-status-banner'),
            message: error,
            isError: true,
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
    );
  }
}
