import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../data/onboarding_options.dart';
import '../widgets/onboarding_widgets.dart';

class TrainingStylesStepScreen extends StatelessWidget {
  const TrainingStylesStepScreen({
    required this.selectedStyles,
    required this.scale,
    required this.onToggleStyle,
    super.key,
  });

  final Set<String> selectedStyles;
  final double scale;
  final ValueChanged<String> onToggleStyle;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final s = scale;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StepTitle(
          eyebrow: 'Optional',
          title: 'Preferred styles',
          subtitle: 'Pick up to 3 training styles you enjoy most. You can update this anytime in Profile.',
          scale: s,
        ),
        SizedBox(height: 16 * s),
        Row(
          children: [
            Expanded(
              child: Text(
                'PREFERRED STYLES',
                style: onboardingLabelStyle(context, s),
              ),
            ),
            SizedBox(width: 8 * s),
            Text(
              '${selectedStyles.length} / $maxOnboardingTrainingStyles selected',
              style: GymTypography.body(
                color: colors.muted,
                fontSize: 11.5 * s,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        SizedBox(height: 10 * s),
        ...exercisePreferenceOptions.map((option) {
          final active = selectedStyles.contains(option.id);
          final disabled =
              !active && selectedStyles.length >= maxOnboardingTrainingStyles;
          return Padding(
            padding: EdgeInsets.only(bottom: 8 * s),
            child: Opacity(
              opacity: disabled ? 0.45 : 1.0,
              child: SelectablePanel(
                key: ValueKey('onboarding-style-${option.id}'),
                selected: active,
                scale: s,
                onTap: disabled ? null : () => onToggleStyle(option.id),
                padding: EdgeInsets.symmetric(
                  horizontal: 13 * s,
                  vertical: 12 * s,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38 * s,
                      height: 38 * s,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: active
                            ? colors.accent.withValues(alpha: .14)
                            : colors.fill,
                        borderRadius: BorderRadius.circular(11 * s),
                      ),
                      child: Icon(
                        option.icon,
                        size: 20 * s,
                        color: active ? colors.accent : colors.text,
                      ),
                    ),
                    SizedBox(width: 12 * s),
                    Expanded(
                      child: Text(
                        option.title,
                        style: GymTypography.body(
                          color: colors.text,
                          fontSize: 14 * s,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Icon(
                      active ? Icons.check_circle : Icons.add_circle_outline,
                      size: 19 * s,
                      color: active ? colors.accent : colors.muted,
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}
