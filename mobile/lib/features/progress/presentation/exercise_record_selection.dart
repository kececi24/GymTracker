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
  String? _uid;
  int _generation = 0;
  int _loadRevision = 0;
  final _revisions = <ExerciseRecordSelectionScope, int>{};
  final _writes = <ExerciseRecordSelectionScope, Future<void>>{};

  @override
  ExerciseRecordSelections build() => const ExerciseRecordSelections();

  void reset() {
    _generation++;
    _uid = null;
    _writes.clear();
    _revisions.clear();
    state = const ExerciseRecordSelections();
  }

  void _selectAccount(String? uid) {
    if (_uid == uid) return;
    reset();
    _uid = uid;
  }

  Future<void> loadForAccount(String? uid) async {
    _selectAccount(uid);
    final generation = _generation;
    final load = ++_loadRevision;
    final revisions = Map.of(_revisions);
    final busy = _writes.keys.toSet();
    bool accepts(ExerciseRecordSelectionScope scope) =>
        generation == _generation &&
        load == _loadRevision &&
        !busy.contains(scope) &&
        revisions[scope] == _revisions[scope];

    final repo = ref.read(goalsPreferencesRepositoryProvider);
    if (uid != null && uid.isNotEmpty) {
      try {
        final db = ref.read(workoutDatabaseProvider);
        for (final scope in ExerciseRecordSelectionScope.values) {
          if (!accepts(scope)) continue;
          final cached = await db.loadExerciseRecordSelection(
            uid,
            scope.cacheKey,
          );
          if (cached != null && accepts(scope)) {
            state = state.withScope(
              scope,
              normalizeExerciseRecordSelection(cached),
            );
          }
        }
      } catch (_) {
        // Local cache is best-effort.
      }
    }

    if (generation != _generation || load != _loadRevision) return;
    try {
      final prefs = await repo.loadPreferences();
      for (final scope in ExerciseRecordSelectionScope.values) {
        if (!accepts(scope)) continue;
        final ids = normalizeExerciseRecordSelection(switch (scope) {
          ExerciseRecordSelectionScope.progress =>
            prefs.progressExerciseRecordIds,
          ExerciseRecordSelectionScope.profile =>
            prefs.profilePersonalRecordIds,
        });
        state = state.withScope(scope, ids);
        await _cache(uid, scope, ids);
      }
    } catch (_) {
      // Keep cached/current state when the server is unavailable.
    }
  }

  Future<void> saveSelection({
    required String? uid,
    required ExerciseRecordSelectionScope scope,
    required List<String> ids,
  }) async {
    _selectAccount(uid);
    final generation = _generation;
    final revision = (_revisions[scope] ?? 0) + 1;
    _revisions[scope] = revision;
    final previous = _writes[scope];
    final normalized = normalizeExerciseRecordSelection(ids);
    bool current() =>
        generation == _generation && _revisions[scope] == revision;
    Future<void> apply() async {
      // Serialize edits to one scope so their server-side order also matches
      // the user's intent. Other scopes and other accounts are independent.
      if (previous != null) {
        try {
          await previous;
        } catch (_) {
          /* The newer edit can still succeed. */
        }
      }
      if (!current()) return;
      final updated = await ref
          .read(goalsPreferencesRepositoryProvider)
          .updatePreferences({scope.apiField: normalized});
      if (!current()) return;
      final persisted = normalizeExerciseRecordSelection(switch (scope) {
        ExerciseRecordSelectionScope.progress =>
          updated.progressExerciseRecordIds,
        ExerciseRecordSelectionScope.profile =>
          updated.profilePersonalRecordIds,
      });
      state = state.withScope(scope, persisted);
      await _cache(uid, scope, persisted);
    }

    final write = apply();
    _writes[scope] = write;
    try {
      await write;
    } finally {
      if (identical(_writes[scope], write)) _writes.remove(scope);
    }
  }

  Future<void> _cache(
    String? uid,
    ExerciseRecordSelectionScope scope,
    List<String> ids,
  ) async {
    if (uid == null || uid.isEmpty) return;
    try {
      await ref
          .read(workoutDatabaseProvider)
          .cacheExerciseRecordSelection(uid, scope.cacheKey, ids);
    } catch (_) {
      // Saved remote state still applies if the local cache write fails.
    }
  }
}

final exerciseRecordSelectionsProvider =
    NotifierProvider<
      ExerciseRecordSelectionsController,
      ExerciseRecordSelections
    >(ExerciseRecordSelectionsController.new);
