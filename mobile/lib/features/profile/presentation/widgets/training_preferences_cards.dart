import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/gym_mode_switch.dart';
import '../../../onboarding/data/onboarding_options.dart';
import 'goals_preferences_fields.dart';

const _optionShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(GymModeSwitch.optionRadius)),
);

class ExperienceLevelCard extends StatelessWidget {
  const ExperienceLevelCard({
    super.key,
    required this.selectedId,
    required this.onSelected,
  });

  final String selectedId;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final activeFill = GymModeSwitch.selectedFill(context);
    return PreferencesSectionCard(
      title: 'EXPERIENCE LEVEL',
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: experienceLevels.map((level) {
          final active = selectedId == level.id;
          return ChoiceChip(
            avatar: Icon(
              level.icon,
              size: 16,
              color: active ? Colors.white : GymColors.light.muted,
            ),
            label: Text(
              level.title,
              style: GymTypography.body(
                fontSize: 12.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? Colors.white : preferencesOptionText,
              ),
            ),
            selected: active,
            showCheckmark: false,
            backgroundColor: preferencesOptionFill,
            selectedColor: activeFill,
            side: active
                ? BorderSide(color: activeFill)
                : preferencesOptionBorder,
            shape: _optionShape,
            onSelected: (_) => onSelected(level.id),
          );
        }).toList(),
      ),
    );
  }
}

class TrainingOptionsCard extends StatelessWidget {
  const TrainingOptionsCard({
    super.key,
    required this.title,
    required this.options,
    required this.selectedIds,
    required this.onChanged,
    this.selectionLimit,
  });

  final String title;
  final List<ChoiceOption> options;
  final Set<String> selectedIds;
  final void Function(String id, bool selected) onChanged;
  final int? selectionLimit;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final activeFill = GymModeSwitch.selectedFill(context);
    final limit = selectionLimit;
    final limitReached = limit != null && selectedIds.length >= limit;
    return PreferencesSectionCard(
      title: title,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: options.map((item) {
          final active = selectedIds.contains(item.id);
          final disabled = !active && limitReached;
          return FilterChip(
            avatar: Icon(
              item.icon,
              size: 16,
              color: active
                  ? Colors.white
                  : disabled
                  ? colors.muted.withValues(alpha: 0.5)
                  : GymColors.light.muted,
            ),
            label: Text(
              item.title,
              style: GymTypography.body(
                fontSize: 12.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active
                    ? Colors.white
                    : disabled
                    ? colors.muted
                    : preferencesOptionText,
              ),
            ),
            selected: active,
            showCheckmark: false,
            backgroundColor: preferencesOptionFill,
            disabledColor: colors.fill.withValues(alpha: 0.5),
            selectedColor: activeFill,
            side: active
                ? BorderSide(color: activeFill)
                : disabled
                ? BorderSide(color: colors.hairline)
                : preferencesOptionBorder,
            shape: _optionShape,
            onSelected: disabled
                ? null
                : (selected) => onChanged(item.id, selected),
          );
        }).toList(),
      ),
    );
  }
}

class WorkoutRemindersCard extends StatelessWidget {
  const WorkoutRemindersCard({
    super.key,
    required this.enabled,
    required this.leadMinutes,
    required this.onEnabledChanged,
    required this.onLeadChanged,
  });

  final bool enabled;
  final int leadMinutes;
  final ValueChanged<bool> onEnabledChanged;
  final ValueChanged<int> onLeadChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final activeFill = GymModeSwitch.selectedFill(context);
    return PreferencesSectionCard(
      title: 'WORKOUT REMINDERS',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile(
            key: const ValueKey('prefs-reminders-switch'),
            contentPadding: EdgeInsets.zero,
            activeThumbColor: colors.accent,
            title: Text(
              'Enable workout reminders',
              style: GymTypography.body(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: colors.text,
              ),
            ),
            subtitle: Text(
              enabled
                  ? 'Default lead time: $leadMinutes min before session'
                  : 'Reminders are turned off',
              style: GymTypography.body(fontSize: 12, color: colors.muted),
            ),
            value: enabled,
            onChanged: onEnabledChanged,
          ),
          if (enabled) ...[
            const SizedBox(height: 8),
            if (MediaQuery.textScalerOf(context).scale(1) >= 1.5)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: const [15, 30, 60].map((minutes) {
                  final active = leadMinutes == minutes;
                  return ChoiceChip(
                    label: Text(
                      '$minutes min',
                      style: GymTypography.body(
                        fontSize: 12.5,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                        color: active ? Colors.white : preferencesOptionText,
                      ),
                    ),
                    selected: active,
                    showCheckmark: false,
                    backgroundColor: preferencesOptionFill,
                    selectedColor: activeFill,
                    side: active
                        ? BorderSide(color: activeFill)
                        : preferencesOptionBorder,
                    shape: _optionShape,
                    onSelected: (_) => onLeadChanged(minutes),
                  );
                }).toList(),
              )
            else
              SegmentedButton<int>(
                style: ButtonStyle(
                  backgroundColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.selected)
                        ? activeFill
                        : preferencesOptionFill,
                  ),
                  foregroundColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.selected)
                        ? Colors.white
                        : preferencesOptionText,
                  ),
                  side: WidgetStatePropertyAll(preferencesOptionBorder),
                  shape: const WidgetStatePropertyAll(_optionShape),
                ),
                segments: const [
                  ButtonSegment(value: 15, label: Text('15 min')),
                  ButtonSegment(value: 30, label: Text('30 min')),
                  ButtonSegment(value: 60, label: Text('60 min')),
                ],
                selected: {leadMinutes},
                onSelectionChanged: (values) => onLeadChanged(values.first),
              ),
          ],
        ],
      ),
    );
  }
}
