import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../onboarding/data/onboarding_options.dart';
import '../../domain/goals_preferences_models.dart';
import 'goals_preferences_fields.dart';

class TrainingGoalsSection extends StatelessWidget {
  const TrainingGoalsSection({
    super.key,
    required this.goals,
    required this.notice,
    required this.noticeIsError,
    required this.onAdd,
    required this.onSuggest,
    required this.onEdit,
    required this.onDelete,
  });

  final List<UserGoal> goals;
  final String? notice;
  final bool noticeIsError;
  final VoidCallback onAdd;
  final VoidCallback onSuggest;
  final ValueChanged<UserGoal> onEdit;
  final ValueChanged<UserGoal> onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return PreferencesSectionCard(
      title: 'MANUAL TRAINING GOALS',
      trailing: TextButton.icon(
        key: const ValueKey('add-goal-button'),
        style: TextButton.styleFrom(
          foregroundColor: colors.accent,
          minimumSize: const Size(48, 48),
        ),
        onPressed: onAdd,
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
              side: BorderSide(color: colors.accent.withValues(alpha: 0.45)),
              backgroundColor: colors.accent.withValues(alpha: 0.08),
              minimumSize: const Size(0, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
              ),
            ),
            onPressed: onSuggest,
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
          if (notice != null) ...[
            const SizedBox(height: 10),
            PreferencesStatusBanner(
              key: const ValueKey('goals-status-banner'),
              message: notice!,
              isError: noticeIsError,
            ),
          ],
          const SizedBox(height: 12),
          if (goals.isEmpty)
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
          for (final goal in goals) ...[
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
                      goalTypeOptionFor(goal.goalType.apiValue).icon,
                      color: goal.isPrimary ? colors.accent : colors.text,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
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
                    onPressed: () => onEdit(goal),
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
                    onPressed: () => onDelete(goal),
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
    );
  }
}
