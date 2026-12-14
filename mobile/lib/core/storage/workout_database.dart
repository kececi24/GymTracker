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
  int get schemaVersion => 1;
}
