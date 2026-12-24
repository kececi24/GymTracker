import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/storage/local_workout_repository.dart';
import 'package:gymtracker/core/storage/workout_database.dart';
import 'package:gymtracker/core/sync/connectivity_monitor.dart';
import 'package:gymtracker/core/sync/workout_sync_service.dart';
import 'package:gymtracker/features/workouts/data/workout_repository.dart';

class _Connection implements ConnectivityMonitor {
  bool online = false;

  @override
  Future<bool> isOnline() async => online;

  @override
  Stream<bool> get onConnectivityChanged => const Stream.empty();

  @override
  void dispose() {}
}

void main() {
  test('confirmed offline deletion reuses its key and follows the server-assigned ID', () async {
    final db = WorkoutDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final local = LocalWorkoutRepository(db);
    final connection = _Connection();
    final writes = <RequestOptions>[];
    const owner = 'owner-a';
    const alias = 'local-create';
    const serverId = 'server-workout';
    final dio = Dio(BaseOptions(baseUrl: 'https://example.invalid'));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) {
          writes.add(request);
          if (request.method == 'DELETE' && writes.length == 3) {
            // The server removed the row, but the acknowledgement never arrived.
            return handler.reject(
              DioException(
                requestOptions: request,
                type: DioExceptionType.connectionError,
              ),
            );
          }
          handler.resolve(
            Response(
              requestOptions: request,
              statusCode: switch (request.method) {
                'POST' => 201,
                'PUT' => 200,
                _ => 204,
              },
              data: request.method == 'DELETE' ? null : {'id': serverId},
            ),
          );
        },
      ),
    );
    final service = WorkoutSyncService(
      client: dio,
      local: local,
      connectivityMonitor: connection,
      retryDelays: const [],
      getCurrentUid: () => owner,
      getAuthToken: ({bool forceRefresh = false}) async => 'test-token',
    );
    addTearDown(service.dispose);
    final repo = WorkoutRepository(
      dio,
      local,
      syncService: service,
      getUid: () => owner,
    );

    await repo.finish(draftId: 'draft', body: {'operationId': alias});
    await repo.finish(draftId: 'edit', workoutId: alias, body: const {});
    await repo.deleteWorkout(alias);
    await repo.deleteWorkout(alias);
    await local.enqueueWrite(
      ownerUid: 'owner-b',
      method: 'DELETE',
      workoutId: alias,
      payload: const {},
    );
    final queued = await repo.pending();
    expect(queued.map((op) => op.method), ['POST', 'PUT', 'DELETE']);
    final deleteId = queued.last.operationId;
    expect(writes, isEmpty);

    connection.online = true;
    await repo.sync();
    final pending = (await repo.pending()).single;
    expect(pending.workoutId, serverId);
    expect(pending.operationId, deleteId);
    expect((await local.pendingWritesFor('owner-b')).single.workoutId, alias);
    await repo.sync(manual: true);
    expect(writes.map((r) => r.method), ['POST', 'PUT', 'DELETE', 'DELETE']);
    expect(
      writes.skip(1).map((r) => r.path),
      everyElement('/api/workouts/$serverId'),
    );
    expect(
      writes.skip(2).map((r) => (r.data as Map)['operationId']),
      everyElement(deleteId),
    );
    expect(await repo.pending(), isEmpty);
  });
}
