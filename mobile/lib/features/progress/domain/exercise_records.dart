import 'progress_models.dart';

List<double?> weeklyBestFromHistory(
  ProgressData data,
  ExerciseMetric record, {
  required bool reps,
}) {
  final best = List<double?>.filled(data.weeks.length, null);
  for (final workout in data.history) {
    final day = _dateOnly(workout.performedAtUtc.toLocal());
    final index = data.weeks.indexWhere((week) {
      final start = week.startDate;
      if (start == null) return false;
      final firstDay = _dateOnly(start);
      final nextWeek = DateTime(start.year, start.month, start.day + 7);
      return !day.isBefore(firstDay) && day.isBefore(nextWeek);
    });
    if (index < 0) continue;
    for (final set in workout.sets) {
      final matches = record.exerciseId != null
          ? set.exerciseId == record.exerciseId
          : set.exerciseName == record.label;
      if (!matches) continue;
      final value = reps ? set.repetitions.toDouble() : set.loadKg;
      if (value != null && (best[index] == null || value > best[index]!)) {
        best[index] = value;
      }
    }
  }
  return best;
}

DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);
