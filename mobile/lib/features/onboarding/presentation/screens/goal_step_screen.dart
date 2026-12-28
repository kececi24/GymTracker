import 'package:flutter/material.dart';

import '../../../../core/theme/gym_typography.dart';
import '../../data/onboarding_options.dart';
import '../theme/onboarding_palette.dart';
import '../widgets/onboarding_widgets.dart';

class GoalStepScreen extends StatelessWidget {
  const GoalStepScreen({
    required this.selectedGoalType,
    required this.scale,
    required this.onSelectGoal,
    super.key,
  });

  final String selectedGoalType;
  final double scale;
  final ValueChanged<String> onSelectGoal;

  @override
  Widget build(BuildContext context) {
    final palette = OnboardingPalette.of(context);
    final s = scale;
    final choices = onboardingGoalOrder.map(goalTypeOptionFor).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OnboardingHeader(
          eyebrow: 'Your goal',
          title: 'What are you training for?',
          subtitle: 'Pick what matters most to you right now.',
          scale: s,
        ),
        SizedBox(height: 20 * s),
        ...choices.map((option) {
          final selected = selectedGoalType == option.apiType;
          return Padding(
            padding: EdgeInsets.only(bottom: 10 * s),
            child: SelectablePanel(
              key: ValueKey('onboarding-goal-${option.apiType.toLowerCase()}'),
              selected: selected,
              scale: s,
              onTap: () => onSelectGoal(option.apiType),
              padding: EdgeInsets.symmetric(
                horizontal: 14 * s,
                vertical: 12 * s,
              ),
              child: Row(
                children: [
                  Container(
                    width: 40 * s,
                    height: 40 * s,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected ? palette.accentIconBg : palette.cardFill,
                      borderRadius: BorderRadius.circular(11 * s),
                    ),
                    child: Icon(
                      option.icon,
                      color: selected ? palette.accent : palette.text,
                      size: 20 * s,
                    ),
                  ),
                  SizedBox(width: 14 * s),
                  Expanded(
                    child: Text(
                      onboardingGoalDisplayTitle(option.apiType),
                      style: GymTypography.body(
                        color: palette.text,
                        fontSize: 15 * s,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  SizedBox(width: 8 * s),
                  Icon(
                    selected ? Icons.check_circle : Icons.circle_outlined,
                    color: selected ? palette.accent : palette.muted,
                    size: 21 * s,
                  ),
                ],
              ),
            ),
          );
        }),
        SizedBox(height: 6 * s),
        OnboardingInfoBanner(
          icon: Icons.info_outline_rounded,
          text: 'You can change this anytime.',
          scale: s,
        ),
      ],
    );
  }
}
