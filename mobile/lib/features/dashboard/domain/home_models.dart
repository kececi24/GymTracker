import 'package:flutter/foundation.dart';

@immutable
class WorkoutSummary {
  const WorkoutSummary({
    required this.name,
    required this.sets,
    required this.reps,
    required this.weight,
    required this.muscles,
  });

  final String name;
  final int sets;
  final int reps;
  final String weight;
  final String muscles;
}

@immutable
class MuscleFocusValue {
  const MuscleFocusValue({
    required this.label,
    required this.value,
    required this.colorRole,
    this.sets = 0,
  });

  final String label;
  final double value;
  final MuscleColorRole colorRole;
  final int sets;
}

enum MuscleColorRole { accent, peach, electric, purple, green, amber }

@immutable
class ProgressMetric {
  const ProgressMetric({
    required this.label,
    required this.percent,
    required this.colorRole,
  });

  final String label;
  final int percent;
  final MuscleColorRole colorRole;
}

@immutable
class WeekActivity {
  const WeekActivity({required this.label, required this.percent});

  final String label;
  final double percent;
}
