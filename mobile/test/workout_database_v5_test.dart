import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/storage/local_workout_repository.dart';
import 'package:gymtracker/core/storage/workout_database.dart';

void main() {
  for (final layout in ['v3', 'v4-imports', 'v4-selections']) {
    test(
      'SQLite v5 upgrades $layout without losing drafts or cached rows',
      () async {
        final dir = await Directory.systemTemp.createTemp('gymtracker-v5-');
        addTearDown(() => dir.delete(recursive: true));
        final file = File('${dir.path}/workouts.sqlite');
        final old = WorkoutDatabase(NativeDatabase(file));
        final local = LocalWorkoutRepository(old);
        await local.saveDraft(
          ownerUid: 'owner',
          draftId: 'draft',
          payload: {'note': 'keep'},
        );
        await old.cacheMeasurementUnit('owner', 'lb');
        final key = await local.pendingImportKey('owner', 'plan');
        await old.cacheExerciseRecordSelection('owner', 'profile', ['squat']);
        if (layout != 'v4-imports') {
          await old.customStatement('DROP TABLE pending_program_imports');
        }
        if (layout != 'v4-selections') {
          await old.customStatement(
            'DROP TABLE exercise_record_selections_cache',
          );
        }
        await old.customStatement(
          'PRAGMA user_version = ${layout == 'v3' ? 3 : 4}',
        );
        await old.close();

        final db = WorkoutDatabase(NativeDatabase(file));
        addTearDown(db.close);
        final repo = LocalWorkoutRepository(db);
        final version = await db
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(version.read<int>('user_version'), 5);
        expect(await db.loadMeasurementUnit('owner'), 'lb');
        expect(
          (await repo.draftFor('owner', 'draft'))?.payload['note'],
          'keep',
        );
        final imported = await repo.pendingImportKey('owner', 'plan');
        expect(imported, isNotEmpty);
        if (layout == 'v4-imports') expect(imported, key);
        final cached = await db.loadExerciseRecordSelection('owner', 'profile');
        expect(cached, layout == 'v4-selections' ? ['squat'] : null);
        await db.cacheExerciseRecordSelection('owner', 'profile', ['press']);
        expect(await db.loadExerciseRecordSelection('owner', 'profile'), [
          'press',
        ]);
      },
    );
  }
}
