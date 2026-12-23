import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/features/profile/domain/profile_training_metrics.dart';

void main() {
  test('training volume requires every weekly total', () {
    expect(totalTrainingVolume([]), isNull);
    expect(totalTrainingVolume([12, null, 15]), isNull);
    expect(totalTrainingVolume([12.5, 0, 15]), 27.5);
  });

  test('streak counts consecutive local dates through today or yesterday', () {
    final today = DateTime(2026, 12, 19, 15);
    final dates = [
      DateTime(2026, 12, 18, 9),
      DateTime(2026, 12, 18, 14),
      DateTime(2026, 12, 17, 10),
      DateTime(2026, 12, 15, 10),
    ];

    expect(workoutStreak(dates, today: today), 2);
    expect(workoutStreak([today, ...dates], today: today), 3);
    expect(workoutStreak(dates.skip(2), today: today), 0);
  });

  test('personal records track reps and load separately and retain ties', () {
    final first = DateTime.utc(2026, 12, 14);
    final second = DateTime.utc(2026, 12, 15);
    final records = {
      for (final record in personalRecords([
        (
          exerciseId: 'squat',
          repetitions: 10,
          loadKg: 70.0,
          performedAt: first,
        ),
        (
          exerciseId: 'squat',
          repetitions: 10,
          loadKg: 80.0,
          performedAt: second,
        ),
        (
          exerciseId: 'pull-up',
          repetitions: 6,
          loadKg: null,
          performedAt: second,
        ),
      ]))
        (record.exerciseId, record.unit): (record.value, record.performedAt),
    };

    expect(records, {
      ('squat', 'reps'): (10.0, first),
      ('squat', 'kg'): (80.0, second),
      ('pull-up', 'reps'): (6.0, second),
    });
  });
}
