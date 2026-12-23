import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'workout_database.g.dart';

class WorkoutDraftEntries extends Table {
  TextColumn get ownerUid => text()();
  TextColumn get draftId => text()();
  TextColumn get workoutId => text().nullable()();
  TextColumn get payloadJson => text()();
  IntColumn get createdAtEpochMs => integer()();
  IntColumn get updatedAtEpochMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {ownerUid, draftId};
}

class QueuedWorkoutWrites extends Table {
  IntColumn get sequence => integer().autoIncrement()();
  TextColumn get ownerUid => text()();
  TextColumn get operationId => text()();
  TextColumn get method => text()();
  TextColumn get workoutId => text().nullable()();
  TextColumn get payloadJson => text()();
  IntColumn get queuedAtEpochMs => integer()();
  IntColumn get attemptCount => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {ownerUid, operationId},
  ];
}

@DriftDatabase(tables: [WorkoutDraftEntries, QueuedWorkoutWrites])
class WorkoutDatabase extends _$WorkoutDatabase {
  WorkoutDatabase([QueryExecutor? executor])
    : super(
        executor ??
            driftDatabase(
              name: 'gymtracker',
              web: DriftWebOptions(
                sqlite3Wasm: Uri.parse('sqlite3.wasm'),
                driftWorker: Uri.parse('drift_worker.js'),
              ),
            ),
      );

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) async {
      await migrator.createAll();
      await _createMeasurementUnitCache();
      await _createCoachWorkoutReceipts();
      await _createExerciseRecordSelectionsCache();
      await _createPendingProgramImports();
    },
    onUpgrade: (migrator, from, to) async {
      if (from < 2) await _createMeasurementUnitCache();
      if (from < 3) await _createCoachWorkoutReceipts();
      // Two v4 builds used different optional tables. Create whichever is
      // missing; IF NOT EXISTS keeps selections and pending import keys intact.
      if (from < 5) {
        await _createExerciseRecordSelectionsCache();
        await _createPendingProgramImports();
      }
    },
  );

  Future<void> _createMeasurementUnitCache() => customStatement('''
    CREATE TABLE IF NOT EXISTS measurement_unit_cache (
      owner_uid TEXT NOT NULL PRIMARY KEY,
      preference TEXT NOT NULL
    )
  ''');

  Future<void> _createCoachWorkoutReceipts() => customStatement('''
    CREATE TABLE IF NOT EXISTS coach_workout_receipts (
      owner_uid TEXT NOT NULL,
      operation_id TEXT NOT NULL,
      payload_json TEXT NOT NULL,
      PRIMARY KEY (owner_uid, operation_id)
    )
  ''');

  Future<void> _createPendingProgramImports() => customStatement('''
    CREATE TABLE IF NOT EXISTS pending_program_imports (
      owner_uid TEXT NOT NULL,
      source_program_id TEXT NOT NULL,
      idempotency_key TEXT NOT NULL,
      PRIMARY KEY (owner_uid, source_program_id)
    )
  ''');

  Future<String?> loadMeasurementUnit(String uid) async {
    final row = await customSelect(
      'SELECT preference FROM measurement_unit_cache WHERE owner_uid = ?',
      variables: [Variable(uid)],
    ).getSingleOrNull();
    return row?.read<String>('preference');
  }

  Future<void> cacheMeasurementUnit(
    String uid,
    String preference,
  ) => customStatement(
    'INSERT INTO measurement_unit_cache (owner_uid, preference) VALUES (?, ?) '
    'ON CONFLICT(owner_uid) DO UPDATE SET preference = excluded.preference',
    [uid, preference],
  );

  Future<void> clearMeasurementUnit(String uid) => customStatement(
    'DELETE FROM measurement_unit_cache WHERE owner_uid = ?',
    [uid],
  );

  Future<void> _createExerciseRecordSelectionsCache() => customStatement('''
    CREATE TABLE IF NOT EXISTS exercise_record_selections_cache (
      owner_uid TEXT NOT NULL,
      scope TEXT NOT NULL,
      exercise_ids_json TEXT NOT NULL,
      PRIMARY KEY (owner_uid, scope)
    )
  ''');

  Future<List<String>?> loadExerciseRecordSelection(
    String uid,
    String scope,
  ) async {
    final row = await customSelect(
      'SELECT exercise_ids_json FROM exercise_record_selections_cache '
      'WHERE owner_uid = ? AND scope = ?',
      variables: [Variable(uid), Variable(scope)],
    ).getSingleOrNull();
    if (row == null) return null;
    final raw = jsonDecode(row.read<String>('exercise_ids_json'));
    if (raw is! List) return null;
    return raw.whereType<String>().toList(growable: false);
  }

  Future<void> cacheExerciseRecordSelection(
    String uid,
    String scope,
    List<String> ids,
  ) => customStatement(
    'INSERT INTO exercise_record_selections_cache (owner_uid, scope, exercise_ids_json) '
    'VALUES (?, ?, ?) '
    'ON CONFLICT(owner_uid, scope) DO UPDATE SET exercise_ids_json = excluded.exercise_ids_json',
    [uid, scope, jsonEncode(ids)],
  );

  Future<void> clearExerciseRecordSelections(String uid) => customStatement(
    'DELETE FROM exercise_record_selections_cache WHERE owner_uid = ?',
    [uid],
  );
}
