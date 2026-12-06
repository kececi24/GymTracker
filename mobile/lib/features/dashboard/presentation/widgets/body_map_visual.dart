import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../history/progress_repository.dart';

abstract final class BodyMapVisual {
  static const red = Color(0xFFE5373A);
  static const yellow = Color(0xFFD9D93A);
  static const green = Color(0xFF3FAE49);
  static const rest = Color(0xFF222228);
  static const neutral = Color(0xFF3A3D42);

  static const slugsByGroup = <String, List<String>>{
    'Back': ['trapezius', 'upper-back', 'lower-back'],
    'Chest': ['chest'],
    'Shoulders': ['deltoids'],
    'Arms': ['biceps', 'triceps', 'forearm'],
    'Core': ['abs', 'obliques'],
    'Legs': ['adductors', 'gluteal', 'quadriceps', 'hamstring', 'calves', 'tibialis'],
  };

  static Color colorFor(String status) => switch (status) {
    'starting' || 'low' => red,
    'building' => yellow,
    'strong' => green,
    'rest' => rest,
    _ => neutral,
  };

  static Map<String, Color> colors(BodyMapData data) => {
    for (final group in data.groups)
      for (final slug in slugsByGroup[group.label] ?? const <String>[])
        slug: colorFor(group.status),
  };

  static Map<String, num> sets(BodyMapData data) => {
    for (final group in data.groups)
      for (final slug in slugsByGroup[group.label] ?? const <String>[])
        slug: group.sets,
  };
}

class BodyMapLegend extends StatelessWidget {
  const BodyMapLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final textColor = context.gym.muted;
    const items = [
      ('Start / Low', BodyMapVisual.red),
      ('Building', BodyMapVisual.yellow),
      ('Strong', BodyMapVisual.green),
      ('Rest', BodyMapVisual.rest),
    ];
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 5,
      children: [
        for (final (label, color) in items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: color == BodyMapVisual.rest
                      ? Border.all(color: textColor.withValues(alpha: .5))
                      : null,
                ),
              ),
              const SizedBox(width: 3),
              Text(label, style: GymTypography.body(fontSize: 8, color: textColor)),
            ],
          ),
      ],
    );
  }
}
