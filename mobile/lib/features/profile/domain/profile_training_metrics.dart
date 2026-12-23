typedef ProfileTrainingSet = ({
  String exerciseId,
  int repetitions,
  double? loadKg,
  DateTime performedAt,
});

typedef ProfileRecord = ({
  String exerciseId,
  double value,
  DateTime performedAt,
  String unit,
});

double? totalTrainingVolume(Iterable<double?> weeklyVolumes) {
  if (weeklyVolumes.isEmpty) return null;
  var total = 0.0;
  for (final volume in weeklyVolumes) {
    if (volume == null) return null;
    total += volume;
  }
  return total;
}

int workoutStreak(
  Iterable<DateTime> localWorkoutDates, {
  required DateTime today,
}) {
  final days = {
    for (final date in localWorkoutDates)
      DateTime(date.year, date.month, date.day),
  };
  var day = DateTime(today.year, today.month, today.day);
  if (!days.contains(day)) day = day.subtract(const Duration(days: 1));
  var count = 0;
  while (days.contains(day)) {
    count++;
    day = day.subtract(const Duration(days: 1));
  }
  return count;
}

Iterable<ProfileRecord> personalRecords(Iterable<ProfileTrainingSet> sets) {
  final records = <(String, String), ProfileRecord>{};
  for (final set in sets) {
    final load = set.loadKg;
    for (final (value, unit) in [
      (set.repetitions.toDouble(), 'reps'),
      if (load != null && load > 0) (load, 'kg'),
    ]) {
      final key = (set.exerciseId, unit);
      final current = records[key];
      if (current == null || value > current.value) {
        records[key] = (
          exerciseId: set.exerciseId,
          value: value,
          performedAt: set.performedAt,
          unit: unit,
        );
      }
    }
  }
  return records.values;
}
