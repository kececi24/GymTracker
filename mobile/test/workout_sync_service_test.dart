import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/storage/local_workout_repository.dart';
import 'package:gymtracker/core/storage/workout_database.dart';
import 'package:gymtracker/core/sync/connectivity_monitor.dart';
import 'package:gymtracker/core/sync/workout_sync_service.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/progress/data/progress_repository.dart';
import 'package:gymtracker/features/progress/domain/progress_models.dart';
import 'package:gymtracker/features/progress/data/progress_json.dart';
import 'package:gymtracker/features/progress/presentation/progress_screen.dart';
import 'package:gymtracker/features/workouts/data/workout_repository.dart';

import 'support/progress_studio_navigation.dart';
import 'support/test_harness.dart';

class _RecordedWrite {
  _RecordedWrite({
    required this.method,
    required this.path,
    required this.payload,
    required this.authorization,
  });

  final String method;
  final String path;
  final Map<String, dynamic> payload;
  final String? authorization;
}

/// Simulates the WBS-6.2 idempotent workout endpoints (`POST /api/workouts`
/// and `PUT /api/workouts/{id}`) with controllable failures and latency.
class _FakeWorkoutApiAdapter implements HttpClientAdapter {
  final List<_RecordedWrite> requests = [];
  final Map<String, Map<String, dynamic>> workouts = {};
  final Map<String, (int, Map<String, dynamic>)> receipts = {};

  int nextCreatedId = 1;
  Future<ResponseBody?> Function(RequestOptions options, int attempt)? onFetch;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final payload = options.data is Map
        ? Map<String, dynamic>.from(options.data as Map)
        : <String, dynamic>{};
    requests.add(
      _RecordedWrite(
        method: options.method,
        path: options.path,
        payload: payload,
        authorization: options.headers['Authorization'] as String?,
      ),
    );

    if (onFetch != null) {
      final override = await onFetch!(options, requests.length);
      if (override != null) return override;
    }

    if (options.method == 'POST' && options.path == '/api/workouts') {
      final opId = payload['operationId'] as String;
      final prior = receipts[opId];
      if (prior != null) {
        return _jsonResponse(prior.$1, prior.$2);
      }
      final id = 'server-workout-${nextCreatedId++}';
      final record = <String, dynamic>{
        'id': id,
        'performedAtUtc': payload['performedAtUtc'],
        'programVersionId': payload['programVersionId'],
        'sets': payload['sets'],
      };
      workouts[id] = record;
      receipts[opId] = (201, record);
      return _jsonResponse(201, record);
    }

    if (options.method == 'PUT' && options.path.startsWith('/api/workouts/')) {
      final opId = payload['operationId'] as String;
      final prior = receipts[opId];
      if (prior != null) {
        return _jsonResponse(prior.$1, prior.$2);
      }
      final id = options.path.substring('/api/workouts/'.length);
      final record = <String, dynamic>{
        'id': id,
        'performedAtUtc': payload['performedAtUtc'],
        'programVersionId': payload['programVersionId'],
        'sets': payload['sets'],
      };
      workouts[id] = record;
      receipts[opId] = (200, record);
      return _jsonResponse(200, record);
    }

    return _jsonResponse(404, {'error': 'Not found'});
  }

  ResponseBody _jsonResponse(int statusCode, Map<String, dynamic> body) =>
      ResponseBody.fromString(
        jsonEncode(body),
        statusCode,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );

  @override
  void close({bool force = false}) {}
}

Map<String, Object?> _workoutPayload({
  required double loadKg,
  int reps = 10,
  String performedAtUtc = '2026-12-07T10:00:00Z',
}) => {
  'performedAtUtc': performedAtUtc,
  'programVersionId': null,
  'sets': [
    {'exerciseId': 'barbell-back-squat', 'repetitions': reps, 'loadKg': loadKg},
  ],
};

class _DynamicProgressRepository extends FakeProgressRepository {
  _DynamicProgressRepository(this.loadFn);

  final Future<ProgressData> Function() loadFn;

  @override
  Future<ProgressData> load({int weeks = 8}) => loadFn();
}

void main() {
  test(
    'finishing a Coach draft syncs with its original operation ID',
    () async {
      final db = WorkoutDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final local = LocalWorkoutRepository(db);
      final adapter = _FakeWorkoutApiAdapter();
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080'))
        ..httpClientAdapter = adapter;
      final repository = WorkoutRepository(
        dio,
        local,
        getUid: () => 'coach-user',
        getAuthToken: ({bool forceRefresh = false}) async => 'test-token',
      );
      const operationId = '2c71b51c-16e9-4d40-ba8b-2a6491f3703e';

      await repository.finish(
        draftId: 'coach-log-test',
        body: {..._workoutPayload(loadKg: 60), 'operationId': operationId},
      );

      expect(adapter.requests.single.path, '/api/workouts');
      expect(adapter.requests.single.payload['operationId'], operationId);
      expect(adapter.workouts.length, 1);
      expect(await local.pendingWritesFor('coach-user'), isEmpty);
    },
  );

  test('replays queued operations in strict FIFO order automatically after reconnect', () async {
    final db = WorkoutDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final local = LocalWorkoutRepository(db);
    final monitor = FakeConnectivityMonitor(initialOnline: false);
    addTearDown(monitor.dispose);
    final adapter = _FakeWorkoutApiAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080'))
      ..httpClientAdapter = adapter;

    final service = WorkoutSyncService(
      client: dio,
      local: local,
      connectivityMonitor: monitor,
      retryDelays: const [Duration(milliseconds: 10)],
      getAuthToken: ({bool forceRefresh = false}) async => 'jwt-token',
      getCurrentUid: () => 'user-1',
    );
    addTearDown(service.dispose);
    await service.setActiveUser('user-1');

    final op1 = await local.enqueueWrite(
      ownerUid: 'user-1',
      method: 'POST',
      payload: _workoutPayload(loadKg: 40),
    );
    final op2 = await local.enqueueWrite(
      ownerUid: 'user-1',
      method: 'PUT',
      workoutId: 'existing-1',
      payload: _workoutPayload(loadKg: 55),
    );
    final op3 = await local.enqueueWrite(
      ownerUid: 'user-1',
      method: 'POST',
      payload: _workoutPayload(loadKg: 60),
    );

    final offlineResult = await service.sync(ownerUid: 'user-1');
    expect(offlineResult.skippedOffline, isTrue);
    expect(offlineResult.remaining, 3);
    expect(adapter.requests, isEmpty);
    expect(service.state.status, WorkoutSyncStatus.offline);

    final pendingWhileOffline = await local.pendingWritesFor('user-1');
    expect(pendingWhileOffline.every((op) => op.attemptCount == 0), isTrue);

    final syncedFuture = service.stateStream.firstWhere(
      (state) => state.syncedRevision > 0 && state.pendingCount == 0,
    );
    monitor.setOnline(true);
    final syncedState = await syncedFuture.timeout(const Duration(seconds: 2));

    expect(syncedState.status, WorkoutSyncStatus.idle);
    expect(syncedState.pendingCount, 0);
    expect(adapter.requests.map((r) => r.payload['operationId']).toList(), [
      op1,
      op2,
      op3,
    ]);
    expect(adapter.requests.map((r) => '${r.method} ${r.path}').toList(), [
      'POST /api/workouts',
      'PUT /api/workouts/existing-1',
      'POST /api/workouts',
    ]);
    expect(await local.pendingWritesFor('user-1'), isEmpty);
  });

  test('offline edits replay in order and the latest offline edit becomes the server copy', () async {
    final db = WorkoutDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final local = LocalWorkoutRepository(db);
    final monitor = FakeConnectivityMonitor(initialOnline: false);
    addTearDown(monitor.dispose);
    final adapter = _FakeWorkoutApiAdapter();
    adapter.workouts['workout-42'] = {
      'id': 'workout-42',
      'performedAtUtc': '2026-12-07T08:00:00Z',
      'programVersionId': null,
      'sets': [
        {'exerciseId': 'barbell-back-squat', 'repetitions': 8, 'loadKg': 60},
      ],
    };
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080'))
      ..httpClientAdapter = adapter;

    final service = WorkoutSyncService(
      client: dio,
      local: local,
      connectivityMonitor: monitor,
      retryDelays: const [Duration(milliseconds: 10)],
      getAuthToken: ({bool forceRefresh = false}) async => 'jwt-token',
      getCurrentUid: () => 'user-1',
    );
    addTearDown(service.dispose);
    await service.setActiveUser('user-1');

    final repo = WorkoutRepository(
      dio,
      local,
      syncService: service,
      getUid: () => 'user-1',
      getAuthToken: ({bool forceRefresh = false}) async => 'jwt-token',
    );

    await repo.finish(
      draftId: 'edit-1',
      workoutId: 'workout-42',
      body: _workoutPayload(loadKg: 75, reps: 10),
    );
    await repo.finish(
      draftId: 'edit-2',
      workoutId: 'workout-42',
      body: _workoutPayload(loadKg: 82.5, reps: 12),
    );

    // Still offline: server retains original copy while both edits are queued.
    expect(
      ((adapter.workouts['workout-42']!['sets'] as List).first
          as Map)['loadKg'],
      60,
    );
    expect(await local.pendingWritesFor('user-1'), hasLength(2));

    // Reconnect: queued edits replay in order and latest write overwrites server.
    final syncedFuture = service.stateStream.firstWhere(
      (state) => state.pendingCount == 0 && state.syncedRevision > 0,
    );
    monitor.setOnline(true);
    await syncedFuture.timeout(const Duration(seconds: 2));

    expect(adapter.requests, hasLength(2));
    expect(
      adapter.requests.map(
        (r) => ((r.payload['sets'] as List).first as Map)['loadKg'],
      ),
      [75, 82.5],
    );
    final latestSet =
        (adapter.workouts['workout-42']!['sets'] as List).first as Map;
    expect(latestSet['loadKg'], 82.5);
    expect(latestSet['repetitions'], 12);
  });

  test('bounded retries stop at maxAutoRetries without overtaking later operations and recover on reconnect', () async {
    final db = WorkoutDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final local = LocalWorkoutRepository(db);
    final monitor = FakeConnectivityMonitor(initialOnline: true);
    addTearDown(monitor.dispose);
    final adapter = _FakeWorkoutApiAdapter();
    var serverDown = true;
    adapter.onFetch = (options, _) async {
      if (serverDown) {
        return ResponseBody.fromString('{"error":"unavailable"}', 503);
      }
      return null;
    };
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080'))
      ..httpClientAdapter = adapter;

    final service = WorkoutSyncService(
      client: dio,
      local: local,
      connectivityMonitor: monitor,
      maxAutoRetries: 3,
      retryDelays: const [
        Duration(milliseconds: 15),
        Duration(milliseconds: 15),
      ],
      getAuthToken: ({bool forceRefresh = false}) async => 'jwt-token',
      getCurrentUid: () => 'user-1',
    );
    addTearDown(service.dispose);
    await service.setActiveUser('user-1');

    final op1 = await local.enqueueWrite(
      ownerUid: 'user-1',
      method: 'POST',
      payload: _workoutPayload(loadKg: 50),
    );
    final op2 = await local.enqueueWrite(
      ownerUid: 'user-1',
      method: 'PUT',
      workoutId: 'workout-99',
      payload: _workoutPayload(loadKg: 65),
    );

    final exhaustedFuture = service.stateStream.firstWhere(
      (state) => state.retryExhaustedCount == 1,
    );
    await service.sync(ownerUid: 'user-1');
    await exhaustedFuture.timeout(const Duration(seconds: 2));

    // Wait briefly to confirm no further automatic retries fire beyond cap.
    await Future<void>.delayed(const Duration(milliseconds: 80));

    expect(adapter.requests, hasLength(3));
    expect(
      adapter.requests.every((r) => r.payload['operationId'] == op1),
      isTrue,
    );
    expect(
      adapter.requests.where((r) => r.payload['operationId'] == op2),
      isEmpty,
    );

    // Additional automatic sync stays bounded and sends zero requests.
    final cappedResult = await service.sync(ownerUid: 'user-1');
    expect(cappedResult.attempted, 0);
    expect(cappedResult.retryExhausted, isTrue);
    expect(adapter.requests, hasLength(3));

    // Server recovers and connectivity drops then reconnects -> fresh replay.
    serverDown = false;
    monitor.setOnline(false);
    await Future<void>.delayed(const Duration(milliseconds: 10));

    final recoveredFuture = service.stateStream.firstWhere(
      (state) => state.pendingCount == 0 && state.syncedRevision > 0,
    );
    monitor.setOnline(true);
    await recoveredFuture.timeout(const Duration(seconds: 2));

    expect(adapter.requests, hasLength(5));
    expect(adapter.requests.sublist(3).map((r) => r.payload['operationId']), [
      op1,
      op2,
    ]);
    expect(await local.pendingWritesFor('user-1'), isEmpty);
  });

  test('idempotent retry after lost response sends identical operationId and creates one server record', () async {
    final db = WorkoutDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final local = LocalWorkoutRepository(db);
    final monitor = FakeConnectivityMonitor(initialOnline: true);
    addTearDown(monitor.dispose);
    final adapter = _FakeWorkoutApiAdapter();
    var dropFirstResponse = true;
    adapter.onFetch = (options, _) async {
      if (dropFirstResponse) {
        dropFirstResponse = false;
        // Server already committed the write before the response was lost.
        final payload = Map<String, dynamic>.from(options.data as Map);
        final opId = payload['operationId'] as String;
        final record = <String, dynamic>{
          'id': 'server-workout-1',
          'performedAtUtc': payload['performedAtUtc'],
          'programVersionId': payload['programVersionId'],
          'sets': payload['sets'],
        };
        adapter.workouts['server-workout-1'] = record;
        adapter.receipts[opId] = (201, record);
        throw DioException.connectionError(
          requestOptions: options,
          reason: 'Connection reset before response',
        );
      }
      return null;
    };

    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080'))
      ..httpClientAdapter = adapter;
    final service = WorkoutSyncService(
      client: dio,
      local: local,
      connectivityMonitor: monitor,
      retryDelays: const [Duration(milliseconds: 15)],
      getAuthToken: ({bool forceRefresh = false}) async => 'jwt-token',
      getCurrentUid: () => 'user-1',
    );
    addTearDown(service.dispose);
    await service.setActiveUser('user-1');

    final opId = await local.enqueueWrite(
      ownerUid: 'user-1',
      method: 'POST',
      payload: _workoutPayload(loadKg: 100),
    );

    final syncedFuture = service.stateStream.firstWhere(
      (state) => state.pendingCount == 0 && state.syncedRevision > 0,
    );
    await service.sync(ownerUid: 'user-1');
    await syncedFuture.timeout(const Duration(seconds: 2));

    expect(adapter.requests, hasLength(2));
    expect(adapter.requests[0].payload['operationId'], opId);
    expect(adapter.requests[1].payload['operationId'], opId);
    expect(adapter.workouts, hasLength(1));
    expect(await local.pendingWritesFor('user-1'), isEmpty);
  });

  test(
    'permanent 4xx errors halt automatic retries until explicit manual retry',
    () async {
      final db = WorkoutDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final local = LocalWorkoutRepository(db);
      final monitor = FakeConnectivityMonitor(initialOnline: true);
      addTearDown(monitor.dispose);
      final adapter = _FakeWorkoutApiAdapter();
      var rejectWith400 = true;
      adapter.onFetch = (options, _) async {
        if (rejectWith400) {
          return ResponseBody.fromString('{"error":"Invalid set"}', 400);
        }
        return null;
      };
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080'))
        ..httpClientAdapter = adapter;

      final service = WorkoutSyncService(
        client: dio,
        local: local,
        connectivityMonitor: monitor,
        maxAutoRetries: 5,
        retryDelays: const [Duration(milliseconds: 10)],
        getAuthToken: ({bool forceRefresh = false}) async => 'jwt-token',
        getCurrentUid: () => 'user-1',
      );
      addTearDown(service.dispose);
      await service.setActiveUser('user-1');

      await local.enqueueWrite(
        ownerUid: 'user-1',
        method: 'POST',
        payload: _workoutPayload(loadKg: 40),
      );

      final firstResult = await service.sync(ownerUid: 'user-1');
      expect(firstResult.failed, 1);
      expect(firstResult.retryExhausted, isTrue);

      await Future<void>.delayed(const Duration(milliseconds: 40));
      // No automatic retry loop on 400.
      expect(adapter.requests, hasLength(1));

      // Reconnecting offline -> online must NOT reset permanent errors.
      monitor.setOnline(false);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      monitor.setOnline(true);
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(adapter.requests, hasLength(1));

      // Explicit manual retry is still permitted.
      rejectWith400 = false;
      final manualResult = await service.sync(ownerUid: 'user-1', manual: true);
      expect(manualResult.succeeded, 1);
      expect(manualResult.remaining, 0);
      expect(adapter.requests, hasLength(2));
    },
  );

  test(
    'refreshes auth token once on 401 Unauthorized and completes queued write',
    () async {
      final db = WorkoutDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final local = LocalWorkoutRepository(db);
      final monitor = FakeConnectivityMonitor(initialOnline: true);
      addTearDown(monitor.dispose);
      final adapter = _FakeWorkoutApiAdapter();
      adapter.onFetch = (options, _) async {
        if (options.headers['Authorization'] == 'Bearer expired-token') {
          return ResponseBody.fromString('{"error":"Unauthorized"}', 401);
        }
        return null;
      };
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080'))
        ..httpClientAdapter = adapter;

      final service = WorkoutSyncService(
        client: dio,
        local: local,
        connectivityMonitor: monitor,
        retryDelays: const [],
        getAuthToken: ({bool forceRefresh = false}) async =>
            forceRefresh ? 'fresh-token' : 'expired-token',
        getCurrentUid: () => 'user-1',
      );
      addTearDown(service.dispose);

      await local.enqueueWrite(
        ownerUid: 'user-1',
        method: 'POST',
        payload: _workoutPayload(loadKg: 70),
      );

      final result = await service.sync(ownerUid: 'user-1');
      expect(result.succeeded, 1);
      expect(result.remaining, 0);
      expect(adapter.requests, hasLength(2));
      expect(adapter.requests[0].authorization, 'Bearer expired-token');
      expect(adapter.requests[1].authorization, 'Bearer fresh-token');
    },
  );

  test(
    'concurrent sync calls are serialized and coalesce new operations in order',
    () async {
      final db = WorkoutDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final local = LocalWorkoutRepository(db);
      final monitor = FakeConnectivityMonitor(initialOnline: true);
      addTearDown(monitor.dispose);
      final adapter = _FakeWorkoutApiAdapter();
      final firstRequestStarted = Completer<void>();
      final releaseFirstRequest = Completer<void>();
      var blockFirst = true;

      adapter.onFetch = (options, _) async {
        if (blockFirst) {
          blockFirst = false;
          firstRequestStarted.complete();
          await releaseFirstRequest.future;
        }
        return null;
      };

      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080'))
        ..httpClientAdapter = adapter;
      final service = WorkoutSyncService(
        client: dio,
        local: local,
        connectivityMonitor: monitor,
        retryDelays: const [],
        getAuthToken: ({bool forceRefresh = false}) async => 'jwt-token',
        getCurrentUid: () => 'user-1',
      );
      addTearDown(service.dispose);

      final op1 = await local.enqueueWrite(
        ownerUid: 'user-1',
        method: 'POST',
        payload: _workoutPayload(loadKg: 40),
      );

      final firstSync = service.sync(ownerUid: 'user-1');
      await firstRequestStarted.future;

      final op2 = await local.enqueueWrite(
        ownerUid: 'user-1',
        method: 'PUT',
        workoutId: 'workout-2',
        payload: _workoutPayload(loadKg: 50),
      );
      final secondSync = service.sync(ownerUid: 'user-1');

      // While op1 is in flight, op1 must not be sent twice and op2 must wait.
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(adapter.requests, hasLength(1));
      expect(adapter.requests.single.payload['operationId'], op1);

      releaseFirstRequest.complete();
      await Future.wait([firstSync, secondSync]);

      expect(adapter.requests.map((r) => r.payload['operationId']).toList(), [
        op1,
        op2,
      ]);
      expect(await local.pendingWritesFor('user-1'), isEmpty);
    },
  );

  test(
    'restores drafts and queued writes after reopening the database',
    () async {
      final directory = await Directory.systemTemp.createTemp('workout-sync-');
      addTearDown(() => directory.delete(recursive: true));
      final file = File.fromUri(directory.uri.resolve('workouts.sqlite'));
      final ownerPayload = _workoutPayload(loadKg: 90);
      final initialDb = WorkoutDatabase(NativeDatabase(file));
      late final String opUserA;
      late final String opUserB;
      try {
        final initialLocal = LocalWorkoutRepository(initialDb);
        await initialLocal.saveDraft(
          ownerUid: 'user-a',
          draftId: 'saved-draft',
          payload: ownerPayload,
        );
        opUserA = await initialLocal.enqueueWrite(
          ownerUid: 'user-a',
          method: 'POST',
          payload: ownerPayload,
        );
        opUserB = await initialLocal.enqueueWrite(
          ownerUid: 'user-b',
          method: 'POST',
          payload: _workoutPayload(loadKg: 110),
        );
      } finally {
        await initialDb.close();
      }

      final db = WorkoutDatabase(NativeDatabase(file));
      addTearDown(db.close);
      final local = LocalWorkoutRepository(db);
      final draft = (await local.draftsFor('user-a')).single;
      expect(draft.draftId, 'saved-draft');
      expect(draft.payload, ownerPayload);
      expect(await local.draftsFor('user-b'), isEmpty);

      final restartedMonitor = FakeConnectivityMonitor(initialOnline: false);
      addTearDown(restartedMonitor.dispose);
      final adapter = _FakeWorkoutApiAdapter();
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080'))
        ..httpClientAdapter = adapter;

      final restartedService = WorkoutSyncService(
        client: dio,
        local: local,
        connectivityMonitor: restartedMonitor,
        retryDelays: const [],
        getAuthToken: ({bool forceRefresh = false}) async => 'jwt-user-a',
        getCurrentUid: () => 'user-a',
      );
      addTearDown(restartedService.dispose);

      await restartedService.setActiveUser('user-a');
      expect(restartedService.state.pendingCount, 1);
      expect(adapter.requests, isEmpty);

      final syncedFuture = restartedService.stateStream.firstWhere(
        (state) => state.pendingCount == 0 && state.syncedRevision > 0,
      );
      restartedMonitor.setOnline(true);
      await syncedFuture.timeout(const Duration(seconds: 2));

      expect(adapter.requests, hasLength(1));
      expect(adapter.requests.single.payload['operationId'], opUserA);
      expect(await local.pendingWritesFor('user-a'), isEmpty);

      // User B's queued write remains intact and isolated.
      final userBPending = await local.pendingWritesFor('user-b');
      expect(userBPending, hasLength(1));
      expect(userBPending.single.operationId, opUserB);
    },
  );

  testWidgets(
    'ProgressScreen allows offline workout edit and refreshes latest server copy after reconnect',
    (tester) async {
      tester.platformDispatcher.localeTestValue = const Locale('tr', 'TR');
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = WorkoutDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final local = LocalWorkoutRepository(db);
      final monitor = FakeConnectivityMonitor(initialOnline: true);
      addTearDown(monitor.dispose);
      final adapter = _FakeWorkoutApiAdapter();
      adapter.workouts['workout-1'] = {
        'id': 'workout-1',
        'performedAtUtc': '2026-12-07T08:00:00Z',
        'programVersionId': null,
        'sets': [
          {'exerciseId': 'barbell-bench-press', 'repetitions': 8, 'loadKg': 60},
        ],
      };

      var serverReachable = true;
      adapter.onFetch = (options, _) async {
        if (!serverReachable) {
          throw DioException.connectionError(
            requestOptions: options,
            reason: 'offline',
          );
        }
        return null;
      };

      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080'))
        ..httpClientAdapter = adapter;
      final syncService = WorkoutSyncService(
        client: dio,
        local: local,
        connectivityMonitor: monitor,
        retryDelays: const [],
        getAuthToken: ({bool forceRefresh = false}) async => 'jwt-token',
        getCurrentUid: () => 'user-1',
      );
      addTearDown(syncService.dispose);
      await syncService.setActiveUser('user-1');

      final workoutRepo = WorkoutRepository(
        dio,
        local,
        syncService: syncService,
        getUid: () => 'user-1',
        getAuthToken: ({bool forceRefresh = false}) async => 'jwt-token',
      );

      final progressRepo = _DynamicProgressRepository(() async {
        if (!serverReachable) {
          throw StateError('offline');
        }
        final stored = adapter.workouts['workout-1']!;
        final sets = (stored['sets'] as List)
            .map((raw) => parseWorkoutHistorySet(raw))
            .toList();
        return ProgressData(
          weeks: const [ProgressWeek(1, 480)],
          muscles: const [
            MuscleCount('Back', 0),
            MuscleCount('Chest', 1),
            MuscleCount('Shoulders', 0),
            MuscleCount('Arms', 0),
            MuscleCount('Core', 0),
            MuscleCount('Legs', 0),
          ],
          metrics: const [
            ExerciseMetric('Bench Press', [
              null,
              null,
              null,
              null,
              null,
              null,
              null,
              85,
            ]),
            ExerciseMetric('Deadlift', [
              null,
              null,
              null,
              null,
              null,
              null,
              null,
              null,
            ]),
            ExerciseMetric('Squat', [
              null,
              null,
              null,
              null,
              null,
              null,
              null,
              null,
            ]),
          ],
          history: [
            WorkoutHistory(
              DateTime.parse(stored['performedAtUtc'] as String),
              sets,
              id: stored['id'] as String,
            ),
          ],
        );
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            workoutDatabaseProvider.overrideWithValue(db),
            localWorkoutRepositoryProvider.overrideWithValue(local),
            connectivityMonitorProvider.overrideWithValue(monitor),
            workoutSyncServiceProvider.overrideWithValue(syncService),
            workoutRepositoryProvider.overrideWithValue(workoutRepo),
            progressRepositoryProvider.overrideWithValue(progressRepo),
          ],
          child: MaterialApp(
            theme: buildGymTheme(Brightness.dark),
            home: const Scaffold(body: ProgressScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await openProgressHistory(tester);
      // Open the loaded workout while online, then lose connectivity before editing.
      await tester.scrollUntilVisible(find.text('1 set'), 250);
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 set'));
      await tester.pumpAndSettle();
      expect(find.text('60kg'), findsOneWidget);
      expect(find.text('×8'), findsOneWidget);

      serverReachable = false;
      monitor.setOnline(false);
      await tester.pump();

      // Edit the workout while offline (falls back to loaded record).
      await tester.tap(find.byKey(const Key('workout-edit-button')));
      await tester.pumpAndSettle();
      expect(find.text('EDIT WORKOUT'), findsOneWidget);

      await tester.tap(find.widgetWithText(ListTile, 'Barbell Bench Press'));
      await tester.pumpAndSettle();
      final textFields = find.byType(TextField);
      await tester.enterText(textFields.at(0), '10');
      await tester.enterText(textFields.at(1), '85');
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('SAVE CHANGES'));
      await tester.pumpAndSettle();

      // Confirm local save and queued pending edit while offline.
      await tester.scrollUntilVisible(find.text('Workout edit pending'), 250);
      expect(find.text('Workout edit pending'), findsOneWidget);
      expect(find.text('Offline · Will sync on reconnect'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Edit saved locally. Will sync when reconnected.'),
        250,
      );
      expect(
        find.text('Edit saved locally. Will sync when reconnected.'),
        findsOneWidget,
      );
      expect(await local.pendingWritesFor('user-1'), hasLength(1));

      // Reconnect: queued PUT replays and ProgressScreen refreshes to server copy.
      serverReachable = true;
      monitor.setOnline(true);
      await tester.pumpAndSettle();

      expect(await local.pendingWritesFor('user-1'), isEmpty);
      expect(find.text('Workout edit pending'), findsNothing);
      final latestSet =
          (adapter.workouts['workout-1']!['sets'] as List).first as Map;
      expect(latestSet['repetitions'], 10);
      expect(latestSet['loadKg'], 85.0);

      await tester.scrollUntilVisible(find.text('1 set'), 250);
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 set'));
      await tester.pumpAndSettle();
      expect(find.text('85kg'), findsOneWidget);
      expect(find.text('×10'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
