import 'package:flutter/material.dart';

import '../../../../core/widgets/gym_mode_switch.dart';

class MuscleRadarModeSwitch extends StatelessWidget {
  const MuscleRadarModeSwitch({
    required this.detailed,
    required this.onChanged,
    super.key,
  });

  final bool detailed;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return GymModeSwitch(
      first: const (
        label: 'Simple',
        semanticLabel: 'Simple radar view',
        key: Key('muscle-radar-mode-simple'),
        width: 72,
      ),
      second: const (
        label: 'Detailed',
        semanticLabel: 'Detailed radar view',
        key: Key('muscle-radar-mode-detailed'),
        width: 86,
      ),
      secondSelected: detailed,
      onChanged: onChanged,
    );
  }
}
