import 'dart:ui' show Color;

import '../domain/training_programs.dart';

TrainingProgram ownedTrainingProgramFromApi(
  Map<String, dynamic> detail, {
  Color accent = const Color(0xFFFF3D00),
}) => trainingProgramFromApi(
  Map<String, dynamic>.from(detail['currentVersion'] as Map),
  versionId: detail['currentVersionId'] as String,
  createdAtUtc: DateTime.tryParse(detail['createdAtUtc'] as String? ?? ''),
  versionIds: {
    for (final version in detail['versions'] as List? ?? const [])
      if (version is Map && version['id'] is String) version['id'] as String,
  },
  accent: accent,
);

TrainingProgram trainingProgramFromApi(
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
