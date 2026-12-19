import 'package:flutter/foundation.dart';

@immutable
class MuscleFocusValue {
  const MuscleFocusValue({
    required this.label,
    required this.value,
    required this.colorRole,
    this.sets = 0,
    this.targetId,
  });

  final String label;
  final double value;
  final MuscleColorRole colorRole;
  final int sets;
  final String? targetId;
}

enum MuscleColorRole { accent, peach, electric, purple, green, amber }

@immutable
class WeekActivity {
  const WeekActivity({required this.label, required this.percent});

  final String label;
  final double percent;
}
