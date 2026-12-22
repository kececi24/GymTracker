class ProgressData {
  const ProgressData({
    required this.weeks,
    required this.muscles,
    required this.metrics,
    required this.history,
    this.currentWeightKg,
    this.weightPoints = const [],
    this.previousMuscles = const [],
    this.badges = const [],
  });
  final List<ProgressWeek> weeks;
  final List<MuscleCount> muscles;
  final List<ExerciseMetric> metrics;
  final List<WorkoutHistory> history;
  final double? currentWeightKg;
  final List<WeightPoint> weightPoints;
  final List<MuscleCount> previousMuscles;
  final List<AchievementBadge> badges;
}

class AchievementBadge {
  const AchievementBadge({
    required this.id,
    required this.title,
    required this.description,
    required this.ruleSummary,
    required this.earned,
    required this.currentValue,
    required this.targetValue,
    this.earnedAtUtc,
  });

  final String id;
  final String title;
  final String description;
  final String ruleSummary;
  final bool earned;
  final int currentValue;
  final int targetValue;
  final DateTime? earnedAtUtc;

  double get progress =>
      targetValue <= 0 ? 0 : (currentValue / targetValue).clamp(0.0, 1.0);
}

class WeightPoint {
  const WeightPoint(this.date, this.weightKg);

  final DateTime date;
  final double weightKg;
}

class ProgressWeek {
  const ProgressWeek(
    this.sessions,
    this.volumeKg, {
    this.startDate,
    this.bodyweightRepetitions,
    this.weightedRepetitions,
  });

  final DateTime? startDate;
  final int? sessions;
  final double? volumeKg;
  final int? bodyweightRepetitions;
  final int? weightedRepetitions;
}

class MuscleCount {
  const MuscleCount(this.label, this.sets, {this.targetId});
  final String? targetId;
  final String label;
  final int sets;
}

class BodyMapData {
  const BodyMapData({
    required this.hasWorkoutHistory,
    required this.groups,
    this.previousWeekGroups = const [],
  });
  final bool hasWorkoutHistory;
  final List<BodyMapGroup> groups;
  final List<BodyMapGroup> previousWeekGroups;
}

class BodyMapGroup {
  const BodyMapGroup(this.label, this.sets, this.status, {this.targetId});
  final String? targetId;
  final String label;
  final int sets;
  final String status;
}

class ExerciseMetric {
  const ExerciseMetric(
    this.label,
    this.weeklyBestKg, {
    this.exerciseId,
    this.weeklyBestRepetitions = const [],
    this.bestLoadKg,
    this.bestRepetitions,
  });

  final String label;
  final String? exerciseId;
  final List<double?> weeklyBestKg;
  final List<int?> weeklyBestRepetitions;
  final double? bestLoadKg;
  final int? bestRepetitions;
}

class WorkoutHistory {
  const WorkoutHistory(
    this.performedAtUtc,
    this.sets, {
    this.id,
    this.programVersionId,
    this.programName,
  });
  final String? id;
  final String? programVersionId;
  final String? programName;
  final DateTime performedAtUtc;
  final List<WorkoutHistorySet> sets;
}

class WorkoutHistorySet {
  const WorkoutHistorySet(
    this.exerciseId,
    this.repetitions,
    this.loadKg, {
    this.exerciseName,
    this.primaryMuscleGroup,
  });
  final String exerciseId;
  final int repetitions;
  final double? loadKg;
  final String? exerciseName;
  final String? primaryMuscleGroup;
}
