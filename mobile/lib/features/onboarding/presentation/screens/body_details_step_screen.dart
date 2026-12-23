import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/muscle_map.dart';
import '../../data/onboarding_options.dart';
import '../widgets/onboarding_widgets.dart';

class BodyDetailsStepScreen extends StatelessWidget {
  const BodyDetailsStepScreen({
    required this.sex,
    required this.heightUnit,
    required this.heightCm,
    required this.heightFeet,
    required this.heightInches,
    required this.totalHeightInches,
    required this.weightUnit,
    required this.bodyWeight,
    required this.weightMin,
    required this.weightMax,
    required this.scale,
    required this.onSelectSex,
    required this.onSelectHeightUnit,
    required this.onHeightCmChanged,
    required this.onHeightCmStep,
    required this.onImperialInchesChanged,
    required this.onImperialInchesStep,
    required this.onSelectWeightUnit,
    required this.onBodyWeightChanged,
    required this.onBodyWeightStep,
    required this.onMeasurementChangeEnd,
    super.key,
  });

  final String sex;
  final String heightUnit;
  final int heightCm;
  final int heightFeet;
  final int heightInches;
  final int totalHeightInches;
  final String weightUnit;
  final int bodyWeight;
  final int weightMin;
  final int weightMax;
  final double scale;
  final ValueChanged<String> onSelectSex;
  final ValueChanged<String> onSelectHeightUnit;
  final ValueChanged<int> onHeightCmChanged;
  final ValueChanged<int> onHeightCmStep;
  final ValueChanged<int> onImperialInchesChanged;
  final ValueChanged<int> onImperialInchesStep;
  final ValueChanged<String> onSelectWeightUnit;
  final ValueChanged<int> onBodyWeightChanged;
  final ValueChanged<int> onBodyWeightStep;
  final VoidCallback onMeasurementChangeEnd;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final s = scale;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StepTitle(
          eyebrow: 'Body basics',
          title: 'Your body details',
          subtitle: 'These details help us personalize the app and track your progress. You can change them anytime in Profile.',
          scale: s,
        ),
        SizedBox(height: 16 * s),
        Text('BODY MAP VIEW', style: onboardingLabelStyle(context, s)),
        SizedBox(height: 8 * s),
        Row(
          children: [
            for (var i = 0; i < sexOptions.length; i++) ...[
              if (i > 0) SizedBox(width: 10 * s),
              Expanded(
                child: Builder(
                  builder: (context) {
                    final option = sexOptions[i];
                    final selected = sex == option.id;
                    return Semantics(
                      button: true,
                      selected: selected,
                      label: '${option.title} body map',
                      child: SelectablePanel(
                        key: ValueKey('onboarding-sex-${option.id}'),
                        selected: selected,
                        scale: s,
                        padding: EdgeInsets.symmetric(
                          horizontal: 12 * s,
                          vertical: 12 * s,
                        ),
                        onTap: () => onSelectSex(option.id),
                        child: Column(
                          children: [
                            SizedBox(
                              height: 92 * s,
                              child: Stack(
                                children: [
                                  Center(
                                    child: SizedBox(
                                      height: 92 * s,
                                      child: MuscleMap(
                                        setsBySlug: const {},
                                        gender: option.id == 'female'
                                            ? BodyGender.female
                                            : BodyGender.male,
                                        tightBounds: true,
                                        zeroColor: selected
                                            ? colors.accent
                                            : colors.text.withValues(
                                                alpha: .55,
                                              ),
                                      ),
                                    ),
                                  ),
                                  if (selected)
                                    Positioned(
                                      top: 0,
                                      right: 0,
                                      child: Icon(
                                        Icons.check_circle,
                                        color: colors.accent,
                                        size: 20 * s,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            SizedBox(height: 8 * s),
                            Text(
                              option.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GymTypography.body(
                                color: colors.text,
                                fontSize: 14 * s,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
        SizedBox(height: 14 * s),
        MeasurementCard(
          label: 'Height',
          scale: s,
          trailing: InlineUnitToggle(
            values: const ['cm', 'ft'],
            selected: heightUnit,
            onSelected: onSelectHeightUnit,
            scale: s,
          ),
          child: Column(
            children: [
              heightUnit == 'cm'
                  ? StepperValue(
                      value: '$heightCm',
                      unit: 'cm',
                      onMinus: () => onHeightCmStep(heightCm - 1),
                      onPlus: () => onHeightCmStep(heightCm + 1),
                      scale: s,
                    )
                  : _imperialHeightBoxes(context, s),
              SizedBox(height: 4 * s),
              Slider(
                key: const ValueKey('onboarding-height-slider'),
                value: heightUnit == 'cm'
                    ? heightCm.toDouble().clamp(120, 230)
                    : totalHeightInches.toDouble().clamp(48, 90),
                min: heightUnit == 'cm' ? 120 : 48,
                max: heightUnit == 'cm' ? 230 : 90,
                activeColor: colors.accent,
                inactiveColor: colors.hairline,
                onChanged: (value) {
                  if (heightUnit == 'cm') {
                    onHeightCmChanged(value.round());
                  } else {
                    onImperialInchesChanged(value.round());
                  }
                },
                onChangeEnd: (_) => onMeasurementChangeEnd(),
              ),
            ],
          ),
        ),
        SizedBox(height: 12 * s),
        MeasurementCard(
          label: 'Current weight',
          scale: s,
          trailing: InlineUnitToggle(
            values: const ['kg', 'lb'],
            selected: weightUnit,
            onSelected: onSelectWeightUnit,
            scale: s,
          ),
          child: Column(
            children: [
              StepperValue(
                value: '$bodyWeight',
                unit: weightUnit,
                onMinus: () => onBodyWeightStep(bodyWeight - 1),
                onPlus: () => onBodyWeightStep(bodyWeight + 1),
                scale: s,
              ),
              SizedBox(height: 4 * s),
              Slider(
                key: const ValueKey('onboarding-weight-slider'),
                value: bodyWeight.toDouble().clamp(
                  weightMin.toDouble(),
                  weightMax.toDouble(),
                ),
                min: weightMin.toDouble(),
                max: weightMax.toDouble(),
                activeColor: colors.accent,
                inactiveColor: colors.hairline,
                onChanged: (value) => onBodyWeightChanged(value.round()),
                onChangeEnd: (_) => onMeasurementChangeEnd(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _imperialHeightBoxes(BuildContext context, double s) {
    final feetBox = _ImperialStepperBox(
      value: heightFeet,
      unit: 'ft',
      onMinus: () => onImperialInchesStep(totalHeightInches - 12),
      onPlus: () => onImperialInchesStep(totalHeightInches + 12),
      scale: s,
    );
    final inchesBox = _ImperialStepperBox(
      value: heightInches,
      unit: 'in',
      onMinus: () => onImperialInchesStep(totalHeightInches - 1),
      onPlus: () => onImperialInchesStep(totalHeightInches + 1),
      scale: s,
    );
    if (MediaQuery.textScalerOf(context).scale(1) >= 1.5 ||
        MediaQuery.sizeOf(context).width < 360) {
      return Column(
        children: [
          feetBox,
          SizedBox(height: 8 * s),
          inchesBox,
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: feetBox),
        SizedBox(width: 10 * s),
        Expanded(child: inchesBox),
      ],
    );
  }
}

class _ImperialStepperBox extends StatelessWidget {
  const _ImperialStepperBox({
    required this.value,
    required this.unit,
    required this.onMinus,
    required this.onPlus,
    required this.scale,
  });

  final int value;
  final String unit;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 6 * scale, vertical: 6 * scale),
      decoration: BoxDecoration(
        color: colors.fill,
        borderRadius: BorderRadius.circular(13 * scale),
        border: Border.all(color: colors.hairline),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: onMinus,
            tooltip: 'Decrease $unit',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            padding: EdgeInsets.zero,
            icon: Icon(Icons.remove, color: colors.accent, size: 18 * scale),
          ),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text.rich(
                TextSpan(
                  text: '$value',
                  children: [
                    TextSpan(
                      text: ' $unit',
                      style: GymTypography.body(
                        color: colors.muted,
                        fontSize: 12 * scale,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                textAlign: TextAlign.center,
                style: GymTypography.display(
                  color: colors.accent,
                  fontSize: 24 * scale,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: onPlus,
            tooltip: 'Increase $unit',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            padding: EdgeInsets.zero,
            icon: Icon(Icons.add, color: colors.accent, size: 18 * scale),
          ),
        ],
      ),
    );
  }
}
