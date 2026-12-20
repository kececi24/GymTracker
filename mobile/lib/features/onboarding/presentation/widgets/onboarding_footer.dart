import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../shared/widgets/gym_primary_button.dart';
import '../../data/onboarding_options.dart';
import '../../domain/onboarding_state.dart';
import 'onboarding_widgets.dart';

class OnboardingFooter extends StatelessWidget {
  const OnboardingFooter({
    required this.state,
    required this.scale,
    required this.onPrimaryPressed,
    super.key,
  });

  final OnboardingState state;
  final double scale;
  final VoidCallback onPrimaryPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final errorColor = Theme.of(context).colorScheme.error;
    final s = scale;
    final step = state.step;

    final showSkipButton =
        (step == OnboardingStep.gymStory ||
            step == OnboardingStep.trainingStyles) &&
        !state.isEditing &&
        state.isOptionalStepEmpty;

    return Container(
      padding: EdgeInsets.fromLTRB(24 * s, 12 * s, 24 * s, 20 * s),
      decoration: BoxDecoration(
        color: colors.background.withValues(alpha: .94),
        border: Border(top: BorderSide(color: colors.hairline)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (state.error != null) ...[
            Padding(
              padding: EdgeInsets.only(bottom: 10 * s),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.error_outline, color: errorColor, size: 17 * s),
                  SizedBox(width: 8 * s),
                  Expanded(
                    child: Text(
                      state.error!,
                      style: GymTypography.body(
                        color: errorColor,
                        fontSize: 12 * s,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (showSkipButton)
            OnboardingOutlineButton(
              buttonKey: const ValueKey('onboarding-continue'),
              label: 'SKIP FOR NOW',
              onPressed: state.saving ? null : onPrimaryPressed,
              scale: s,
            )
          else
            GymPrimaryButton(
              buttonKey: step == OnboardingStep.summary
                  ? const ValueKey('onboarding-finish')
                  : const ValueKey('onboarding-continue'),
              label: step == OnboardingStep.summary
                  ? 'FINISH SETUP'
                  : state.isAtEditComplete
                  ? 'SAVE CHANGES'
                  : step == OnboardingStep.goal && state.goalType.isNotEmpty
                  ? 'CONTINUE WITH ${onboardingGoalDisplayTitle(state.goalType).toUpperCase()}'
                  : 'CONTINUE',
              isLoading: state.saving,
              onPressed: state.canContinue ? onPrimaryPressed : null,
              scale: s,
            ),
        ],
      ),
    );
  }
}
