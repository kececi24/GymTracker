import 'package:flutter/material.dart';

import '../../data/onboarding_options.dart';
import '../widgets/onboarding_widgets.dart';

class ExperienceLevelStepScreen extends StatelessWidget {
  const ExperienceLevelStepScreen({
    required this.selectedLevel,
    required this.scale,
    required this.onSelectLevel,
    super.key,
  });

  final String selectedLevel;
  final double scale;
  final ValueChanged<String> onSelectLevel;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StepTitle(
          eyebrow: 'Your level',
          title: 'Experience level',
          subtitle: 'Helps tailor training volume, program templates, and AI coaching to your current stage.',
          scale: s,
        ),
        SizedBox(height: 18 * s),
        ...experienceLevels.map(
          (option) => Padding(
            padding: EdgeInsets.only(bottom: 10 * s),
            child: ChoiceCard(
              key: ValueKey('onboarding-level-${option.id}'),
              option: option,
              selected: selectedLevel == option.id,
              scale: s,
              onTap: () => onSelectLevel(option.id),
            ),
          ),
        ),
      ],
    );
  }
}
