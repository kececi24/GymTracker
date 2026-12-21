import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/local_workout_repository.dart';
import '../../profile/data/goals_preferences_repository.dart';
import '../domain/progress_models.dart';

const maxSelectedExerciseRecords = 5;

enum ExerciseRecordSelectionScope {
  progress('progress', 'progressExerciseRecordIds'),
  profile('profile', 'profilePersonalRecordIds');

  const ExerciseRecordSelectionScope(this.cacheKey, this.apiField);

  final String cacheKey;
  final String apiField;
}

@immutable
class ExerciseRecordSelections {
  const ExerciseRecordSelections({
    this.progressIds = const [],
    this.profileIds = const [],
  });

  final List<String> progressIds;
  final List<String> profileIds;

  List<String> idsFor(ExerciseRecordSelectionScope scope) => switch (scope) {
    ExerciseRecordSelectionScope.progress => progressIds,
    ExerciseRecordSelectionScope.profile => profileIds,
  };

  ExerciseRecordSelections withScope(
    ExerciseRecordSelectionScope scope,
    List<String> ids,
  ) => switch (scope) {
    ExerciseRecordSelectionScope.progress => ExerciseRecordSelections(
      progressIds: ids,
      profileIds: profileIds,
    ),
    ExerciseRecordSelectionScope.profile => ExerciseRecordSelections(
      progressIds: progressIds,
      profileIds: ids,
    ),
  };
}

List<String> normalizeExerciseRecordSelection(Iterable<String> rawIds) {
  final result = <String>[];
  final seen = <String>{};
  for (final raw in rawIds) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || !seen.add(trimmed)) continue;
    result.add(trimmed);
    if (result.length >= maxSelectedExerciseRecords) break;
  }
  return List.unmodifiable(result);
}

/// Resolves the up-to-5 [ExerciseMetric] items displayed in Progress -> Exercise
/// Records.
///
/// - When [selectedIds] is non-empty, resolves each selected exercise in order,
///   synthesizing an empty (0-set) metric from [catalogue] when no sets were
///   logged in the selected period and silently skipping orphaned IDs.
/// - When [selectedIds] is empty (or all selected IDs were orphaned), displays
///   at most 5 performed exercises from [metrics] sorted alphabetically.
List<ExerciseMetric> resolveProgressExerciseRecords({
  required List<ExerciseMetric> metrics,
  required List<String> selectedIds,
  required List<Map<String, dynamic>> catalogue,
  required int periodWeeks,
}) {
  final metricsById = <String, ExerciseMetric>{
    for (final metric in metrics)
      if (metric.exerciseId != null && metric.exerciseId!.isNotEmpty)
        metric.exerciseId!: metric,
  };
  final catalogueNamesById = <String, String>{
    for (final item in catalogue)
      if (item['id'] case final String id when id.isNotEmpty)
        if (item['name'] case final String name when name.isNotEmpty) id: name,
  };

  if (selectedIds.isNotEmpty) {
    final resolved = <ExerciseMetric>[];
    final seen = <String>{};
    for (final id in selectedIds) {
      if (!seen.add(id)) continue;
      final existing = metricsById[id];
      if (existing != null) {
        resolved.add(existing);
      } else if (catalogueNamesById[id] case final name?) {
        resolved.add(
          ExerciseMetric(
            name,
            List<double?>.filled(periodWeeks, null),
            exerciseId: id,
            weeklyBestRepetitions: List<int?>.filled(periodWeeks, null),
          ),
        );
      }
      if (resolved.length >= maxSelectedExerciseRecords) break;
    }
    if (resolved.isNotEmpty) return resolved;
  }

  final alphabetical = List<ExerciseMetric>.of(metrics)
    ..sort((a, b) {
      final byLabel = a.label.toLowerCase().compareTo(b.label.toLowerCase());
      if (byLabel != 0) return byLabel;
      final exactLabel = a.label.compareTo(b.label);
      if (exactLabel != 0) return exactLabel;
      return (a.exerciseId ?? '').compareTo(b.exerciseId ?? '');
    });
  return alphabetical.take(maxSelectedExerciseRecords).toList(growable: false);
}

/// Resolves the up-to-5 exercise IDs displayed in Profile -> Personal Records.
///
/// - When [selectedIds] is non-empty, returns known exercises in the user's
///   selected order (including exercises with 0 logged workouts if present in
///   [exerciseNames]) while silently skipping orphaned IDs.
/// - When [selectedIds] is empty (or all selected IDs were orphaned), returns
///   up to 5 recorded exercises sorted alphabetically by display name.
List<String> resolveProfilePersonalRecordIds({
  required Iterable<String> recordedExerciseIds,
  required List<String> selectedIds,
  required Map<String, String> exerciseNames,
  required Map<String, ExerciseMetric> metricsByExercise,
}) {
  final recordedSet = recordedExerciseIds.toSet();
  String displayName(String id) =>
      exerciseNames[id] ??
      metricsByExercise[id]?.label ??
      id.replaceAll('-', ' ');

  if (selectedIds.isNotEmpty) {
    final resolved = <String>[];
    final seen = <String>{};
    for (final id in selectedIds) {
      if (!seen.add(id)) continue;
      if (recordedSet.contains(id) || exerciseNames.containsKey(id)) {
        resolved.add(id);
      }
      if (resolved.length >= maxSelectedExerciseRecords) break;
    }
    if (resolved.isNotEmpty) return resolved;
  }

  final alphabetical = recordedSet.toList()
    ..sort((a, b) {
      final byName = displayName(a)
          .toLowerCase()
          .compareTo(displayName(b).toLowerCase());
      if (byName != 0) return byName;
      return a.compareTo(b);
    });
  return alphabetical.take(maxSelectedExerciseRecords).toList(growable: false);
}

class ExerciseRecordSelectionsController
    extends Notifier<ExerciseRecordSelections> {
  int _generation = 0;

  @override
  ExerciseRecordSelections build() => const ExerciseRecordSelections();

  void reset() {
    _generation++;
    state = const ExerciseRecordSelections();
  }

  Future<void> loadForAccount(String? uid) async {
    final generation = ++_generation;
    final repo = ref.read(goalsPreferencesRepositoryProvider);

    if (uid != null && uid.isNotEmpty) {
      try {
        final db = ref.read(workoutDatabaseProvider);
        final cachedProgress = await db.loadExerciseRecordSelection(
          uid,
          ExerciseRecordSelectionScope.progress.cacheKey,
        );
        final cachedProfile = await db.loadExerciseRecordSelection(
          uid,
          ExerciseRecordSelectionScope.profile.cacheKey,
        );
        if (generation != _generation) return;
        if (cachedProgress != null || cachedProfile != null) {
          state = ExerciseRecordSelections(
            progressIds: normalizeExerciseRecordSelection(
              cachedProgress ?? state.progressIds,
            ),
            profileIds: normalizeExerciseRecordSelection(
              cachedProfile ?? state.profileIds,
            ),
          );
        }
      } catch (_) {
        // Local cache is best-effort.
      }
    }

    try {
      final prefs = await repo.loadPreferences();
      if (generation != _generation) return;
      final progressIds = normalizeExerciseRecordSelection(
        prefs.progressExerciseRecordIds,
      );
      final profileIds = normalizeExerciseRecordSelection(
        prefs.profilePersonalRecordIds,
      );
      state = ExerciseRecordSelections(
        progressIds: progressIds,
        profileIds: profileIds,
      );
      if (uid != null && uid.isNotEmpty) {
        await _cacheBoth(
          ref.read(workoutDatabaseProvider),
          uid,
          progressIds,
          profileIds,
        );
      }
    } catch (_) {
      // Keep cached/current state when offline or when preferences endpoint is unavailable.
    }
  }

  Future<void> saveSelection({
    required String? uid,
    required ExerciseRecordSelectionScope scope,
    required List<String> ids,
  }) async {
    final normalized = normalizeExerciseRecordSelection(ids);
    final repo = ref.read(goalsPreferencesRepositoryProvider);
    final updated = await repo.updatePreferences({scope.apiField: normalized});
    final persisted = normalizeExerciseRecordSelection(switch (scope) {
      ExerciseRecordSelectionScope.progress =>
        updated.progressExerciseRecordIds,
      ExerciseRecordSelectionScope.profile => updated.profilePersonalRecordIds,
    });
    state = state.withScope(scope, persisted);
    if (uid != null && uid.isNotEmpty) {
      try {
        await ref
            .read(workoutDatabaseProvider)
            .cacheExerciseRecordSelection(uid, scope.cacheKey, persisted);
      } catch (_) {
        // Saved remote state still applies if local cache write fails.
      }
    }
  }

  Future<void> _cacheBoth(
    dynamic db,
    String uid,
    List<String> progressIds,
    List<String> profileIds,
  ) async {
    try {
      await db.cacheExerciseRecordSelection(
        uid,
        ExerciseRecordSelectionScope.progress.cacheKey,
        progressIds,
      );
      await db.cacheExerciseRecordSelection(
        uid,
        ExerciseRecordSelectionScope.profile.cacheKey,
        profileIds,
      );
    } catch (_) {
      // Best-effort cache write.
    }
  }
}

final exerciseRecordSelectionsProvider =
    NotifierProvider<
      ExerciseRecordSelectionsController,
      ExerciseRecordSelections
    >(ExerciseRecordSelectionsController.new);
