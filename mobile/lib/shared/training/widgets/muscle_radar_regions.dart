import '../../../features/progress/domain/progress_models.dart';
import '../../../features/workouts/domain/exercise_targets.dart';

/// Display-only regions for the simplified radar. Exercise targets stay intact.
abstract final class MuscleRadarRegions {
  static const labels = <String>[
    'Chest',
    'Back',
    'Shoulders & Neck',
    'Arms',
    'Core',
    'Lower Body',
  ];

  static const _regionByTarget = <String, String>{
    'chest': 'Chest',
    'trapezius': 'Back',
    'back-wing': 'Back',
    'erector-spinae': 'Back',
    'shoulder': 'Shoulders & Neck',
    'neck': 'Shoulders & Neck',
    'biceps': 'Arms',
    'triceps': 'Arms',
    'forearm': 'Arms',
    'abs-core': 'Core',
    'leg': 'Lower Body',
    'calf': 'Lower Body',
    'hips': 'Lower Body',
  };

  static String? _regionFor(BodyMapGroup group) {
    final byId = _regionByTarget[group.targetId];
    if (byId != null) return byId;
    final label = group.label.trim().toLowerCase();
    for (final entry in exerciseTargetLabels.entries) {
      if (entry.value.toLowerCase() == label) {
        return _regionByTarget[entry.key];
      }
    }
    // Older presentation fixtures can already contain broad groups.
    return switch (label) {
      'chest' => 'Chest',
      'back' => 'Back',
      'shoulders' || 'shoulders & neck' => 'Shoulders & Neck',
      'arms' => 'Arms',
      'core' => 'Core',
      'legs' || 'lower body' => 'Lower Body',
      _ => null,
    };
  }

  static List<BodyMapGroup> aggregate(Iterable<BodyMapGroup> targets) {
    final counts = {for (final label in labels) label: 0};
    for (final target in targets) {
      final region = _regionFor(target);
      if (region != null) counts[region] = counts[region]! + target.sets;
    }
    return [
      for (final label in labels) BodyMapGroup(label, counts[label]!, 'rest'),
    ];
  }
}
