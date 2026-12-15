import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../data/onboarding_options.dart';
import '../widgets/onboarding_widgets.dart';

class GoalStepScreen extends StatelessWidget {
  const GoalStepScreen({
    required this.firstName,
    required this.selectedGoalType,
    required this.scale,
    required this.onSelectGoal,
    super.key,
  });

  final String firstName;
  final String selectedGoalType;
  final double scale;
  final ValueChanged<String> onSelectGoal;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final s = scale;
    final choices = onboardingGoalOrder.map(goalTypeOptionFor).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StepTitle(
          eyebrow: 'Welcome, $firstName',
          title: 'Choose your main goal',
          subtitle: 'Choose what matters most right now. You can change it later in Profile.',
          eyebrowFontSize: 14,
          scale: s,
        ),
        SizedBox(height: 18 * s),
        ...choices.map((option) {
          final selected = selectedGoalType == option.apiType;
          return Padding(
            padding: EdgeInsets.only(bottom: 10 * s),
            child: SelectablePanel(
              key: ValueKey('onboarding-goal-${option.apiType.toLowerCase()}'),
              selected: selected,
              scale: s,
              onTap: () => onSelectGoal(option.apiType),
              padding: EdgeInsets.all(14 * s),
              child: Row(
                children: [
                  Container(
                    width: 44 * s,
                    height: 44 * s,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected
                          ? colors.accent.withValues(alpha: .14)
                          : colors.fill,
                      borderRadius: BorderRadius.circular(13 * s),
                    ),
                    child: Icon(
                      option.icon,
                      color: selected ? colors.accent : colors.text,
                      size: 22 * s,
                    ),
                  ),
                  SizedBox(width: 12 * s),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          onboardingGoalDisplayTitle(option.apiType),
                          style: GymTypography.body(
                            color: colors.text,
                            fontSize: 15 * s,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 2 * s),
                        Text(
                          onboardingGoalDisplayDescription(option.apiType),
                          style: GymTypography.body(
                            color: colors.muted,
                            fontSize: 11.5 * s,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 8 * s),
                  Icon(
                    selected ? Icons.check_circle : Icons.circle_outlined,
                    color: selected ? colors.accent : colors.muted,
                    size: 20 * s,
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}
