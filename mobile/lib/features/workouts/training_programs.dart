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

  factory TrainingProgram.fromOwnedApi(
    Map<String, dynamic> detail, {
    Color accent = const Color(0xFFFF3D00),
  }) => TrainingProgram.fromApi(
    Map<String, dynamic>.from(detail['currentVersion'] as Map),
    versionId: detail['currentVersionId'] as String,
    createdAtUtc: DateTime.tryParse(detail['createdAtUtc'] as String? ?? ''),
    versionIds: {
      for (final version in detail['versions'] as List? ?? const [])
        if (version is Map && version['id'] is String) version['id'] as String,
    },
    accent: accent,
  );

  factory TrainingProgram.fromApi(
    Map<String, dynamic> json, {
    String? versionId,
    DateTime? createdAtUtc,
    Set<String> versionIds = const {},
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
      createdAtUtc: createdAtUtc,
      versionIds: versionIds,
    );
  }
}

class MovementRecord {
  const MovementRecord(this.date, this.weight, this.reps);
  final String date;
  final String weight;
  final int reps;
}
