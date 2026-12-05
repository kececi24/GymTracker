import 'package:flutter/foundation.dart';
import 'package:vector_math/vector_math.dart';

@immutable
class BodyMeasurements {
  const BodyMeasurements({
    this.biceps = 38,
    this.height = 180,
    this.chest = 104,
  });

  final double biceps;
  final double height;
  final double chest;

  BodyMeasurements copyWith({double? biceps, double? height, double? chest}) {
    return BodyMeasurements(
      biceps: biceps ?? this.biceps,
      height: height ?? this.height,
      chest: chest ?? this.chest,
    );
  }

  Vector3 get modelScale {
    final armScale = biceps / 35;
    final heightScale = height / 175;
    final chestScale = chest / 100;
    return Vector3(chestScale * armScale, heightScale, chestScale);
  }
}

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
