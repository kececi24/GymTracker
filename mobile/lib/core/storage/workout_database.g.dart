// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'workout_database.dart';

// ignore_for_file: type=lint
class $WorkoutDraftEntriesTable extends WorkoutDraftEntries
    with TableInfo<$WorkoutDraftEntriesTable, WorkoutDraftEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WorkoutDraftEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _ownerUidMeta = const VerificationMeta(
    'ownerUid',
  );
  @override
  late final GeneratedColumn<String> ownerUid = GeneratedColumn<String>(
    'owner_uid',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _draftIdMeta = const VerificationMeta(
    'draftId',
  );
  @override
  late final GeneratedColumn<String> draftId = GeneratedColumn<String>(
    'draft_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _workoutIdMeta = const VerificationMeta(
    'workoutId',
  );
  @override
  late final GeneratedColumn<String> workoutId = GeneratedColumn<String>(
    'workout_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtEpochMsMeta = const VerificationMeta(
    'createdAtEpochMs',
  );
  @override
  late final GeneratedColumn<int> createdAtEpochMs = GeneratedColumn<int>(
    'created_at_epoch_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtEpochMsMeta = const VerificationMeta(
    'updatedAtEpochMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtEpochMs = GeneratedColumn<int>(
    'updated_at_epoch_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    ownerUid,
    draftId,
    workoutId,
    payloadJson,
    createdAtEpochMs,
    updatedAtEpochMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'workout_draft_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<WorkoutDraftEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('owner_uid')) {
      context.handle(
        _ownerUidMeta,
        ownerUid.isAcceptableOrUnknown(data['owner_uid']!, _ownerUidMeta),
      );
    } else if (isInserting) {
      context.missing(_ownerUidMeta);
    }
    if (data.containsKey('draft_id')) {
      context.handle(
        _draftIdMeta,
        draftId.isAcceptableOrUnknown(data['draft_id']!, _draftIdMeta),
      );
    } else if (isInserting) {
      context.missing(_draftIdMeta);
    }
    if (data.containsKey('workout_id')) {
      context.handle(
        _workoutIdMeta,
        workoutId.isAcceptableOrUnknown(data['workout_id']!, _workoutIdMeta),
      );
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('created_at_epoch_ms')) {
      context.handle(
        _createdAtEpochMsMeta,
        createdAtEpochMs.isAcceptableOrUnknown(
          data['created_at_epoch_ms']!,
          _createdAtEpochMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtEpochMsMeta);
    }
    if (data.containsKey('updated_at_epoch_ms')) {
      context.handle(
        _updatedAtEpochMsMeta,
        updatedAtEpochMs.isAcceptableOrUnknown(
          data['updated_at_epoch_ms']!,
          _updatedAtEpochMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtEpochMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {ownerUid, draftId};
  @override
  WorkoutDraftEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WorkoutDraftEntry(
      ownerUid: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_uid'],
      )!,
      draftId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}draft_id'],
      )!,
      workoutId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}workout_id'],
      ),
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      createdAtEpochMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_epoch_ms'],
      )!,
      updatedAtEpochMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_epoch_ms'],
      )!,
    );
  }

  @override
  $WorkoutDraftEntriesTable createAlias(String alias) {
    return $WorkoutDraftEntriesTable(attachedDatabase, alias);
  }
}

class WorkoutDraftEntry extends DataClass
    implements Insertable<WorkoutDraftEntry> {
  final String ownerUid;
  final String draftId;
  final String? workoutId;
  final String payloadJson;
  final int createdAtEpochMs;
  final int updatedAtEpochMs;
  const WorkoutDraftEntry({
    required this.ownerUid,
    required this.draftId,
    this.workoutId,
    required this.payloadJson,
    required this.createdAtEpochMs,
    required this.updatedAtEpochMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['owner_uid'] = Variable<String>(ownerUid);
    map['draft_id'] = Variable<String>(draftId);
    if (!nullToAbsent || workoutId != null) {
      map['workout_id'] = Variable<String>(workoutId);
    }
    map['payload_json'] = Variable<String>(payloadJson);
    map['created_at_epoch_ms'] = Variable<int>(createdAtEpochMs);
    map['updated_at_epoch_ms'] = Variable<int>(updatedAtEpochMs);
    return map;
  }

  WorkoutDraftEntriesCompanion toCompanion(bool nullToAbsent) {
    return WorkoutDraftEntriesCompanion(
      ownerUid: Value(ownerUid),
      draftId: Value(draftId),
      workoutId: workoutId == null && nullToAbsent
          ? const Value.absent()
          : Value(workoutId),
      payloadJson: Value(payloadJson),
      createdAtEpochMs: Value(createdAtEpochMs),
      updatedAtEpochMs: Value(updatedAtEpochMs),
    );
  }

  factory WorkoutDraftEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WorkoutDraftEntry(
      ownerUid: serializer.fromJson<String>(json['ownerUid']),
      draftId: serializer.fromJson<String>(json['draftId']),
      workoutId: serializer.fromJson<String?>(json['workoutId']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      createdAtEpochMs: serializer.fromJson<int>(json['createdAtEpochMs']),
      updatedAtEpochMs: serializer.fromJson<int>(json['updatedAtEpochMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'ownerUid': serializer.toJson<String>(ownerUid),
      'draftId': serializer.toJson<String>(draftId),
      'workoutId': serializer.toJson<String?>(workoutId),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'createdAtEpochMs': serializer.toJson<int>(createdAtEpochMs),
      'updatedAtEpochMs': serializer.toJson<int>(updatedAtEpochMs),
    };
  }

  WorkoutDraftEntry copyWith({
    String? ownerUid,
    String? draftId,
    Value<String?> workoutId = const Value.absent(),
    String? payloadJson,
    int? createdAtEpochMs,
    int? updatedAtEpochMs,
  }) => WorkoutDraftEntry(
    ownerUid: ownerUid ?? this.ownerUid,
    draftId: draftId ?? this.draftId,
    workoutId: workoutId.present ? workoutId.value : this.workoutId,
    payloadJson: payloadJson ?? this.payloadJson,
    createdAtEpochMs: createdAtEpochMs ?? this.createdAtEpochMs,
    updatedAtEpochMs: updatedAtEpochMs ?? this.updatedAtEpochMs,
  );
  WorkoutDraftEntry copyWithCompanion(WorkoutDraftEntriesCompanion data) {
    return WorkoutDraftEntry(
      ownerUid: data.ownerUid.present ? data.ownerUid.value : this.ownerUid,
      draftId: data.draftId.present ? data.draftId.value : this.draftId,
      workoutId: data.workoutId.present ? data.workoutId.value : this.workoutId,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      createdAtEpochMs: data.createdAtEpochMs.present
          ? data.createdAtEpochMs.value
          : this.createdAtEpochMs,
      updatedAtEpochMs: data.updatedAtEpochMs.present
          ? data.updatedAtEpochMs.value
          : this.updatedAtEpochMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WorkoutDraftEntry(')
          ..write('ownerUid: $ownerUid, ')
          ..write('draftId: $draftId, ')
          ..write('workoutId: $workoutId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('createdAtEpochMs: $createdAtEpochMs, ')
          ..write('updatedAtEpochMs: $updatedAtEpochMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    ownerUid,
    draftId,
    workoutId,
    payloadJson,
    createdAtEpochMs,
    updatedAtEpochMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WorkoutDraftEntry &&
          other.ownerUid == this.ownerUid &&
          other.draftId == this.draftId &&
          other.workoutId == this.workoutId &&
          other.payloadJson == this.payloadJson &&
          other.createdAtEpochMs == this.createdAtEpochMs &&
          other.updatedAtEpochMs == this.updatedAtEpochMs);
}

class WorkoutDraftEntriesCompanion extends UpdateCompanion<WorkoutDraftEntry> {
  final Value<String> ownerUid;
  final Value<String> draftId;
  final Value<String?> workoutId;
  final Value<String> payloadJson;
  final Value<int> createdAtEpochMs;
  final Value<int> updatedAtEpochMs;
  final Value<int> rowid;
  const WorkoutDraftEntriesCompanion({
    this.ownerUid = const Value.absent(),
    this.draftId = const Value.absent(),
    this.workoutId = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.createdAtEpochMs = const Value.absent(),
    this.updatedAtEpochMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WorkoutDraftEntriesCompanion.insert({
    required String ownerUid,
    required String draftId,
    this.workoutId = const Value.absent(),
    required String payloadJson,
    required int createdAtEpochMs,
    required int updatedAtEpochMs,
    this.rowid = const Value.absent(),
  }) : ownerUid = Value(ownerUid),
       draftId = Value(draftId),
       payloadJson = Value(payloadJson),
       createdAtEpochMs = Value(createdAtEpochMs),
       updatedAtEpochMs = Value(updatedAtEpochMs);
  static Insertable<WorkoutDraftEntry> custom({
    Expression<String>? ownerUid,
    Expression<String>? draftId,
    Expression<String>? workoutId,
    Expression<String>? payloadJson,
    Expression<int>? createdAtEpochMs,
    Expression<int>? updatedAtEpochMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (ownerUid != null) 'owner_uid': ownerUid,
      if (draftId != null) 'draft_id': draftId,
      if (workoutId != null) 'workout_id': workoutId,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (createdAtEpochMs != null) 'created_at_epoch_ms': createdAtEpochMs,
      if (updatedAtEpochMs != null) 'updated_at_epoch_ms': updatedAtEpochMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WorkoutDraftEntriesCompanion copyWith({
    Value<String>? ownerUid,
    Value<String>? draftId,
    Value<String?>? workoutId,
    Value<String>? payloadJson,
    Value<int>? createdAtEpochMs,
    Value<int>? updatedAtEpochMs,
    Value<int>? rowid,
  }) {
    return WorkoutDraftEntriesCompanion(
      ownerUid: ownerUid ?? this.ownerUid,
      draftId: draftId ?? this.draftId,
      workoutId: workoutId ?? this.workoutId,
      payloadJson: payloadJson ?? this.payloadJson,
      createdAtEpochMs: createdAtEpochMs ?? this.createdAtEpochMs,
      updatedAtEpochMs: updatedAtEpochMs ?? this.updatedAtEpochMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (ownerUid.present) {
      map['owner_uid'] = Variable<String>(ownerUid.value);
    }
    if (draftId.present) {
      map['draft_id'] = Variable<String>(draftId.value);
    }
    if (workoutId.present) {
      map['workout_id'] = Variable<String>(workoutId.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (createdAtEpochMs.present) {
      map['created_at_epoch_ms'] = Variable<int>(createdAtEpochMs.value);
    }
    if (updatedAtEpochMs.present) {
      map['updated_at_epoch_ms'] = Variable<int>(updatedAtEpochMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WorkoutDraftEntriesCompanion(')
          ..write('ownerUid: $ownerUid, ')
          ..write('draftId: $draftId, ')
          ..write('workoutId: $workoutId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('createdAtEpochMs: $createdAtEpochMs, ')
          ..write('updatedAtEpochMs: $updatedAtEpochMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $QueuedWorkoutWritesTable extends QueuedWorkoutWrites
    with TableInfo<$QueuedWorkoutWritesTable, QueuedWorkoutWrite> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $QueuedWorkoutWritesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sequenceMeta = const VerificationMeta(
    'sequence',
  );
  @override
  late final GeneratedColumn<int> sequence = GeneratedColumn<int>(
    'sequence',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _ownerUidMeta = const VerificationMeta(
    'ownerUid',
  );
  @override
  late final GeneratedColumn<String> ownerUid = GeneratedColumn<String>(
    'owner_uid',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _operationIdMeta = const VerificationMeta(
    'operationId',
  );
  @override
  late final GeneratedColumn<String> operationId = GeneratedColumn<String>(
    'operation_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _methodMeta = const VerificationMeta('method');
  @override
  late final GeneratedColumn<String> method = GeneratedColumn<String>(
    'method',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _workoutIdMeta = const VerificationMeta(
    'workoutId',
  );
  @override
  late final GeneratedColumn<String> workoutId = GeneratedColumn<String>(
    'workout_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _queuedAtEpochMsMeta = const VerificationMeta(
    'queuedAtEpochMs',
  );
  @override
  late final GeneratedColumn<int> queuedAtEpochMs = GeneratedColumn<int>(
    'queued_at_epoch_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _attemptCountMeta = const VerificationMeta(
    'attemptCount',
  );
  @override
  late final GeneratedColumn<int> attemptCount = GeneratedColumn<int>(
    'attempt_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastErrorMeta = const VerificationMeta(
    'lastError',
  );
  @override
  late final GeneratedColumn<String> lastError = GeneratedColumn<String>(
    'last_error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    sequence,
    ownerUid,
    operationId,
    method,
    workoutId,
    payloadJson,
    queuedAtEpochMs,
    attemptCount,
    lastError,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'queued_workout_writes';
  @override
  VerificationContext validateIntegrity(
    Insertable<QueuedWorkoutWrite> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('sequence')) {
      context.handle(
        _sequenceMeta,
        sequence.isAcceptableOrUnknown(data['sequence']!, _sequenceMeta),
      );
    }
    if (data.containsKey('owner_uid')) {
      context.handle(
        _ownerUidMeta,
        ownerUid.isAcceptableOrUnknown(data['owner_uid']!, _ownerUidMeta),
      );
    } else if (isInserting) {
      context.missing(_ownerUidMeta);
    }
    if (data.containsKey('operation_id')) {
      context.handle(
        _operationIdMeta,
        operationId.isAcceptableOrUnknown(
          data['operation_id']!,
          _operationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_operationIdMeta);
    }
    if (data.containsKey('method')) {
      context.handle(
        _methodMeta,
        method.isAcceptableOrUnknown(data['method']!, _methodMeta),
      );
    } else if (isInserting) {
      context.missing(_methodMeta);
    }
    if (data.containsKey('workout_id')) {
      context.handle(
        _workoutIdMeta,
        workoutId.isAcceptableOrUnknown(data['workout_id']!, _workoutIdMeta),
      );
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('queued_at_epoch_ms')) {
      context.handle(
        _queuedAtEpochMsMeta,
        queuedAtEpochMs.isAcceptableOrUnknown(
          data['queued_at_epoch_ms']!,
          _queuedAtEpochMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_queuedAtEpochMsMeta);
    }
    if (data.containsKey('attempt_count')) {
      context.handle(
        _attemptCountMeta,
        attemptCount.isAcceptableOrUnknown(
          data['attempt_count']!,
          _attemptCountMeta,
        ),
      );
    }
    if (data.containsKey('last_error')) {
      context.handle(
        _lastErrorMeta,
        lastError.isAcceptableOrUnknown(data['last_error']!, _lastErrorMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sequence};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {ownerUid, operationId},
  ];
  @override
  QueuedWorkoutWrite map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return QueuedWorkoutWrite(
      sequence: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sequence'],
      )!,
      ownerUid: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_uid'],
      )!,
      operationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}operation_id'],
      )!,
      method: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}method'],
      )!,
      workoutId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}workout_id'],
      ),
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      queuedAtEpochMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}queued_at_epoch_ms'],
      )!,
      attemptCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempt_count'],
      )!,
      lastError: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_error'],
      ),
    );
  }

  @override
  $QueuedWorkoutWritesTable createAlias(String alias) {
    return $QueuedWorkoutWritesTable(attachedDatabase, alias);
  }
}

class QueuedWorkoutWrite extends DataClass
    implements Insertable<QueuedWorkoutWrite> {
  final int sequence;
  final String ownerUid;
  final String operationId;
  final String method;
  final String? workoutId;
  final String payloadJson;
  final int queuedAtEpochMs;
  final int attemptCount;
  final String? lastError;
  const QueuedWorkoutWrite({
    required this.sequence,
    required this.ownerUid,
    required this.operationId,
    required this.method,
    this.workoutId,
    required this.payloadJson,
    required this.queuedAtEpochMs,
    required this.attemptCount,
    this.lastError,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['sequence'] = Variable<int>(sequence);
    map['owner_uid'] = Variable<String>(ownerUid);
    map['operation_id'] = Variable<String>(operationId);
    map['method'] = Variable<String>(method);
    if (!nullToAbsent || workoutId != null) {
      map['workout_id'] = Variable<String>(workoutId);
    }
    map['payload_json'] = Variable<String>(payloadJson);
    map['queued_at_epoch_ms'] = Variable<int>(queuedAtEpochMs);
    map['attempt_count'] = Variable<int>(attemptCount);
    if (!nullToAbsent || lastError != null) {
      map['last_error'] = Variable<String>(lastError);
    }
    return map;
  }

  QueuedWorkoutWritesCompanion toCompanion(bool nullToAbsent) {
    return QueuedWorkoutWritesCompanion(
      sequence: Value(sequence),
      ownerUid: Value(ownerUid),
      operationId: Value(operationId),
      method: Value(method),
      workoutId: workoutId == null && nullToAbsent
          ? const Value.absent()
          : Value(workoutId),
      payloadJson: Value(payloadJson),
      queuedAtEpochMs: Value(queuedAtEpochMs),
      attemptCount: Value(attemptCount),
      lastError: lastError == null && nullToAbsent
          ? const Value.absent()
          : Value(lastError),
    );
  }

  factory QueuedWorkoutWrite.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return QueuedWorkoutWrite(
      sequence: serializer.fromJson<int>(json['sequence']),
      ownerUid: serializer.fromJson<String>(json['ownerUid']),
      operationId: serializer.fromJson<String>(json['operationId']),
      method: serializer.fromJson<String>(json['method']),
      workoutId: serializer.fromJson<String?>(json['workoutId']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      queuedAtEpochMs: serializer.fromJson<int>(json['queuedAtEpochMs']),
      attemptCount: serializer.fromJson<int>(json['attemptCount']),
      lastError: serializer.fromJson<String?>(json['lastError']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'sequence': serializer.toJson<int>(sequence),
      'ownerUid': serializer.toJson<String>(ownerUid),
      'operationId': serializer.toJson<String>(operationId),
      'method': serializer.toJson<String>(method),
      'workoutId': serializer.toJson<String?>(workoutId),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'queuedAtEpochMs': serializer.toJson<int>(queuedAtEpochMs),
      'attemptCount': serializer.toJson<int>(attemptCount),
      'lastError': serializer.toJson<String?>(lastError),
    };
  }

  QueuedWorkoutWrite copyWith({
    int? sequence,
    String? ownerUid,
    String? operationId,
    String? method,
    Value<String?> workoutId = const Value.absent(),
    String? payloadJson,
    int? queuedAtEpochMs,
    int? attemptCount,
    Value<String?> lastError = const Value.absent(),
  }) => QueuedWorkoutWrite(
    sequence: sequence ?? this.sequence,
    ownerUid: ownerUid ?? this.ownerUid,
    operationId: operationId ?? this.operationId,
    method: method ?? this.method,
    workoutId: workoutId.present ? workoutId.value : this.workoutId,
    payloadJson: payloadJson ?? this.payloadJson,
    queuedAtEpochMs: queuedAtEpochMs ?? this.queuedAtEpochMs,
    attemptCount: attemptCount ?? this.attemptCount,
    lastError: lastError.present ? lastError.value : this.lastError,
  );
  QueuedWorkoutWrite copyWithCompanion(QueuedWorkoutWritesCompanion data) {
    return QueuedWorkoutWrite(
      sequence: data.sequence.present ? data.sequence.value : this.sequence,
      ownerUid: data.ownerUid.present ? data.ownerUid.value : this.ownerUid,
      operationId: data.operationId.present
          ? data.operationId.value
          : this.operationId,
      method: data.method.present ? data.method.value : this.method,
      workoutId: data.workoutId.present ? data.workoutId.value : this.workoutId,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      queuedAtEpochMs: data.queuedAtEpochMs.present
          ? data.queuedAtEpochMs.value
          : this.queuedAtEpochMs,
      attemptCount: data.attemptCount.present
          ? data.attemptCount.value
          : this.attemptCount,
      lastError: data.lastError.present ? data.lastError.value : this.lastError,
    );
  }

  @override
  String toString() {
    return (StringBuffer('QueuedWorkoutWrite(')
          ..write('sequence: $sequence, ')
          ..write('ownerUid: $ownerUid, ')
          ..write('operationId: $operationId, ')
          ..write('method: $method, ')
          ..write('workoutId: $workoutId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('queuedAtEpochMs: $queuedAtEpochMs, ')
          ..write('attemptCount: $attemptCount, ')
          ..write('lastError: $lastError')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    sequence,
    ownerUid,
    operationId,
    method,
    workoutId,
    payloadJson,
    queuedAtEpochMs,
    attemptCount,
    lastError,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is QueuedWorkoutWrite &&
          other.sequence == this.sequence &&
          other.ownerUid == this.ownerUid &&
          other.operationId == this.operationId &&
          other.method == this.method &&
          other.workoutId == this.workoutId &&
          other.payloadJson == this.payloadJson &&
          other.queuedAtEpochMs == this.queuedAtEpochMs &&
          other.attemptCount == this.attemptCount &&
          other.lastError == this.lastError);
}

class QueuedWorkoutWritesCompanion extends UpdateCompanion<QueuedWorkoutWrite> {
  final Value<int> sequence;
  final Value<String> ownerUid;
  final Value<String> operationId;
  final Value<String> method;
  final Value<String?> workoutId;
  final Value<String> payloadJson;
  final Value<int> queuedAtEpochMs;
  final Value<int> attemptCount;
  final Value<String?> lastError;
  const QueuedWorkoutWritesCompanion({
    this.sequence = const Value.absent(),
    this.ownerUid = const Value.absent(),
    this.operationId = const Value.absent(),
    this.method = const Value.absent(),
    this.workoutId = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.queuedAtEpochMs = const Value.absent(),
    this.attemptCount = const Value.absent(),
    this.lastError = const Value.absent(),
  });
  QueuedWorkoutWritesCompanion.insert({
    this.sequence = const Value.absent(),
    required String ownerUid,
    required String operationId,
    required String method,
    this.workoutId = const Value.absent(),
    required String payloadJson,
    required int queuedAtEpochMs,
    this.attemptCount = const Value.absent(),
    this.lastError = const Value.absent(),
  }) : ownerUid = Value(ownerUid),
       operationId = Value(operationId),
       method = Value(method),
       payloadJson = Value(payloadJson),
       queuedAtEpochMs = Value(queuedAtEpochMs);
  static Insertable<QueuedWorkoutWrite> custom({
    Expression<int>? sequence,
    Expression<String>? ownerUid,
    Expression<String>? operationId,
    Expression<String>? method,
    Expression<String>? workoutId,
    Expression<String>? payloadJson,
    Expression<int>? queuedAtEpochMs,
    Expression<int>? attemptCount,
    Expression<String>? lastError,
  }) {
    return RawValuesInsertable({
      if (sequence != null) 'sequence': sequence,
      if (ownerUid != null) 'owner_uid': ownerUid,
      if (operationId != null) 'operation_id': operationId,
      if (method != null) 'method': method,
      if (workoutId != null) 'workout_id': workoutId,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (queuedAtEpochMs != null) 'queued_at_epoch_ms': queuedAtEpochMs,
      if (attemptCount != null) 'attempt_count': attemptCount,
      if (lastError != null) 'last_error': lastError,
    });
  }

  QueuedWorkoutWritesCompanion copyWith({
    Value<int>? sequence,
    Value<String>? ownerUid,
    Value<String>? operationId,
    Value<String>? method,
    Value<String?>? workoutId,
    Value<String>? payloadJson,
    Value<int>? queuedAtEpochMs,
    Value<int>? attemptCount,
    Value<String?>? lastError,
  }) {
    return QueuedWorkoutWritesCompanion(
      sequence: sequence ?? this.sequence,
      ownerUid: ownerUid ?? this.ownerUid,
      operationId: operationId ?? this.operationId,
      method: method ?? this.method,
      workoutId: workoutId ?? this.workoutId,
      payloadJson: payloadJson ?? this.payloadJson,
      queuedAtEpochMs: queuedAtEpochMs ?? this.queuedAtEpochMs,
      attemptCount: attemptCount ?? this.attemptCount,
      lastError: lastError ?? this.lastError,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sequence.present) {
      map['sequence'] = Variable<int>(sequence.value);
    }
    if (ownerUid.present) {
      map['owner_uid'] = Variable<String>(ownerUid.value);
    }
    if (operationId.present) {
      map['operation_id'] = Variable<String>(operationId.value);
    }
    if (method.present) {
      map['method'] = Variable<String>(method.value);
    }
    if (workoutId.present) {
      map['workout_id'] = Variable<String>(workoutId.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (queuedAtEpochMs.present) {
      map['queued_at_epoch_ms'] = Variable<int>(queuedAtEpochMs.value);
    }
    if (attemptCount.present) {
      map['attempt_count'] = Variable<int>(attemptCount.value);
    }
    if (lastError.present) {
      map['last_error'] = Variable<String>(lastError.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('QueuedWorkoutWritesCompanion(')
          ..write('sequence: $sequence, ')
          ..write('ownerUid: $ownerUid, ')
          ..write('operationId: $operationId, ')
          ..write('method: $method, ')
          ..write('workoutId: $workoutId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('queuedAtEpochMs: $queuedAtEpochMs, ')
          ..write('attemptCount: $attemptCount, ')
          ..write('lastError: $lastError')
          ..write(')'))
        .toString();
  }
}

abstract class _$WorkoutDatabase extends GeneratedDatabase {
  _$WorkoutDatabase(QueryExecutor e) : super(e);
  $WorkoutDatabaseManager get managers => $WorkoutDatabaseManager(this);
  late final $WorkoutDraftEntriesTable workoutDraftEntries =
      $WorkoutDraftEntriesTable(this);
  late final $QueuedWorkoutWritesTable queuedWorkoutWrites =
      $QueuedWorkoutWritesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    workoutDraftEntries,
    queuedWorkoutWrites,
  ];
}

typedef $$WorkoutDraftEntriesTableCreateCompanionBuilder =
    WorkoutDraftEntriesCompanion Function({
      required String ownerUid,
      required String draftId,
      Value<String?> workoutId,
      required String payloadJson,
      required int createdAtEpochMs,
      required int updatedAtEpochMs,
      Value<int> rowid,
    });
typedef $$WorkoutDraftEntriesTableUpdateCompanionBuilder =
    WorkoutDraftEntriesCompanion Function({
      Value<String> ownerUid,
      Value<String> draftId,
      Value<String?> workoutId,
      Value<String> payloadJson,
      Value<int> createdAtEpochMs,
      Value<int> updatedAtEpochMs,
      Value<int> rowid,
    });

class $$WorkoutDraftEntriesTableFilterComposer
    extends Composer<_$WorkoutDatabase, $WorkoutDraftEntriesTable> {
  $$WorkoutDraftEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get ownerUid => $composableBuilder(
    column: $table.ownerUid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get draftId => $composableBuilder(
    column: $table.draftId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get workoutId => $composableBuilder(
    column: $table.workoutId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtEpochMs => $composableBuilder(
    column: $table.createdAtEpochMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtEpochMs => $composableBuilder(
    column: $table.updatedAtEpochMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$WorkoutDraftEntriesTableOrderingComposer
    extends Composer<_$WorkoutDatabase, $WorkoutDraftEntriesTable> {
  $$WorkoutDraftEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get ownerUid => $composableBuilder(
    column: $table.ownerUid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get draftId => $composableBuilder(
    column: $table.draftId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get workoutId => $composableBuilder(
    column: $table.workoutId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtEpochMs => $composableBuilder(
    column: $table.createdAtEpochMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtEpochMs => $composableBuilder(
    column: $table.updatedAtEpochMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WorkoutDraftEntriesTableAnnotationComposer
    extends Composer<_$WorkoutDatabase, $WorkoutDraftEntriesTable> {
  $$WorkoutDraftEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get ownerUid =>
      $composableBuilder(column: $table.ownerUid, builder: (column) => column);

  GeneratedColumn<String> get draftId =>
      $composableBuilder(column: $table.draftId, builder: (column) => column);

  GeneratedColumn<String> get workoutId =>
      $composableBuilder(column: $table.workoutId, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAtEpochMs => $composableBuilder(
    column: $table.createdAtEpochMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtEpochMs => $composableBuilder(
    column: $table.updatedAtEpochMs,
    builder: (column) => column,
  );
}

class $$WorkoutDraftEntriesTableTableManager
    extends
        RootTableManager<
          _$WorkoutDatabase,
          $WorkoutDraftEntriesTable,
          WorkoutDraftEntry,
          $$WorkoutDraftEntriesTableFilterComposer,
          $$WorkoutDraftEntriesTableOrderingComposer,
          $$WorkoutDraftEntriesTableAnnotationComposer,
          $$WorkoutDraftEntriesTableCreateCompanionBuilder,
          $$WorkoutDraftEntriesTableUpdateCompanionBuilder,
          (
            WorkoutDraftEntry,
            BaseReferences<
              _$WorkoutDatabase,
              $WorkoutDraftEntriesTable,
              WorkoutDraftEntry
            >,
          ),
          WorkoutDraftEntry,
          PrefetchHooks Function()
        > {
  $$WorkoutDraftEntriesTableTableManager(
    _$WorkoutDatabase db,
    $WorkoutDraftEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WorkoutDraftEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WorkoutDraftEntriesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$WorkoutDraftEntriesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> ownerUid = const Value.absent(),
                Value<String> draftId = const Value.absent(),
                Value<String?> workoutId = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> createdAtEpochMs = const Value.absent(),
                Value<int> updatedAtEpochMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WorkoutDraftEntriesCompanion(
                ownerUid: ownerUid,
                draftId: draftId,
                workoutId: workoutId,
                payloadJson: payloadJson,
                createdAtEpochMs: createdAtEpochMs,
                updatedAtEpochMs: updatedAtEpochMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String ownerUid,
                required String draftId,
                Value<String?> workoutId = const Value.absent(),
                required String payloadJson,
                required int createdAtEpochMs,
                required int updatedAtEpochMs,
                Value<int> rowid = const Value.absent(),
              }) => WorkoutDraftEntriesCompanion.insert(
                ownerUid: ownerUid,
                draftId: draftId,
                workoutId: workoutId,
                payloadJson: payloadJson,
                createdAtEpochMs: createdAtEpochMs,
                updatedAtEpochMs: updatedAtEpochMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$WorkoutDraftEntriesTable, WorkoutDraftEntry>(
                    table,
                  ),
                  BaseReferences<
                    _$WorkoutDatabase,
                    $WorkoutDraftEntriesTable,
                    WorkoutDraftEntry
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$WorkoutDraftEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$WorkoutDatabase,
      $WorkoutDraftEntriesTable,
      WorkoutDraftEntry,
      $$WorkoutDraftEntriesTableFilterComposer,
      $$WorkoutDraftEntriesTableOrderingComposer,
      $$WorkoutDraftEntriesTableAnnotationComposer,
      $$WorkoutDraftEntriesTableCreateCompanionBuilder,
      $$WorkoutDraftEntriesTableUpdateCompanionBuilder,
      (
        WorkoutDraftEntry,
        BaseReferences<
          _$WorkoutDatabase,
          $WorkoutDraftEntriesTable,
          WorkoutDraftEntry
        >,
      ),
      WorkoutDraftEntry,
      PrefetchHooks Function()
    >;
typedef $$QueuedWorkoutWritesTableCreateCompanionBuilder =
    QueuedWorkoutWritesCompanion Function({
      Value<int> sequence,
      required String ownerUid,
      required String operationId,
      required String method,
      Value<String?> workoutId,
      required String payloadJson,
      required int queuedAtEpochMs,
      Value<int> attemptCount,
      Value<String?> lastError,
    });
typedef $$QueuedWorkoutWritesTableUpdateCompanionBuilder =
    QueuedWorkoutWritesCompanion Function({
      Value<int> sequence,
      Value<String> ownerUid,
      Value<String> operationId,
      Value<String> method,
      Value<String?> workoutId,
      Value<String> payloadJson,
      Value<int> queuedAtEpochMs,
      Value<int> attemptCount,
      Value<String?> lastError,
    });

class $$QueuedWorkoutWritesTableFilterComposer
    extends Composer<_$WorkoutDatabase, $QueuedWorkoutWritesTable> {
  $$QueuedWorkoutWritesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get sequence => $composableBuilder(
    column: $table.sequence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerUid => $composableBuilder(
    column: $table.ownerUid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get method => $composableBuilder(
    column: $table.method,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get workoutId => $composableBuilder(
    column: $table.workoutId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get queuedAtEpochMs => $composableBuilder(
    column: $table.queuedAtEpochMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnFilters(column),
  );
}

class $$QueuedWorkoutWritesTableOrderingComposer
    extends Composer<_$WorkoutDatabase, $QueuedWorkoutWritesTable> {
  $$QueuedWorkoutWritesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get sequence => $composableBuilder(
    column: $table.sequence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerUid => $composableBuilder(
    column: $table.ownerUid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get method => $composableBuilder(
    column: $table.method,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get workoutId => $composableBuilder(
    column: $table.workoutId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get queuedAtEpochMs => $composableBuilder(
    column: $table.queuedAtEpochMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$QueuedWorkoutWritesTableAnnotationComposer
    extends Composer<_$WorkoutDatabase, $QueuedWorkoutWritesTable> {
  $$QueuedWorkoutWritesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get sequence =>
      $composableBuilder(column: $table.sequence, builder: (column) => column);

  GeneratedColumn<String> get ownerUid =>
      $composableBuilder(column: $table.ownerUid, builder: (column) => column);

  GeneratedColumn<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get method =>
      $composableBuilder(column: $table.method, builder: (column) => column);

  GeneratedColumn<String> get workoutId =>
      $composableBuilder(column: $table.workoutId, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get queuedAtEpochMs => $composableBuilder(
    column: $table.queuedAtEpochMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastError =>
      $composableBuilder(column: $table.lastError, builder: (column) => column);
}

class $$QueuedWorkoutWritesTableTableManager
    extends
        RootTableManager<
          _$WorkoutDatabase,
          $QueuedWorkoutWritesTable,
          QueuedWorkoutWrite,
          $$QueuedWorkoutWritesTableFilterComposer,
          $$QueuedWorkoutWritesTableOrderingComposer,
          $$QueuedWorkoutWritesTableAnnotationComposer,
          $$QueuedWorkoutWritesTableCreateCompanionBuilder,
          $$QueuedWorkoutWritesTableUpdateCompanionBuilder,
          (
            QueuedWorkoutWrite,
            BaseReferences<
              _$WorkoutDatabase,
              $QueuedWorkoutWritesTable,
              QueuedWorkoutWrite
            >,
          ),
          QueuedWorkoutWrite,
          PrefetchHooks Function()
        > {
  $$QueuedWorkoutWritesTableTableManager(
    _$WorkoutDatabase db,
    $QueuedWorkoutWritesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$QueuedWorkoutWritesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$QueuedWorkoutWritesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$QueuedWorkoutWritesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> sequence = const Value.absent(),
                Value<String> ownerUid = const Value.absent(),
                Value<String> operationId = const Value.absent(),
                Value<String> method = const Value.absent(),
                Value<String?> workoutId = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> queuedAtEpochMs = const Value.absent(),
                Value<int> attemptCount = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
              }) => QueuedWorkoutWritesCompanion(
                sequence: sequence,
                ownerUid: ownerUid,
                operationId: operationId,
                method: method,
                workoutId: workoutId,
                payloadJson: payloadJson,
                queuedAtEpochMs: queuedAtEpochMs,
                attemptCount: attemptCount,
                lastError: lastError,
              ),
          createCompanionCallback:
              ({
                Value<int> sequence = const Value.absent(),
                required String ownerUid,
                required String operationId,
                required String method,
                Value<String?> workoutId = const Value.absent(),
                required String payloadJson,
                required int queuedAtEpochMs,
                Value<int> attemptCount = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
              }) => QueuedWorkoutWritesCompanion.insert(
                sequence: sequence,
                ownerUid: ownerUid,
                operationId: operationId,
                method: method,
                workoutId: workoutId,
                payloadJson: payloadJson,
                queuedAtEpochMs: queuedAtEpochMs,
                attemptCount: attemptCount,
                lastError: lastError,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$QueuedWorkoutWritesTable, QueuedWorkoutWrite>(
                    table,
                  ),
                  BaseReferences<
                    _$WorkoutDatabase,
                    $QueuedWorkoutWritesTable,
                    QueuedWorkoutWrite
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$QueuedWorkoutWritesTableProcessedTableManager =
    ProcessedTableManager<
      _$WorkoutDatabase,
      $QueuedWorkoutWritesTable,
      QueuedWorkoutWrite,
      $$QueuedWorkoutWritesTableFilterComposer,
      $$QueuedWorkoutWritesTableOrderingComposer,
      $$QueuedWorkoutWritesTableAnnotationComposer,
      $$QueuedWorkoutWritesTableCreateCompanionBuilder,
      $$QueuedWorkoutWritesTableUpdateCompanionBuilder,
      (
        QueuedWorkoutWrite,
        BaseReferences<
          _$WorkoutDatabase,
          $QueuedWorkoutWritesTable,
          QueuedWorkoutWrite
        >,
      ),
      QueuedWorkoutWrite,
      PrefetchHooks Function()
    >;

class $WorkoutDatabaseManager {
  final _$WorkoutDatabase _db;
  $WorkoutDatabaseManager(this._db);
  $$WorkoutDraftEntriesTableTableManager get workoutDraftEntries =>
      $$WorkoutDraftEntriesTableTableManager(_db, _db.workoutDraftEntries);
  $$QueuedWorkoutWritesTableTableManager get queuedWorkoutWrites =>
      $$QueuedWorkoutWritesTableTableManager(_db, _db.queuedWorkoutWrites);
}
