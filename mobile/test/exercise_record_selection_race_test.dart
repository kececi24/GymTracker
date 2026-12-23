import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/storage/local_workout_repository.dart';
import 'package:gymtracker/features/profile/data/goals_preferences_repository.dart';
import 'package:gymtracker/features/profile/domain/goals_preferences_models.dart';
import 'package:gymtracker/features/progress/presentation/exercise_record_selection.dart';

import 'support/test_harness.dart';

class _GatedPreferences extends FakeHarnessGoalsPreferencesRepository {
  final started = Completer<void>();
  final getResult = Completer<UserPreferences>();
  final putResult = Completer<UserPreferences>();

  @override
  Future<UserPreferences> loadPreferences() {
    if (!started.isCompleted) started.complete();
    return getResult.future;
  }

  @override
  Future<UserPreferences> updatePreferences(Map<String, Object?> patch) =>
      putResult.future;
}

void main() {
  test(
    'late GET updates independent scope but never reverses a completed PUT',
    () async {
      final repo = _GatedPreferences();
      final box = ProviderContainer(
        overrides: [
          inMemoryWorkoutDatabaseOverride(),
          goalsPreferencesRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(box.dispose);
      final controller = box.read(exerciseRecordSelectionsProvider.notifier);
      final load = controller.loadForAccount('a');
      await repo.started.future;
      final write = controller.saveSelection(
        uid: 'a',
        scope: ExerciseRecordSelectionScope.progress,
        ids: ['new'],
      );
      repo.putResult.complete(
        const UserPreferences(progressExerciseRecordIds: ['new']),
      );
      await write;
      repo.getResult.complete(
        const UserPreferences(
          progressExerciseRecordIds: ['old'],
          profilePersonalRecordIds: ['independent'],
        ),
      );
      await load;
      final state = box.read(exerciseRecordSelectionsProvider);
      expect(state.progressIds, ['new']);
      expect(state.profileIds, ['independent']);
      expect(
        await box
            .read(workoutDatabaseProvider)
            .loadExerciseRecordSelection('a', 'progress'),
        ['new'],
      );
    },
  );

  test(
    'late save from signed-out account does not populate the active account',
    () async {
      final repo = _GatedPreferences();
      final box = ProviderContainer(
        overrides: [
          inMemoryWorkoutDatabaseOverride(),
          goalsPreferencesRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(box.dispose);
      final controller = box.read(exerciseRecordSelectionsProvider.notifier);
      final write = controller.saveSelection(
        uid: 'a',
        scope: ExerciseRecordSelectionScope.profile,
        ids: ['a-value'],
      );
      controller.reset();
      final load = controller.loadForAccount('b');
      await repo.started.future;
      repo.getResult.complete(
        const UserPreferences(profilePersonalRecordIds: ['b-value']),
      );
      await load;
      repo.putResult.complete(
        const UserPreferences(profilePersonalRecordIds: ['a-value']),
      );
      await write;
      expect(box.read(exerciseRecordSelectionsProvider).profileIds, [
        'b-value',
      ]);
      final db = box.read(workoutDatabaseProvider);
      expect(await db.loadExerciseRecordSelection('a', 'profile'), isNull);
      expect(await db.loadExerciseRecordSelection('b', 'profile'), ['b-value']);
    },
  );
}
