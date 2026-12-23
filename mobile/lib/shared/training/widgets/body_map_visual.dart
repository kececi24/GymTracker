import 'package:flutter/material.dart';

import '../../../core/theme/gym_theme.dart';
import '../../../core/theme/gym_typography.dart';
import '../../../features/progress/domain/progress_models.dart';

abstract final class BodyMapVisual {
  static const pathsByTarget = <String, List<String>>{
    'neck': ['neck'],
    'trapezius': ['trapezius'],
    'shoulder': ['deltoids'],
    'chest': ['chest'],
    'back-wing': ['upper-back'],
    'erector-spinae': ['lower-back'],
    'biceps': ['biceps'],
    'triceps': ['triceps'],
    'forearm': ['forearm'],
    'abs-core': ['abs', 'obliques'],
    'leg': ['quadriceps', 'hamstring', 'adductors', 'tibialis'],
    'calf': ['calves'],
    'hips': ['gluteal'],
  };

  static String? targetForPath(String path) => pathsByTarget.entries
      .where((entry) => entry.value.contains(path))
      .firstOrNull
      ?.key;

  static List<String> _paths(BodyMapGroup group) =>
      (group.targetId == null
          ? slugsByGroup[group.label]
          : pathsByTarget[group.targetId]) ??
      const [];
  static const red = Color(0xFFE5373A);
  static const yellow = Color(0xFFD9D93A);
  static const green = Color(0xFF3FAE49);
  static const rest = Color(0xFF222228);
  static const neutral = Color(0xFF565B64);
  static const neutralLight = Color(0xFF9CA3AF);

  static Color neutralFor(Brightness brightness) =>
      brightness == Brightness.dark ? neutral : neutralLight;

  static const slugsByGroup = <String, List<String>>{
    'Back': ['trapezius', 'upper-back', 'lower-back'],
    'Chest': ['chest'],
    'Shoulders': ['deltoids'],
    'Arms': ['biceps', 'triceps', 'forearm'],
    'Core': ['abs', 'obliques'],
    'Legs': [
      'adductors',
      'gluteal',
      'quadriceps',
      'hamstring',
      'calves',
      'tibialis',
    ],
  };

  static Color colorFor(String status) => switch (status) {
    'starting' || 'low' => red,
    'building' => yellow,
    'strong' => green,
    'rest' => rest,
    _ => neutral,
  };

  /// Distinct per-muscle hue used on the Home "Muscle Focus This Week" card
  /// so every muscle group has its own color instead of default heatmap red.
  static Color muscleColor(String label, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    return switch (label.trim().toLowerCase()) {
      'back' || 'back / wing' || 'trapezius' || 'erector spinae' =>
        dark ? const Color(0xFF00E5FF) : const Color(0xFF0891B2),
      'chest' => dark ? const Color(0xFF3B82F6) : const Color(0xFF2563EB),
      'shoulders' ||
      'shoulders & neck' ||
      'shoulder' ||
      'neck' => dark ? const Color(0xFFF59E0B) : const Color(0xFFD97706),
      'arms' ||
      'biceps' ||
      'triceps' ||
      'forearm' => dark ? const Color(0xFFA855F7) : const Color(0xFF7C3AED),
      'core' ||
      'abs / core' ||
      'full body' => dark ? const Color(0xFF22C55E) : const Color(0xFF16A34A),
      'legs' ||
      'lower body' ||
      'leg' ||
      'calf' ||
      'hips' ||
      'cardio' => dark ? const Color(0xFFFF8C42) : const Color(0xFFEA580C),
      _ => neutralFor(brightness),
    };
  }

  static String statusLabel(String status) => switch (status) {
    'starting' => 'Starting',
    'low' => 'Low',
    'building' => 'Building',
    'strong' => 'Strong',
    'rest' => 'Rest',
    _ => 'Unavailable',
  };

  static Map<String, Color> colors(BodyMapData data) => {
    for (final group in data.groups)
      for (final slug in _paths(group)) slug: colorFor(group.status),
  };

  static Map<String, num> sets(BodyMapData data) => {
    for (final group in data.groups)
      for (final slug in _paths(group)) slug: group.sets,
  };
}

class BodyMapLegend extends StatelessWidget {
  const BodyMapLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final textColor = colors.text.withValues(alpha: .8);
    const items = [
      ('Start / Low', BodyMapVisual.red),
      ('Building', BodyMapVisual.yellow),
      ('Strong', BodyMapVisual.green),
      ('Rest', BodyMapVisual.rest),
    ];
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 12,
      runSpacing: 6,
      children: [
        for (final (label, color) in items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: color == BodyMapVisual.rest
                      ? Border.all(
                          color: colors.text.withValues(alpha: .45),
                          width: 1.2,
                        )
                      : null,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: GymTypography.body(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: textColor,
                ),
              ),
            ],
          ),
      ],
    );
  }
}
