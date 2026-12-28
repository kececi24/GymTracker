import 'package:flutter/material.dart';

import '../widgets/onboarding_widgets.dart';
import '../widgets/ruler_picker.dart';

/// Dedicated weight selection screen with a smart-scale style horizontal ruler,
/// fine +/- nudge controls, and seamless kg / lb unit switching.
class WeightStepScreen extends StatelessWidget {
  const WeightStepScreen({
    required this.weightUnit,
    required this.bodyWeight,
    required this.weightMin,
    required this.weightMax,
    required this.scale,
    required this.onSelectWeightUnit,
    required this.onBodyWeightChanged,
    required this.onBodyWeightStep,
    required this.onMeasurementChangeEnd,
    super.key,
  });

  final String weightUnit;
  final int bodyWeight;
  final int weightMin;
  final int weightMax;
  final double scale;
  final ValueChanged<String> onSelectWeightUnit;
  final ValueChanged<int> onBodyWeightChanged;
  final ValueChanged<int> onBodyWeightStep;
  final VoidCallback onMeasurementChangeEnd;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OnboardingHeader(
          eyebrow: 'Your body',
          title: 'What’s your current weight?',
          subtitle: 'Used as your starting baseline — always private.',
          scale: s,
        ),
        SizedBox(height: 28 * s),
        Center(
          child: InlineUnitToggle(
            key: const ValueKey('onboarding-weight-unit-toggle'),
            values: const ['kg', 'lb'],
            labels: const {'kg': 'kg', 'lb': 'lb'},
            selected: weightUnit,
            onSelected: onSelectWeightUnit,
            scale: s,
          ),
        ),
        SizedBox(height: 28 * s),
        StepperValue(
          value: '$bodyWeight',
          unit: weightUnit,
          onMinus: () => onBodyWeightStep(bodyWeight - 1),
          onPlus: () => onBodyWeightStep(bodyWeight + 1),
          scale: s,
        ),
        SizedBox(height: 24 * s),
        RulerPicker(
          key: ValueKey('onboarding-weight-ruler-$weightUnit'),
          min: weightMin,
          max: weightMax,
          value: bodyWeight,
          majorInterval: 10,
          midInterval: 5,
          tickSpacing: 12,
          semanticLabel: 'Weight ruler',
          scale: s,
          onChanged: onBodyWeightChanged,
          onChangeEnd: onMeasurementChangeEnd,
        ),
        SizedBox(height: 18 * s),
        OnboardingInfoBanner(
          icon: Icons.lock_outline_rounded,
          text: 'Private to you — update anytime in Progress.',
          scale: s,
        ),
      ],
    );
  }
}
