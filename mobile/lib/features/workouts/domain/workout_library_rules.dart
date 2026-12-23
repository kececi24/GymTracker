import 'training_programs.dart';

Map<TrainingProgram, int> lastUsedPrograms(
  List<TrainingProgram> programs,
  List<Map<String, dynamic>> history,
) {
  final lastUsedByVersion = <String, DateTime>{};
  for (final workout in history) {
    final version = workout['programVersionId'];
    final performed = workout['performedAtUtc'];
    if (version is! String || performed is! String) continue;
    final date = DateTime.tryParse(performed);
    if (date == null) continue;
    final previous = lastUsedByVersion[version];
    if (previous == null || date.isAfter(previous)) {
      lastUsedByVersion[version] = date;
    }
  }

  int lastUsed(TrainingProgram program) {
    var latest = 0;
    for (final version in {...program.versionIds, ?program.versionId}) {
      final date = lastUsedByVersion[version]?.millisecondsSinceEpoch ?? 0;
      if (date > latest) latest = date;
    }
    return latest;
  }

  return {for (final program in programs) program: lastUsed(program)};
}

void sortMyPrograms(
  List<TrainingProgram> programs,
  Map<TrainingProgram, int> lastUsed, {
  required bool recentlyUsed,
}) {
  programs.sort((a, b) {
    if (recentlyUsed) {
      final recent = lastUsed[b]!.compareTo(lastUsed[a]!);
      if (recent != 0) return recent;
    }
    final created = (b.createdAtUtc?.millisecondsSinceEpoch ?? 0).compareTo(
      a.createdAtUtc?.millisecondsSinceEpoch ?? 0,
    );
    return created == 0 ? a.name.compareTo(b.name) : created;
  });
}

String? exerciseRegion(Map<String, dynamic> exercise) {
  final target = exercise['primaryTarget'];
  final region = target is Map ? (target['label'] as String?)?.trim() : null;
  if (region != null && region.isNotEmpty) return region;
  final group = (exercise['primaryMuscleGroup'] as String?)?.trim();
  return group == null || group.isEmpty ? null : group;
}
