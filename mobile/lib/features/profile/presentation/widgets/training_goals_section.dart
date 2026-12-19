import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/gym_mode_switch.dart';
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
    final primaryFill = GymModeSwitch.selectedFill(context);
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
          if (notice != null) ...[
            PreferencesStatusBanner(
              key: const ValueKey('goals-status-banner'),
              message: notice!,
              isError: noticeIsError,
            ),
            const SizedBox(height: 12),
          ],
          if (goals.isEmpty)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: preferencesOptionFill,
                borderRadius: BorderRadius.circular(13),
                border: Border.fromBorderSide(preferencesOptionBorder),
              ),
              child: Text(
                'No manual goals yet. Add a training goal to guide your plan.',
                style: GymTypography.body(
                  color: GymColors.light.muted,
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
                color: goal.isPrimary ? primaryFill : preferencesOptionFill,
                borderRadius: BorderRadius.circular(14),
                border: Border.fromBorderSide(
                  goal.isPrimary
                      ? BorderSide(color: primaryFill)
                      : preferencesOptionBorder,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: goal.isPrimary
                          ? Colors.white.withValues(alpha: 0.16)
                          : GymColors.light.card,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: goal.isPrimary
                            ? Colors.white.withValues(alpha: 0.4)
                            : preferencesOptionBorder.color,
                      ),
                    ),
                    child: Icon(
                      goalTypeOptionFor(goal.goalType.apiValue).icon,
                      color: goal.isPrimary
                          ? Colors.white
                          : preferencesOptionText,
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
                            color: goal.isPrimary
                                ? Colors.white
                                : preferencesOptionText,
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
                                ? Colors.white
                                : GymColors.light.muted,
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
                      color: goal.isPrimary
                          ? Colors.white
                          : preferencesOptionText,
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
                      color: goal.isPrimary
                          ? Colors.white
                          : GymColors.light.muted,
                      size: 19,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const ValueKey('suggest-goal-button'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: BorderSide(color: primaryFill),
              backgroundColor: primaryFill,
              minimumSize: const Size(0, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
              ),
            ),
            onPressed: onSuggest,
            icon: SvgPicture.asset(
              'assets/images/coach.svg',
              width: 26,
              height: 26,
              excludeFromSemantics: true,
            ),
            label: Text(
              'ASK AI COACH',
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
    );
  }
}
