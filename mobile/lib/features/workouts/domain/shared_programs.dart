class SharedProgramSummary {
  const SharedProgramSummary({required this.id, required this.title});

  final String id;
  final String title;
}

class SharedProgramPage {
  const SharedProgramPage({required this.items, this.nextCursor});

  final List<SharedProgramSummary> items;
  final String? nextCursor;
}

class SharedProgramExercise {
  const SharedProgramExercise({
    required this.exerciseId,
    required this.name,
    required this.targetSets,
    required this.targetReps,
    this.targetLoadKg,
    this.restSeconds,
  });

  final String exerciseId;
  final String name;
  final int targetSets;
  final int targetReps;
  final double? targetLoadKg;
  final int? restSeconds;

  bool hasSameTargets(SharedProgramExercise other) =>
      exerciseId == other.exerciseId &&
      targetSets == other.targetSets &&
      targetReps == other.targetReps &&
      targetLoadKg == other.targetLoadKg &&
      restSeconds == other.restSeconds;
}

/// The only parts of a program that other people can see.
class SharedProgram {
  const SharedProgram({
    required this.id,
    required this.title,
    required this.exercises,
    this.versionId,
  });

  final String id;
  final String title;
  final List<SharedProgramExercise> exercises;

  /// The saved version shown, known only for the caller's own program.
  final String? versionId;

  bool hasSameContent(SharedProgram other) {
    if (title != other.title || exercises.length != other.exercises.length) {
      return false;
    }
    for (final (index, exercise) in exercises.indexed) {
      if (!exercise.hasSameTargets(other.exercises[index])) return false;
    }
    return true;
  }
}

/// The plan was unpublished, archived, or never public.
class SharedProgramUnavailable implements Exception {
  const SharedProgramUnavailable();
}

/// The server refused the request and explained why.
class SharedProgramRejected implements Exception {
  const SharedProgramRejected(this.message);

  final String message;
}

abstract interface class SharedProgramRepository {
  Future<SharedProgramPage> browse({String? afterId});

  /// Throws [SharedProgramUnavailable] when the plan is not public.
  Future<SharedProgram> publishedProgram(String programId);

  /// The latest saved version of the caller's own program, public fields only.
  Future<SharedProgram> ownedProgram(String programId);

  /// Makes [versionId] the public version, replacing any older one.
  ///
  /// Throws [SharedProgramRejected] and changes nothing when the program has a
  /// newer version than the one the owner previewed.
  Future<void> publish(String programId, {required String versionId});

  Future<void> unpublish(String programId);

  /// Copies a public plan into the caller's programs and returns the new ID.
  ///
  /// Calling this again after a failure retries the same import, even after an
  /// app restart, so an import that reached the server before the connection
  /// dropped is not duplicated.
  Future<String> importProgram(String programId);
}
