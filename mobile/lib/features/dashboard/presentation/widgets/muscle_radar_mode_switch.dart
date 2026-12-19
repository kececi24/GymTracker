import 'package:flutter/material.dart';

import 'two_option_mode_switch.dart';

class MuscleRadarModeSwitch extends StatelessWidget {
  const MuscleRadarModeSwitch({
    required this.detailed,
    required this.onChanged,
    super.key,
  });

  final bool detailed;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.center,
    child: TwoOptionModeSwitch(
      secondSelected: detailed,
      firstLabel: 'Simple',
      secondLabel: 'Detailed',
      firstSemanticLabel: 'Simple radar view',
      secondSemanticLabel: 'Detailed radar view',
      firstKey: const Key('muscle-radar-mode-simple'),
      secondKey: const Key('muscle-radar-mode-detailed'),
      firstWidth: 72,
      secondWidth: 86,
      onChanged: onChanged,
    ),
  );
}
