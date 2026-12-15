import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../data/onboarding_options.dart';
import '../../domain/onboarding_state.dart';
import '../widgets/onboarding_widgets.dart';

class SummaryStepScreen extends StatelessWidget {
  const SummaryStepScreen({
    required this.state,
    required this.scale,
    required this.onBeginEdit,
    required this.onSelectReminderLead,
    required this.onSelectTheme,
    super.key,
  });

  final OnboardingState state;
  final double scale;
  final ValueChanged<OnboardingStep> onBeginEdit;
  final ValueChanged<int> onSelectReminderLead;
  final ValueChanged<ThemeMode> onSelectTheme;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final s = scale;
    final name = state.displayName;
    final initials = state.initials;
    final gymStory = state.gymStory.trim();
    final levelLabel = state.experienceLevelLabel;
    final goalTitle = onboardingGoalDisplayTitle(state.goalType);
    final equipmentItems = state.equipment
        .map(equipmentOptionById)
        .nonNulls
        .toList();
    final styleItems = state.exercisePreferences
        .map(exercisePreferenceOptionById)
        .nonNulls
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: EdgeInsets.all(15 * s),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [colors.accent.withValues(alpha: .20), colors.card],
            ),
            borderRadius: BorderRadius.circular(20 * s),
            border: Border.all(color: colors.accent.withValues(alpha: .28)),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 26 * s,
                backgroundColor: colors.accent,
                child: Text(
                  initials,
                  style: GymTypography.display(
                    color: Colors.white,
                    fontSize: 17 * s,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              SizedBox(width: 12 * s),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "YOU'RE ALL SET",
                      style: onboardingLabelStyle(
                        context,
                        s,
                      ).copyWith(color: colors.accent, fontSize: 9.5 * s),
                    ),
                    Text(
                      "$name's Profile",
                      style: GymTypography.display(
                        color: colors.text,
                        fontSize: 22 * s,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '$goalTitle · $levelLabel · ${sexLabelForId(state.sex)}',
                      style: GymTypography.body(
                        color: colors.muted,
                        fontSize: 11.5 * s,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 12 * s),
        Row(
          children: [
            Expanded(
              child: SummaryStat(
                label: 'Sex',
                value: sexLabelForId(state.sex),
                unit: 'body map',
                onTap: () => onBeginEdit(OnboardingStep.body),
                scale: s,
              ),
            ),
            SizedBox(width: 8 * s),
            Expanded(
              child: SummaryStat(
                label: 'Level',
                value: levelLabel,
                unit: 'training',
                onTap: () => onBeginEdit(OnboardingStep.experienceLevel),
                scale: s,
              ),
            ),
          ],
        ),
        SizedBox(height: 8 * s),
        Row(
          children: [
            Expanded(
              child: SummaryStat(
                label: 'Age',
                value: '${state.age}',
                unit: 'years',
                onTap: () => onBeginEdit(OnboardingStep.age),
                scale: s,
              ),
            ),
            SizedBox(width: 8 * s),
            Expanded(
              child: SummaryStat(
                label: 'Height',
                value: state.heightUnit == 'cm'
                    ? '${state.heightCm}'
                    : "${state.heightFeet}'${state.heightInches}\"",
                unit: state.heightUnit == 'cm' ? 'cm' : 'ft · in',
                onTap: () => onBeginEdit(OnboardingStep.body),
                scale: s,
              ),
            ),
            SizedBox(width: 8 * s),
            Expanded(
              child: SummaryStat(
                label: 'Weight',
                value: '${state.bodyWeight}',
                unit: state.weightUnit,
                onTap: () => onBeginEdit(OnboardingStep.body),
                scale: s,
              ),
            ),
          ],
        ),
        SizedBox(height: 12 * s),
        Semantics(
          button: true,
          hint: 'Edit main goal',
          child: InkWell(
            onTap: () => onBeginEdit(OnboardingStep.goal),
            borderRadius: BorderRadius.circular(18 * s),
            child: Container(
              padding: EdgeInsets.all(15 * s),
              decoration: onboardingCardDecoration(
                context,
                radius: 18 * s,
                scale: s,
              ),
              child: Row(
                children: [
                  Container(
                    width: 44 * s,
                    height: 44 * s,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colors.accent.withValues(alpha: .14),
                      borderRadius: BorderRadius.circular(13 * s),
                    ),
                    child: Icon(
                      goalTypeOptionFor(state.goalType).icon,
                      color: colors.accent,
                      size: 22 * s,
                    ),
                  ),
                  SizedBox(width: 12 * s),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'MAIN GOAL · ${goalTitle.toUpperCase()}',
                          style: onboardingLabelStyle(
                            context,
                            s,
                          ).copyWith(fontSize: 9.5 * s),
                        ),
                        Text(
                          state.primaryGoalToSave,
                          style: GymTypography.body(
                            color: colors.text,
                            fontSize: 15 * s,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.edit_outlined, color: colors.muted, size: 18 * s),
                ],
              ),
            ),
          ),
        ),
        SizedBox(height: 10 * s),
        SummaryPanel(
          title: 'Equipment',
          value: '${equipmentItems.length} selected',
          onEdit: () => onBeginEdit(OnboardingStep.equipment),
          scale: s,
          child: Wrap(
            spacing: 6 * s,
            runSpacing: 6 * s,
            children: [
              for (final item in equipmentItems)
                OnboardingChip(text: item.title, scale: s),
            ],
          ),
        ),
        SizedBox(height: 10 * s),
        SummaryPanel(
          title: 'Preferred styles',
          value: styleItems.isEmpty
              ? 'Skipped'
              : '${styleItems.length} selected',
          onEdit: () => onBeginEdit(OnboardingStep.trainingStyles),
          scale: s,
          child: styleItems.isEmpty
              ? Text(
                  'Optional — tap Edit to pick up to 3 training styles.',
                  style: GymTypography.body(
                    color: colors.muted,
                    fontSize: 12 * s,
                    height: 1.35,
                  ),
                )
              : Wrap(
                  spacing: 6 * s,
                  runSpacing: 6 * s,
                  children: [
                    for (final item in styleItems)
                      OnboardingChip(text: item.title, scale: s),
                  ],
                ),
        ),
        SizedBox(height: 10 * s),
        SummaryPanel(
          title: 'Coach story',
          value: gymStory.isEmpty ? 'Skipped' : 'AI review enabled',
          onEdit: () => onBeginEdit(OnboardingStep.gymStory),
          scale: s,
          child: Text(
            gymStory.isEmpty
                ? 'Optional — tap Edit to share your training background for AI-personalized suggestions.'
                : gymStory,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GymTypography.body(
              color: colors.muted,
              fontSize: 12 * s,
              height: 1.35,
            ),
          ),
        ),
        SizedBox(height: 10 * s),
        Container(
          padding: EdgeInsets.all(14 * s),
          decoration: onboardingCardDecoration(
            context,
            radius: 16 * s,
            scale: s,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'WORKOUT REMINDERS',
                style: onboardingLabelStyle(context, s),
              ),
              SizedBox(height: 4 * s),
              Text(
                'Default lead time when you schedule a workout. Notification access is requested when you plan a session.',
                style: GymTypography.body(
                  color: colors.muted,
                  fontSize: 11.5 * s,
                  height: 1.35,
                ),
              ),
              SizedBox(height: 10 * s),
              Row(
                children: [
                  for (final lead in const [0, 15, 30, 60]) ...[
                    if (lead != 0) SizedBox(width: 6 * s),
                    Expanded(
                      child: Builder(
                        builder: (context) {
                          final active = lead == 0
                              ? !state.remindersEnabled
                              : state.remindersEnabled &&
                                    state.reminderLeadTime == lead;
                          return SelectablePanel(
                            key: ValueKey('onboarding-lead-$lead'),
                            selected: active,
                            scale: s,
                            padding: EdgeInsets.symmetric(
                              vertical: 8 * s,
                              horizontal: 4 * s,
                            ),
                            onTap: () => onSelectReminderLead(lead),
                            child: Text(
                              lead == 0 ? 'Off' : '${lead}m',
                              textAlign: TextAlign.center,
                              style: GymTypography.body(
                                color: active ? colors.accent : colors.text,
                                fontSize: 12 * s,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        SizedBox(height: 10 * s),
        Container(
          padding: EdgeInsets.all(14 * s),
          decoration: onboardingCardDecoration(
            context,
            radius: 16 * s,
            scale: s,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('APPEARANCE', style: onboardingLabelStyle(context, s)),
              SizedBox(height: 10 * s),
              if (MediaQuery.textScalerOf(context).scale(1) >= 1.5)
                Column(
                  children: [
                    for (final entry in const [
                      (ThemeMode.dark, Icons.dark_mode_outlined, 'Dark'),
                      (ThemeMode.light, Icons.light_mode_outlined, 'Light'),
                      (ThemeMode.system, Icons.devices_outlined, 'System'),
                    ]) ...[
                      if (entry.$1 != ThemeMode.dark) SizedBox(height: 8 * s),
                      SelectablePanel(
                        selected: state.themePreference == entry.$1,
                        scale: s,
                        padding: EdgeInsets.symmetric(
                          horizontal: 12 * s,
                          vertical: 10 * s,
                        ),
                        onTap: () => onSelectTheme(entry.$1),
                        child: Row(
                          children: [
                            Icon(
                              entry.$2,
                              size: 18 * s,
                              color: state.themePreference == entry.$1
                                  ? colors.accent
                                  : colors.text,
                            ),
                            SizedBox(width: 10 * s),
                            Expanded(
                              child: Text(
                                entry.$3,
                                style: GymTypography.body(
                                  color: state.themePreference == entry.$1
                                      ? colors.accent
                                      : colors.text,
                                  fontSize: 13 * s,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (state.themePreference == entry.$1)
                              Icon(
                                Icons.check,
                                size: 18 * s,
                                color: colors.accent,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                )
              else
                SegmentedButton<ThemeMode>(
                  expandedInsets: EdgeInsets.zero,
                  segments: const [
                    ButtonSegment(
                      value: ThemeMode.dark,
                      icon: Icon(Icons.dark_mode_outlined, size: 16),
                      label: Text('Dark'),
                    ),
                    ButtonSegment(
                      value: ThemeMode.light,
                      icon: Icon(Icons.light_mode_outlined, size: 16),
                      label: Text('Light'),
                    ),
                    ButtonSegment(
                      value: ThemeMode.system,
                      icon: Icon(Icons.devices_outlined, size: 16),
                      label: Text('System'),
                    ),
                  ],
                  selected: {state.themePreference},
                  onSelectionChanged: (values) => onSelectTheme(values.first),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
