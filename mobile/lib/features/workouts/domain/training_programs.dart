import 'dart:ui' show Color;

double? defaultExerciseLoadKg(String? category) =>
    category?.trim().toLowerCase() == 'resistance' ? 10.0 : null;

class TrainingProgram {
  const TrainingProgram({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    required this.moves,
    required this.exerciseIds,
    required this.targetSets,
    required this.targetReps,
    required this.targetLoads,
    required this.accent,
    this.versionId,
    this.createdAtUtc,
    this.versionIds = const {},
    this.restSeconds = const [],
  });

  final String id;
  final String name;
  final String category;
  final String description;
  final List<String> moves;
  final List<String> exerciseIds;
  final List<int> targetSets;
  final List<int> targetReps;
  final List<double?> targetLoads;
  final List<int?> restSeconds;
  final Color accent;
  final String? versionId;
  final DateTime? createdAtUtc;
  final Set<String> versionIds;
  int get minutes => 60;
  int get calories => 0;
}

class MovementRecord {
  const MovementRecord(this.date, this.weight, this.reps);
  final String date;
  final String weight;
  final int reps;
}
