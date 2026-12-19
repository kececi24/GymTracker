import 'package:flutter/material.dart';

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
  int get minutes => 60;
  int get calories => 0;

  factory TrainingProgram.fromApi(
    Map<String, dynamic> json, {
    String? versionId,
    Color accent = const Color(0xFFFF3D00),
  }) {
    final exercises = (json['exercises'] as List? ?? [])
        .cast<Map<String, dynamic>>();
    return TrainingProgram(
      id: json['id'] as String? ?? json['programId'] as String? ?? '',
      name: json['name'] as String,
      category: json['recommendedExperienceLevel'] as String? ?? 'My Program',
      description: json['description'] as String? ?? '',
      moves: exercises
          .map((e) => e['exerciseName'] as String? ?? e['exerciseId'] as String)
          .toList(),
      exerciseIds: exercises.map((e) => e['exerciseId'] as String).toList(),
      targetSets: exercises.map((e) => e['targetSets'] as int).toList(),
      targetReps: exercises.map((e) => e['targetReps'] as int).toList(),
      targetLoads: exercises
          .map((e) => (e['targetLoadKg'] as num?)?.toDouble())
          .toList(),
      restSeconds: exercises.map((e) => e['restSeconds'] as int?).toList(),
      accent: accent,
      versionId: versionId,
    );
  }
}

class MovementRecord {
  const MovementRecord(this.date, this.weight, this.reps);
  final String date;
  final String weight;
  final int reps;
}
