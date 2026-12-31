import 'package:flutter/material.dart';

import '../../../../core/theme/gym_typography.dart';
import '../../data/onboarding_options.dart';
import '../../domain/onboarding_state.dart';
import '../theme/onboarding_palette.dart';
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
    final palette = OnboardingPalette.of(context);
    final errorColor = Theme.of(context).colorScheme.error;
    final s = scale;
    final isFinalStep = state.step == OnboardingStep.gymStory;
    final hasStory = state.gymStory.trim().isNotEmpty;

    final String label;
    if (isFinalStep) {
      label = hasStory ? 'Save & finish' : 'Finish setup';
    } else if (state.isAtEditComplete) {
      label = 'Save changes';
    } else {
      label = 'Continue';
    }

    return Container(
      padding: EdgeInsets.fromLTRB(22 * s, 10 * s, 22 * s, 20 * s),
      color: palette.background,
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
                        fontSize: 12.5 * s,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          OnboardingPrimaryButton(
            buttonKey: isFinalStep
                ? const ValueKey('onboarding-finish')
                : const ValueKey('onboarding-continue'),
            label: label,
            isLoading: state.saving,
            showArrow: !isFinalStep,
            onPressed: state.canContinue ? onPrimaryPressed : null,
            scale: s,
          ),
        ],
      ),
    );
  }
}
