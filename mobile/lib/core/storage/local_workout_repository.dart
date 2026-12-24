import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'workout_database.dart';

final workoutDatabaseProvider = Provider<WorkoutDatabase>((ref) {
  final database = WorkoutDatabase();
  ref.onDispose(() => unawaited(database.close()));
  return database;
});

final localWorkoutRepositoryProvider = Provider<LocalWorkoutRepository>(
  (ref) => LocalWorkoutRepository(ref.watch(workoutDatabaseProvider)),
);

class LocalWorkoutRepository {
  LocalWorkoutRepository(this._database);

  static const coachLoggingDraftId = 'coach-logging-draft';
  static const coachProgramDraftId = 'coach-program-drafts';
  static const coachHistoryImportPrefix = 'coach-history-import-';

  final WorkoutDatabase _database;

  Future<LocalWorkoutDraft?> draftFor(String ownerUid, String draftId) async {
    _validateOwner(ownerUid);
    final row =
        await (_database.select(_database.workoutDraftEntries)..where(
              (row) =>
                  row.ownerUid.equals(ownerUid) & row.draftId.equals(draftId),
            ))
            .getSingleOrNull();
    return row == null ? null : LocalWorkoutDraft.fromRow(row);
  }

  Future<void> saveDraft({
    required String ownerUid,
    required String draftId,
    required Map<String, Object?> payload,
    String? workoutId,
    DateTime? now,
  }) async {
    _validateOwner(ownerUid);
    if (draftId.trim().isEmpty) {
      throw ArgumentError.value(draftId, 'draftId', 'Must not be empty.');
    }

    final timestamp = (now ?? DateTime.now()).toUtc().millisecondsSinceEpoch;
    final existing =
        await (_database.select(_database.workoutDraftEntries)..where(
              (row) =>
                  row.ownerUid.equals(ownerUid) & row.draftId.equals(draftId),
            ))
            .getSingleOrNull();

    await _database
        .into(_database.workoutDraftEntries)
        .insertOnConflictUpdate(
          WorkoutDraftEntriesCompanion.insert(
            ownerUid: ownerUid,
            draftId: draftId,
            workoutId: Value(workoutId),
            payloadJson: jsonEncode(payload),
            createdAtEpochMs: existing?.createdAtEpochMs ?? timestamp,
            updatedAtEpochMs: timestamp,
          ),
        );
  }

  Future<List<LocalWorkoutDraft>> draftsFor(String ownerUid) async {
    _validateOwner(ownerUid);
    final rows =
        await (_database.select(_database.workoutDraftEntries)
              ..where((row) => row.ownerUid.equals(ownerUid))
              ..orderBy([(row) => OrderingTerm.desc(row.updatedAtEpochMs)]))
            .get();
    return rows.map(LocalWorkoutDraft.fromRow).toList(growable: false);
  }

  Future<void> saveDraftBatch(
    String ownerUid,
    Map<String, Map<String, Object?>> drafts,
  ) => _database.transaction(() async {
    for (final draft in drafts.entries) {
      await saveDraft(
        ownerUid: ownerUid,
        draftId: draft.key,
        payload: draft.value,
      );
    }
  });

  Stream<List<LocalWorkoutDraft>> watchDraftsFor(String ownerUid) {
    _validateOwner(ownerUid);
    return (_database.select(_database.workoutDraftEntries)
          ..where((row) => row.ownerUid.equals(ownerUid))
          ..orderBy([(row) => OrderingTerm.desc(row.updatedAtEpochMs)]))
        .watch()
        .map(
          (rows) => rows.map(LocalWorkoutDraft.fromRow).toList(growable: false),
        );
  }

  Future<void> deleteDraft({
    required String ownerUid,
    required String draftId,
  }) async {
    _validateOwner(ownerUid);
    await (_database.delete(_database.workoutDraftEntries)..where(
          (row) => row.ownerUid.equals(ownerUid) & row.draftId.equals(draftId),
        ))
        .go();
  }

  /// Persists a create, edit or deletion for FIFO replay with a stable operation ID.
  /// The payload stored here is ready to send to the WBS-6.2 workout API.
  Future<String> enqueueWrite({
    required String ownerUid,
    required String method,
    required Map<String, Object?> payload,
    String? workoutId,
    String? operationId,
    String? completedDraftId,
    Map<String, Object?>? coachReceipt,
    DateTime? now,
  }) async {
    _validateOwner(ownerUid);
    final normalizedMethod = method.toUpperCase();
    if (!const {'POST', 'PUT', 'DELETE'}.contains(normalizedMethod)) {
      throw ArgumentError.value(method, 'method', 'Unsupported workout write.');
    }
    if (normalizedMethod != 'POST' &&
        (workoutId == null || workoutId.trim().isEmpty)) {
      throw ArgumentError('A workoutId is required for an edit or deletion.');
    }
    if (normalizedMethod == 'POST' && workoutId != null) {
      throw ArgumentError('A create must use the workouts collection.');
    }

    final id = operationId ?? newOperationId();
    final suppliedId = payload['operationId'];
    if (suppliedId != null && suppliedId != id) {
      throw ArgumentError(
        'Payload operationId must match the queued operationId.',
      );
    }
    final requestBody = <String, Object?>{...payload, 'operationId': id};
    final encodedPayload = jsonEncode(requestBody);
    final queuedAt = (now ?? DateTime.now()).toUtc().millisecondsSinceEpoch;

    return _database.transaction(() async {
      // Two confirmations of the same still-pending deletion share its receipt.
      if (normalizedMethod == 'DELETE' && operationId == null) {
        final previous =
            await (_database.select(_database.queuedWorkoutWrites)
                  ..where(
                    (row) =>
                        row.ownerUid.equals(ownerUid) &
                        row.workoutId.equals(workoutId!),
                  )
                  ..orderBy([(row) => OrderingTerm.desc(row.sequence)])
                  ..limit(1))
                .getSingleOrNull();
        if (previous != null && previous.method == 'DELETE') {
          return previous.operationId;
        }
      }
      final existing =
          await (_database.select(_database.queuedWorkoutWrites)..where(
                (row) =>
                    row.ownerUid.equals(ownerUid) & row.operationId.equals(id),
              ))
              .getSingleOrNull();

      if (existing != null) {
        final isSameOperation =
            existing.method == normalizedMethod &&
            existing.workoutId == workoutId &&
            existing.payloadJson == encodedPayload;
        if (!isSameOperation) {
          throw StateError(
            'This operationId is already queued with different data.',
          );
        }
      } else {
        await _database
            .into(_database.queuedWorkoutWrites)
            .insert(
              QueuedWorkoutWritesCompanion.insert(
                ownerUid: ownerUid,
                operationId: id,
                method: normalizedMethod,
                workoutId: Value(workoutId),
                payloadJson: encodedPayload,
                queuedAtEpochMs: queuedAt,
              ),
            );
      }

      if (completedDraftId != null) {
        await deleteDraft(ownerUid: ownerUid, draftId: completedDraftId);
      }
      if (coachReceipt != null) {
        await _database.customStatement(
          'INSERT INTO coach_workout_receipts (owner_uid, operation_id, payload_json) '
          'VALUES (?, ?, ?) ON CONFLICT(owner_uid, operation_id) DO NOTHING',
          [ownerUid, id, jsonEncode(coachReceipt)],
        );
      }
      return id;
    });
  }

  Future<List<Map<String, dynamic>>> coachWorkoutReceipts(
    String ownerUid,
  ) async {
    _validateOwner(ownerUid);
    final rows = await _database
        .customSelect(
          'SELECT payload_json FROM coach_workout_receipts WHERE owner_uid = ?',
          variables: [Variable(ownerUid)],
        )
        .get();
    return [
      for (final row in rows)
        jsonDecode(row.read<String>('payload_json')) as Map<String, dynamic>,
    ];
  }

  /// The idempotency key of an unconfirmed import of a public plan, created
  /// and stored on first use.
  Future<String> pendingImportKey(String ownerUid, String programId) async {
    _validateOwner(ownerUid);
    await _database.customStatement(
      'INSERT INTO pending_program_imports '
      '(owner_uid, source_program_id, idempotency_key) VALUES (?, ?, ?) '
      'ON CONFLICT(owner_uid, source_program_id) DO NOTHING',
      [ownerUid, programId, newOperationId()],
    );
    final row = await _database
        .customSelect(
          'SELECT idempotency_key FROM pending_program_imports '
          'WHERE owner_uid = ? AND source_program_id = ?',
          variables: [Variable(ownerUid), Variable(programId)],
        )
        .getSingle();
    return row.read<String>('idempotency_key');
  }

  Future<void> clearPendingImport(String ownerUid, String programId) {
    _validateOwner(ownerUid);
    return _database.customStatement(
      'DELETE FROM pending_program_imports '
      'WHERE owner_uid = ? AND source_program_id = ?',
      [ownerUid, programId],
    );
  }

  Future<List<QueuedWorkoutOperation>> pendingWritesFor(String ownerUid) async {
    _validateOwner(ownerUid);
    final rows =
        await (_database.select(_database.queuedWorkoutWrites)
              ..where((row) => row.ownerUid.equals(ownerUid))
              ..orderBy([(row) => OrderingTerm.asc(row.sequence)]))
            .get();
    return rows.map(QueuedWorkoutOperation.fromRow).toList(growable: false);
  }

  Stream<List<QueuedWorkoutOperation>> watchPendingWritesFor(String ownerUid) {
    _validateOwner(ownerUid);
    return (_database.select(_database.queuedWorkoutWrites)
          ..where((row) => row.ownerUid.equals(ownerUid))
          ..orderBy([(row) => OrderingTerm.asc(row.sequence)]))
        .watch()
        .map(
          (rows) =>
              rows.map(QueuedWorkoutOperation.fromRow).toList(growable: false),
        );
  }

  Future<void> recordFailedAttempt({
    required String ownerUid,
    required String operationId,
    required String error,
  }) async {
    _validateOwner(ownerUid);
    final row =
        await (_database.select(_database.queuedWorkoutWrites)..where(
              (entry) =>
                  entry.ownerUid.equals(ownerUid) &
                  entry.operationId.equals(operationId),
            ))
            .getSingleOrNull();
    if (row == null) return;

    await (_database.update(_database.queuedWorkoutWrites)..where(
          (entry) =>
              entry.ownerUid.equals(ownerUid) &
              entry.operationId.equals(operationId),
        ))
        .write(
          QueuedWorkoutWritesCompanion(
            attemptCount: Value(row.attemptCount + 1),
            lastError: Value(error),
          ),
        );
  }

  Future<void> resetAttempts({
    required String ownerUid,
    Iterable<String>? operationIds,
  }) async {
    _validateOwner(ownerUid);
    final ids = operationIds?.toSet();
    if (ids != null && ids.isEmpty) return;

    await (_database.update(_database.queuedWorkoutWrites)..where((entry) {
          final owned = entry.ownerUid.equals(ownerUid);
          if (ids == null) return owned;
          return owned & entry.operationId.isIn(ids);
        }))
        .write(
          const QueuedWorkoutWritesCompanion(
            attemptCount: Value(0),
            lastError: Value(null),
          ),
        );
  }

  /// The API assigns the permanent workout ID. Retarget any dependent writes
  /// and acknowledge the create in one transaction, including across restarts.
  Future<int> acknowledgeCreate(
    QueuedWorkoutOperation create,
    String serverId,
  ) => _database.transaction(() async {
    final alias = create.payload['id'] ?? create.operationId;
    var changed = 0;
    if (alias is String && alias != serverId) {
      changed =
          await (_database.update(_database.queuedWorkoutWrites)..where(
                (row) =>
                    row.ownerUid.equals(create.ownerUid) &
                    row.sequence.isBiggerThanValue(create.sequence) &
                    row.workoutId.equals(alias),
              ))
              .write(QueuedWorkoutWritesCompanion(workoutId: Value(serverId)));
    }
    await deleteQueuedWrite(
      ownerUid: create.ownerUid,
      operationId: create.operationId,
    );
    return changed;
  });

  Future<void> deleteQueuedWrite({
    required String ownerUid,
    required String operationId,
  }) async {
    _validateOwner(ownerUid);
    await (_database.delete(_database.queuedWorkoutWrites)..where(
          (row) =>
              row.ownerUid.equals(ownerUid) &
              row.operationId.equals(operationId),
        ))
        .go();
  }

  Future<void> clearAccountData(String ownerUid) async {
    _validateOwner(ownerUid);
    await _database.transaction(() async {
      await (_database.delete(
        _database.queuedWorkoutWrites,
      )..where((row) => row.ownerUid.equals(ownerUid))).go();
      await (_database.delete(
        _database.workoutDraftEntries,
      )..where((row) => row.ownerUid.equals(ownerUid))).go();
      await _database.clearMeasurementUnit(ownerUid);
      await _database.clearExerciseRecordSelections(ownerUid);
      await _database.customStatement(
        'DELETE FROM coach_workout_receipts WHERE owner_uid = ?',
        [ownerUid],
      );
      await _database.customStatement(
        'DELETE FROM pending_program_imports WHERE owner_uid = ?',
        [ownerUid],
      );
    });
  }

  static void _validateOwner(String ownerUid) {
    if (ownerUid.trim().isEmpty) {
      throw ArgumentError.value(ownerUid, 'ownerUid', 'Must not be empty.');
    }
  }

  static String newOperationId() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}

class LocalWorkoutDraft {
  const LocalWorkoutDraft({
    required this.ownerUid,
    required this.draftId,
    required this.payload,
    required this.createdAt,
    required this.updatedAt,
    this.workoutId,
  });

  final String ownerUid;
  final String draftId;
  final String? workoutId;
  final Map<String, dynamic> payload;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory LocalWorkoutDraft.fromRow(WorkoutDraftEntry row) => LocalWorkoutDraft(
    ownerUid: row.ownerUid,
    draftId: row.draftId,
    workoutId: row.workoutId,
    payload: jsonDecode(row.payloadJson) as Map<String, dynamic>,
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      row.createdAtEpochMs,
      isUtc: true,
    ),
    updatedAt: DateTime.fromMillisecondsSinceEpoch(
      row.updatedAtEpochMs,
      isUtc: true,
    ),
  );
}

class QueuedWorkoutOperation {
  const QueuedWorkoutOperation({
    required this.sequence,
    required this.ownerUid,
    required this.operationId,
    required this.method,
    required this.payload,
    required this.queuedAt,
    required this.attemptCount,
    this.workoutId,
    this.lastError,
  });

  final int sequence;
  final String ownerUid;
  final String operationId;
  final String method;
  final String? workoutId;
  final Map<String, dynamic> payload;
  final DateTime queuedAt;
  final int attemptCount;
  final String? lastError;

  factory QueuedWorkoutOperation.fromRow(QueuedWorkoutWrite row) =>
      QueuedWorkoutOperation(
        sequence: row.sequence,
        ownerUid: row.ownerUid,
        operationId: row.operationId,
        method: row.method,
        workoutId: row.workoutId,
        payload: jsonDecode(row.payloadJson) as Map<String, dynamic>,
        queuedAt: DateTime.fromMillisecondsSinceEpoch(
          row.queuedAtEpochMs,
          isUtc: true,
        ),
        attemptCount: row.attemptCount,
        lastError: row.lastError,
      );
}
