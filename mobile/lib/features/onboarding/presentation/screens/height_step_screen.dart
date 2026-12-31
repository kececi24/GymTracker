import 'package:flutter/material.dart';

import '../widgets/onboarding_widgets.dart';
import '../widgets/ruler_picker.dart';

/// Dedicated height selection screen using a tactile horizontal ruler picker
/// with fine +/- controls and instant cm / ft·in conversion.
class HeightStepScreen extends StatelessWidget {
  const HeightStepScreen({
    required this.heightUnit,
    required this.heightCm,
    required this.heightFeet,
    required this.heightInches,
    required this.totalHeightInches,
    required this.scale,
    required this.onSelectHeightUnit,
    required this.onHeightCmChanged,
    required this.onHeightCmStep,
    required this.onImperialInchesChanged,
    required this.onImperialInchesStep,
    required this.onMeasurementChangeEnd,
    super.key,
  });

  final String heightUnit;
  final int heightCm;
  final int heightFeet;
  final int heightInches;
  final int totalHeightInches;
  final double scale;
  final ValueChanged<String> onSelectHeightUnit;
  final ValueChanged<int> onHeightCmChanged;
  final ValueChanged<int> onHeightCmStep;
  final ValueChanged<int> onImperialInchesChanged;
  final ValueChanged<int> onImperialInchesStep;
  final VoidCallback onMeasurementChangeEnd;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final isMetric = heightUnit == 'cm';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OnboardingHeader(
          eyebrow: 'Your body',
          title: 'How tall are you?',
          subtitle: 'Helps personalize body stats and progress.',
          scale: s,
        ),
        SizedBox(height: 28 * s),
        Center(
          child: InlineUnitToggle(
            key: const ValueKey('onboarding-height-unit-toggle'),
            values: const ['cm', 'ft'],
            labels: const {'cm': 'cm', 'ft': 'ft · in'},
            selected: heightUnit,
            onSelected: onSelectHeightUnit,
            scale: s,
          ),
        ),
        SizedBox(height: 28 * s),
        StepperValue(
          value: isMetric ? '$heightCm' : "$heightFeet' $heightInches\"",
          unit: isMetric ? 'cm' : '',
          onMinus: () {
            if (isMetric) {
              onHeightCmStep(heightCm - 1);
            } else {
              onImperialInchesStep(totalHeightInches - 1);
            }
          },
          onPlus: () {
            if (isMetric) {
              onHeightCmStep(heightCm + 1);
            } else {
              onImperialInchesStep(totalHeightInches + 1);
            }
          },
          scale: s,
        ),
        SizedBox(height: 24 * s),
        RulerPicker(
          key: ValueKey('onboarding-height-ruler-$heightUnit'),
          min: isMetric ? 120 : 48,
          max: isMetric ? 230 : 90,
          value: isMetric ? heightCm : totalHeightInches,
          majorInterval: isMetric ? 10 : 12,
          midInterval: isMetric ? 5 : 6,
          tickSpacing: isMetric ? 12 : 16,
          majorLabelBuilder: isMetric ? null : (inches) => "${inches ~/ 12}'",
          semanticLabel: 'Height ruler',
          scale: s,
          onChanged: (value) {
            if (isMetric) {
              onHeightCmChanged(value);
            } else {
              onImperialInchesChanged(value);
            }
          },
          onChangeEnd: onMeasurementChangeEnd,
        ),
        SizedBox(height: 18 * s),
        OnboardingInfoBanner(
          icon: Icons.swipe_rounded,
          text: 'Drag the ruler or tap − / + to fine-tune.',
          scale: s,
        ),
      ],
    );
  }
}
