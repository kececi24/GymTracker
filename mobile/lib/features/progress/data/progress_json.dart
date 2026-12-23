import '../domain/progress_models.dart';

ProgressData parseProgressData(Map<String, dynamic> json) => ProgressData(
  weeks: (json['weeks'] as List).map((x) => parseProgressWeek(x)).toList(),
  muscles: (json['muscles'] as List).map((x) => parseMuscleCount(x)).toList(),
  metrics: (json['metrics'] as List)
      .map((x) => parseExerciseMetric(x))
      .toList(),
  history: (json['history'] as List)
      .map((x) => parseWorkoutHistory(x))
      .toList(),
  currentWeightKg: (json['currentWeightKg'] as num?)?.toDouble(),
  weightPoints: (json['weightPoints'] as List? ?? const [])
      .map((x) => parseWeightPoint(x))
      .toList(),
  previousMuscles: (json['previousMuscles'] as List? ?? const [])
      .map((x) => parseMuscleCount(x))
      .toList(),
  badges: (json['badges'] as List? ?? const [])
      .map((x) => parseAchievementBadge(x))
      .toList(),
);

AchievementBadge parseAchievementBadge(dynamic value) {
  final json = value as Map<String, dynamic>;
  final earnedAtRaw = json['earnedAtUtc'] as String?;
  return AchievementBadge(
    id: json['id'] as String,
    title: json['title'] as String,
    description: json['description'] as String,
    ruleSummary: json['ruleSummary'] as String? ?? '',
    earned: json['earned'] as bool? ?? false,
    currentValue: (json['currentValue'] as num?)?.toInt() ?? 0,
    targetValue: (json['targetValue'] as num?)?.toInt() ?? 1,
    earnedAtUtc: earnedAtRaw == null ? null : DateTime.tryParse(earnedAtRaw),
  );
}

WeightPoint parseWeightPoint(dynamic value) {
  final json = value as Map<String, dynamic>;
  return WeightPoint(
    DateTime.parse(json['date'] as String),
    (json['weightKg'] as num).toDouble(),
  );
}

ProgressWeek parseProgressWeek(dynamic value) {
  final json = value as Map<String, dynamic>;
  return ProgressWeek(
    (json['sessions'] as num?)?.toInt(),
    (json['volumeKg'] as num?)?.toDouble(),
    startDate: json['startDate'] == null
        ? null
        : DateTime.parse(json['startDate'] as String),
    bodyweightRepetitions: (json['bodyweightRepetitions'] as num?)?.toInt(),
    weightedRepetitions: (json['weightedRepetitions'] as num?)?.toInt(),
  );
}

MuscleCount parseMuscleCount(dynamic value) {
  final json = value as Map<String, dynamic>;
  return MuscleCount(
    json['label'] as String,
    json['sets'] as int,
    targetId: json['targetId'] as String?,
  );
}

BodyMapData parseBodyMapData(Map<String, dynamic> json) => BodyMapData(
  hasWorkoutHistory: json['hasWorkoutHistory'] as bool,
  groups: (json['groups'] as List)
      .map((item) => parseBodyMapGroup(item as Map<String, dynamic>))
      .toList(),
  previousWeekGroups: (json['previousWeekGroups'] as List? ?? const [])
      .map((item) => parseBodyMapGroup(item as Map<String, dynamic>))
      .toList(),
);

BodyMapGroup parseBodyMapGroup(Map<String, dynamic> json) => BodyMapGroup(
  json['label'] as String,
  json['sets'] as int,
  json['status'] as String,
  targetId: json['targetId'] as String?,
);

ExerciseMetric parseExerciseMetric(dynamic value) {
  final json = value as Map<String, dynamic>;
  return ExerciseMetric(
    json['label'] as String,
    (json['weeklyBestKg'] as List? ?? const [])
        .map((x) => (x as num?)?.toDouble())
        .toList(),
    exerciseId: json['exerciseId'] as String?,
    weeklyBestRepetitions: (json['weeklyBestRepetitions'] as List? ?? const [])
        .map((x) => (x as num?)?.toInt())
        .toList(),
    bestLoadKg: (json['bestLoadKg'] as num?)?.toDouble(),
    bestRepetitions: (json['bestRepetitions'] as num?)?.toInt(),
  );
}

WorkoutHistory parseWorkoutHistory(dynamic value) {
  final json = value as Map<String, dynamic>;
  return WorkoutHistory(
    DateTime.parse(json['performedAtUtc'] as String),
    (json['sets'] as List).map((x) => parseWorkoutHistorySet(x)).toList(),
    id: json['id'] as String?,
    programVersionId: json['programVersionId'] as String?,
    programName: json['programName'] as String?,
  );
}

WorkoutHistorySet parseWorkoutHistorySet(dynamic value) {
  final json = value as Map<String, dynamic>;
  return WorkoutHistorySet(
    json['exerciseId'] as String,
    json['repetitions'] as int,
    (json['loadKg'] as num?)?.toDouble(),
    exerciseName: json['exerciseName'] as String?,
    primaryMuscleGroup: json['primaryMuscleGroup'] as String?,
  );
}
