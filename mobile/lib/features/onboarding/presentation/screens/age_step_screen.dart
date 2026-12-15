import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../widgets/onboarding_widgets.dart';

class AgeStepScreen extends StatelessWidget {
  const AgeStepScreen({
    required this.age,
    required this.scale,
    required this.onAgeChanged,
    super.key,
  });

  final int age;
  final double scale;
  final ValueChanged<int> onAgeChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final s = scale;
    return Column(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: StepTitle(
            eyebrow: 'About you',
            title: 'How old are you?',
            subtitle: 'Used to personalize your profile. You can update this anytime in Profile.',
            scale: s,
          ),
        ),
        SizedBox(height: 18 * s),
        Container(
          padding: EdgeInsets.all(12 * s),
          decoration: BoxDecoration(
            color: colors.green.withValues(alpha: .08),
            borderRadius: BorderRadius.circular(14 * s),
            border: Border.all(color: colors.green.withValues(alpha: .22)),
          ),
          child: Row(
            children: [
              Icon(
                Icons.check_circle_outline,
                color: colors.green,
                size: 20 * s,
              ),
              SizedBox(width: 9 * s),
              Expanded(
                child: Text(
                  'You must be at least 16 to use GymTracker.',
                  style: GymTypography.body(
                    color: colors.text,
                    fontSize: 12 * s,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 40 * s),
        Text(
          '$age',
          style: GymTypography.display(
            color: colors.accent,
            fontSize: 68 * s,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          'YEARS OLD',
          style: onboardingLabelStyle(
            context,
            s,
          ).copyWith(letterSpacing: 2 * s),
        ),
        SizedBox(height: 24 * s),
        Slider(
          value: age.toDouble(),
          min: 16,
          max: 80,
          divisions: 64,
          activeColor: colors.accent,
          inactiveColor: colors.hairline,
          onChanged: (value) => onAgeChanged(value.round()),
        ),
      ],
    );
  }
}
