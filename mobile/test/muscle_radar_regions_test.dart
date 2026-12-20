import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/features/dashboard/presentation/widgets/muscle_radar_regions.dart';
import 'package:gymtracker/features/progress/domain/progress_models.dart';
import 'package:gymtracker/features/workouts/domain/exercise_targets.dart';

void main() {
  test(
    'regional radar sums anatomical targets without changing target data',
    () {
      final targets = [
        for (final (index, entry) in exerciseTargetLabels.entries.indexed)
          BodyMapGroup(entry.value, index + 1, 'low', targetId: entry.key),
      ];

      final regions = MuscleRadarRegions.aggregate(targets);
      expect(
        {for (final region in regions) region.label: region.sets},
        {
          'Chest': 4,
          'Back': 2 + 5 + 6,
          'Shoulders & Neck': 1 + 3,
          'Arms': 7 + 8 + 9,
          'Core': 10,
          'Lower Body': 11 + 12 + 13,
        },
      );
      expect(targets, hasLength(15));
      expect(targets[13].targetId, 'cardio');
      expect(targets[14].targetId, 'full-body');
      expect(targets[13].sets, 14);
      expect(targets[14].sets, 15);
    },
  );

  test('regional radar keeps six zero spokes for a new account', () {
    final regions = MuscleRadarRegions.aggregate(const []);
    expect(regions, hasLength(6));
    expect(regions.every((region) => region.sets == 0), isTrue);
  });
}
