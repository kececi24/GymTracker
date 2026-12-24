import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/storage/local_workout_repository.dart';
import '../../../core/sync/connectivity_monitor.dart';
import '../../../core/sync/workout_sync_service.dart';

final workoutRepositoryProvider = Provider<WorkoutRepository>(
  (ref) => WorkoutRepository(
    ref.watch(apiClientProvider),
    ref.watch(localWorkoutRepositoryProvider),
    syncService: ref.watch(workoutSyncServiceProvider),
  ),
);

class WorkoutRepository {
  const WorkoutRepository(
    this.client,
    this.local, {
    this.syncService,
    this.getUid,
    this.getAuthToken,
  });

  final Dio client;
  final LocalWorkoutRepository local;
  final WorkoutSyncService? syncService;
  final String? Function()? getUid;
  final Future<String?> Function({bool forceRefresh})? getAuthToken;

  String get uid =>
      getUid?.call() ??
      FirebaseAuth.instance.currentUser?.uid ??
      (throw StateError('Sign in to manage workouts.'));

  Future<Options> _auth({bool forceRefresh = false}) async {
    final token = getAuthToken != null
        ? await getAuthToken!(forceRefresh: forceRefresh)
        : await FirebaseAuth.instance.currentUser?.getIdToken(forceRefresh);
    if (token == null) throw StateError('Sign in to manage workouts.');
    return Options(headers: {'Authorization': 'Bearer $token'});
  }

  Future<Options> authOptions() => _auth();

  Future<List<Map<String, dynamic>>> _list(String path) async {
    final response = await client.get<List<dynamic>>(
      path,
      options: await _auth(),
    );
    return response.data!
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<List<Map<String, dynamic>>> exercises() => _list('/api/exercises');
  Future<List<Map<String, dynamic>>> exercisesForTarget(String targetId) =>
      _list(
        '/api/exercises?primaryTargetId=${Uri.encodeQueryComponent(targetId)}',
      );

  Future<List<Map<String, dynamic>>> templates() =>
      _list('/api/program-templates');
  Future<List<Map<String, dynamic>>> programs() => _list('/api/programs');
  Future<List<Map<String, dynamic>>> workouts() => _list('/api/workouts');

  Future<Map<String, dynamic>> workout(String id) async {
    final response = await client.get<Map<String, dynamic>>(
      '/api/workouts/$id',
      options: await _auth(),
    );
    return response.data!;
  }

  Future<Map<String, dynamic>> program(String id) async {
    final response = await client.get<Map<String, dynamic>>(
      '/api/programs/$id',
      options: await _auth(),
    );
    return response.data!;
  }

  Future<Map<String, dynamic>> saveProgram(
    Map<String, Object?> body, {
    String? id,
  }) async {
    final response = id == null
        ? await client.post<Map<String, dynamic>>(
            '/api/programs',
            data: body,
            options: await _auth(),
          )
        : await client.put<Map<String, dynamic>>(
            '/api/programs/$id',
            data: body,
            options: await _auth(),
          );
    return response.data!;
  }

  Future<void> deleteWorkout(String id) async {
    final owner = uid;
    await local.enqueueWrite(
      ownerUid: owner,
      method: 'DELETE',
      workoutId: id,
      payload: const {},
    );
    await syncService?.refreshPendingState(ownerUid: owner);
    await _syncOwner(owner);
  }

  Future<void> deleteDraft(String id) =>
      local.deleteDraft(ownerUid: uid, draftId: id);

  Future<void> saveDraft(
    String id,
    Map<String, Object?> payload, {
    String? workoutId,
  }) => local.saveDraft(
    ownerUid: uid,
    draftId: id,
    payload: payload,
    workoutId: workoutId,
  );

  Future<List<LocalWorkoutDraft>> drafts() => local.draftsFor(uid);
  Future<List<QueuedWorkoutOperation>> pending() => local.pendingWritesFor(uid);

  Future<void> finish({
    required String draftId,
    required Map<String, Object?> body,
    String? workoutId,
  }) => _finish(draftId: draftId, body: body, workoutId: workoutId);

  Future<void> finishCoachWorkout({
    required Map<String, Object?> body,
    required Map<String, Object?> receipt,
    String draftId = LocalWorkoutRepository.coachLoggingDraftId,
  }) => _finish(draftId: draftId, body: body, coachReceipt: receipt);

  Future<void> _finish({
    required String draftId,
    required Map<String, Object?> body,
    String? workoutId,
    Map<String, Object?>? coachReceipt,
  }) async {
    final owner = uid;
    final operationId = body['operationId'];
    await local.enqueueWrite(
      ownerUid: owner,
      method: workoutId == null ? 'POST' : 'PUT',
      workoutId: workoutId,
      payload: body,
      operationId: operationId is String ? operationId : null,
      completedDraftId: draftId,
      coachReceipt: coachReceipt,
    );
    await syncService?.refreshPendingState(ownerUid: owner);
    await sync();
  }

  Future<void> sync({bool manual = false}) => _syncOwner(uid, manual: manual);

  Future<void> _syncOwner(String owner, {bool manual = false}) async {
    final service = syncService;
    if (service != null) {
      await service.sync(ownerUid: owner, manual: manual);
      return;
    }

    final fallbackMonitor = _AlwaysOnlineConnectivityMonitor();
    final fallbackService = WorkoutSyncService(
      client: client,
      local: local,
      connectivityMonitor: fallbackMonitor,
      retryDelays: const [],
      getCurrentUid: getUid ?? () => FirebaseAuth.instance.currentUser?.uid,
      getAuthToken: ({bool forceRefresh = false}) async => getAuthToken != null
          ? getAuthToken!(forceRefresh: forceRefresh)
          : FirebaseAuth.instance.currentUser?.getIdToken(forceRefresh),
    );
    try {
      await fallbackService.sync(ownerUid: owner, manual: manual);
    } finally {
      fallbackService.dispose();
      fallbackMonitor.dispose();
    }
  }
}

class _AlwaysOnlineConnectivityMonitor implements ConnectivityMonitor {
  @override
  Stream<bool> get onConnectivityChanged => const Stream<bool>.empty();

  @override
  Future<bool> isOnline() async => true;

  @override
  void dispose() {}
}
