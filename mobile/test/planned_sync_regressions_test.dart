import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/storage/local_workout_repository.dart';
import 'package:gymtracker/core/storage/workout_database.dart';
import 'package:gymtracker/core/sync/connectivity_monitor.dart';
import 'package:gymtracker/core/sync/workout_sync_service.dart';

class _Write {
  const _Write(this.method, this.path, this.body);

  final String method;
  final String path;
  final Map<String, dynamic> body;
}

class _SyncAdapter implements HttpClientAdapter {
  final writes = <_Write>[];
  final workouts = <String, Map<String, dynamic>>{};
  final receipts = <String, Map<String, dynamic>>{};
  bool loseDeleteReply = false;

  int _nextWorkout = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final body = Map<String, dynamic>.from(options.data as Map);
    writes.add(_Write(options.method, options.path, body));
    final operationId = body['operationId'] as String;

    final oldReceipt = receipts[operationId];
    if (oldReceipt != null) {
      if (jsonEncode(oldReceipt['request']) != jsonEncode(body)) {
        return _response(409, {'error': 'Operation ID payload conflict'});
      }
      return _response(
        oldReceipt['status'] as int,
        oldReceipt['workout'] as Map,
      );
    }

    late final String workoutId;
    late final int status;
    if (options.method == 'POST' && options.path == '/api/workouts') {
      workoutId = body['id'] as String? ?? 'workout-${++_nextWorkout}';
      status = 201;
    } else if (options.method == 'PUT' &&
        options.path.startsWith('/api/workouts/')) {
      workoutId = options.path.substring('/api/workouts/'.length);
      status = 200;
    } else if (options.method == 'DELETE' &&
        options.path.startsWith('/api/workouts/')) {
      final id = options.path.substring('/api/workouts/'.length);
      if (workouts.remove(id) == null) return _response(404, const {});
      receipts[operationId] = {
        'request': body,
        'status': 204,
        'workout': const {},
      };
      if (loseDeleteReply) {
        loseDeleteReply = false;
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        );
      }
      return _response(204, const {});
    } else {
      return _response(404, {'error': 'Not found'});
    }

    final workout = {
      'id': workoutId,
      'performedAtUtc': body['performedAtUtc'],
      'programVersionId': body['programVersionId'],
      'sets': body['sets'],
    };
    workouts[workoutId] = workout;
    receipts[operationId] = {
      'request': body,
      'status': status,
      'workout': workout,
    };
    return _response(status, workout);
  }

  ResponseBody _response(int status, Object body) => ResponseBody.fromString(
    status == 204 ? '' : jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}

class _OnlineMonitor implements ConnectivityMonitor {
  final _changes = StreamController<bool>.broadcast();

  @override
  Stream<bool> get onConnectivityChanged => _changes.stream;

  @override
  Future<bool> isOnline() async => true;

  @override
  void dispose() => _changes.close();
}

Map<String, Object?> _payload(double loadKg) => {
  'performedAtUtc': '2026-12-07T10:00:00Z',
  'programVersionId': null,
  'sets': [
    {'exerciseId': 'barbell-back-squat', 'repetitions': 10, 'loadKg': loadKg},
  ],
};

WorkoutDatabase _openDatabase(File file) =>
    WorkoutDatabase(NativeDatabase(file));

Dio _dio(_SyncAdapter adapter) =>
    Dio(BaseOptions(baseUrl: 'http://localhost:8080'))
      ..httpClientAdapter = adapter;

void main() {
  group('planned sync regressions', () {
    test(
      'UNIT-01 classifies permanent response codes at the word boundary',
      () {
        expect(WorkoutSyncService.isPermanentErrorText(null), isFalse);
        expect(
          WorkoutSyncService.isPermanentErrorText('Connection unavailable'),
          isFalse,
        );
        expect(WorkoutSyncService.isPermanentErrorText('HTTP 503'), isFalse);
        expect(WorkoutSyncService.isPermanentErrorText('HTTP 4090'), isFalse);

        for (final code in [400, 403, 404, 409, 422]) {
          expect(
            WorkoutSyncService.isPermanentErrorText('HTTP $code'),
            isTrue,
            reason: 'HTTP $code is a permanent response',
          );
        }
      },
    );

    test('PLAN-01 a payload conflict blocks later writes until the rejected item is discarded', () async {
      final database = WorkoutDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final local = LocalWorkoutRepository(database);
      final adapter = _SyncAdapter();
      const rejectedId = 'conflicting-operation';
      adapter.receipts[rejectedId] = {
        'request': {..._payload(30), 'operationId': rejectedId},
        'status': 201,
        'workout': {'id': 'prior'},
      };

      await local.enqueueWrite(
        ownerUid: 'owner-a',
        method: 'POST',
        operationId: rejectedId,
        payload: _payload(40),
      );
      final queuedLaterId = await local.enqueueWrite(
        ownerUid: 'owner-a',
        method: 'PUT',
        workoutId: 'existing-workout',
        payload: _payload(60),
      );
      adapter.workouts['existing-workout'] = {
        'id': 'existing-workout',
        'sets': [
          {'loadKg': 20},
        ],
      };

      final monitor = _OnlineMonitor();
      addTearDown(monitor.dispose);
      final dio = _dio(adapter);
      final service = WorkoutSyncService(
        client: dio,
        local: local,
        connectivityMonitor: monitor,
        retryDelays: const [],
        getAuthToken: ({bool forceRefresh = false}) async => 'test-token',
        getCurrentUid: () => 'owner-a',
      );
      addTearDown(service.dispose);

      final firstRun = await service.sync(ownerUid: 'owner-a');
      expect(firstRun.failed, 1);
      expect(firstRun.remaining, 2);
      expect(adapter.writes.map((write) => write.body['operationId']), [
        rejectedId,
      ]);

      final queue = await local.pendingWritesFor('owner-a');
      expect(queue.first.lastError, 'HTTP 409');
      expect(queue.first.attemptCount, 1);
      expect(queue.last.operationId, queuedLaterId);
      expect(queue.last.attemptCount, 0);
      expect(
        (adapter.workouts['existing-workout']!['sets'] as List)
            .single['loadKg'],
        20,
        reason: 'The blocked later edit must not reach the server.',
      );

      await local.deleteQueuedWrite(
        ownerUid: 'owner-a',
        operationId: rejectedId,
      );
      final afterDiscard = await service.sync(
        ownerUid: 'owner-a',
        manual: true,
      );
      expect(afterDiscard.succeeded, 1);
      expect(afterDiscard.remaining, 0);
      expect(
        (adapter.workouts['existing-workout']!['sets'] as List)
            .single['loadKg'],
        60,
      );

      expect(adapter.receipts[rejectedId]!['workout'], {'id': 'prior'});
      final correctedId = await local.enqueueWrite(
        ownerUid: 'owner-a',
        method: 'POST',
        payload: _payload(45),
      );
      expect(correctedId, isNot(rejectedId));
      final correction = await service.sync(ownerUid: 'owner-a', manual: true);
      expect(correction.succeeded, 1);
      expect(correction.remaining, 0);
    });

    test('PLAN-02 create and edit operations survive a local database restart and replay in order', () async {
      final directory = await Directory.systemTemp.createTemp(
        'gymtracker-plan-02-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final file = File('${directory.path}/workouts.sqlite');
      var database = _openDatabase(file);
      var local = LocalWorkoutRepository(database);
      final createId = await local.enqueueWrite(
        ownerUid: 'owner-a',
        method: 'POST',
        payload: _payload(40),
      );
      final editId = await local.enqueueWrite(
        ownerUid: 'owner-a',
        method: 'PUT',
        workoutId: 'existing-workout',
        payload: _payload(65),
      );
      await database.close();

      database = _openDatabase(file);
      addTearDown(database.close);
      local = LocalWorkoutRepository(database);
      final restored = await local.pendingWritesFor('owner-a');
      expect(restored.map((operation) => operation.operationId), [
        createId,
        editId,
      ]);

      final adapter = _SyncAdapter()
        ..workouts['existing-workout'] = {
          'id': 'existing-workout',
          'sets': [
            {'loadKg': 20},
          ],
        };
      final monitor = _OnlineMonitor();
      addTearDown(monitor.dispose);
      final service = WorkoutSyncService(
        client: _dio(adapter),
        local: local,
        connectivityMonitor: monitor,
        retryDelays: const [],
        getAuthToken: ({bool forceRefresh = false}) async => 'test-token',
        getCurrentUid: () => 'owner-a',
      );
      addTearDown(service.dispose);

      final result = await service.sync(ownerUid: 'owner-a');
      expect(result.succeeded, 2);
      expect(adapter.writes.map((write) => write.body['operationId']), [
        createId,
        editId,
      ]);
      expect(adapter.writes.map((write) => write.method), ['POST', 'PUT']);
      expect(adapter.workouts, contains('workout-1'));
      expect(
        (adapter.workouts['existing-workout']!['sets'] as List)
            .single['loadKg'],
        65,
      );
      expect(await local.pendingWritesFor('owner-a'), isEmpty);
    });

    test('PLAN-02 create, edit and delete for one workout persist across restart and replay in order', () async {
      final directory = await Directory.systemTemp.createTemp(
        'gymtracker-plan-02-delete-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final file = File('${directory.path}/workouts.sqlite');
      var database = _openDatabase(file);
      var local = LocalWorkoutRepository(database);
      const workoutId = 'pending-workout';
      addTearDown(() => database.close());
      Future<void> reopen() async {
        await database.close();
        database = _openDatabase(file);
        local = LocalWorkoutRepository(database);
      }

      final createId = await local.enqueueWrite(
        ownerUid: 'owner-a',
        method: 'POST',
        payload: {..._payload(40), 'id': workoutId},
      );
      await reopen();
      final editId = await local.enqueueWrite(
        ownerUid: 'owner-a',
        method: 'PUT',
        workoutId: workoutId,
        payload: _payload(55),
      );
      await reopen();
      final deleteId = await local.enqueueWrite(
        ownerUid: 'owner-a',
        method: 'DELETE',
        workoutId: workoutId,
        payload: const {},
      );

      await reopen();
      final restored = await local.pendingWritesFor('owner-a');
      expect(restored.map((operation) => operation.operationId), [
        createId,
        editId,
        deleteId,
      ]);
      expect(restored.map((operation) => operation.method), [
        'POST',
        'PUT',
        'DELETE',
      ]);
      expect(restored.map((operation) => operation.workoutId), [
        isNull,
        workoutId,
        workoutId,
      ]);

      final adapter = _SyncAdapter()..loseDeleteReply = true;
      final monitor = _OnlineMonitor();
      addTearDown(monitor.dispose);
      final service = WorkoutSyncService(
        client: _dio(adapter),
        local: local,
        connectivityMonitor: monitor,
        retryDelays: const [],
        getAuthToken: ({bool forceRefresh = false}) async => 'test-token',
        getCurrentUid: () => 'owner-a',
      );
      addTearDown(service.dispose);

      final result = await service.sync(ownerUid: 'owner-a');
      expect(result.succeeded, 2);
      expect(result.failed, 1);
      expect(
        (await local.pendingWritesFor('owner-a')).single.operationId,
        deleteId,
      );
      expect(adapter.workouts, isEmpty);
      final retry = await service.sync(ownerUid: 'owner-a', manual: true);
      expect(retry.succeeded, 1);
      expect(adapter.writes.last.body['operationId'], deleteId);
      expect(adapter.receipts.length, 3);
      expect(adapter.writes.map((write) => write.method), [
        'POST',
        'PUT',
        'DELETE',
        'DELETE',
      ]);
      expect(adapter.writes.map((write) => write.path), [
        '/api/workouts',
        '/api/workouts/$workoutId',
        '/api/workouts/$workoutId',
        '/api/workouts/$workoutId',
      ]);
      expect(adapter.workouts, isEmpty);
      expect(await local.pendingWritesFor('owner-a'), isEmpty);
    });
  });
}
