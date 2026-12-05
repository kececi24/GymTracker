import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/storage/local_workout_repository.dart';

final workoutRepositoryProvider = Provider<WorkoutRepository>(
  (ref) => WorkoutRepository(
    ref.watch(apiClientProvider),
    ref.watch(localWorkoutRepositoryProvider),
  ),
);

class WorkoutRepository {
  const WorkoutRepository(this.client, this.local);
  final Dio client;
  final LocalWorkoutRepository local;

  String get uid =>
      FirebaseAuth.instance.currentUser?.uid ??
      (throw StateError('Sign in to manage workouts.'));

  Future<Options> _auth() async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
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

  Future<void> deleteWorkout(String id) async =>
      client.delete<void>('/api/workouts/$id', options: await _auth());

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
  }) async {
    await local.enqueueWrite(
      ownerUid: uid,
      method: workoutId == null ? 'POST' : 'PUT',
      workoutId: workoutId,
      payload: body,
    );
    await local.deleteDraft(ownerUid: uid, draftId: draftId);
    await sync();
  }

  Future<void> sync({bool manual = false}) async {
    final owner = uid;
    for (final operation in await local.pendingWritesFor(owner)) {
      if (!manual && operation.attemptCount >= 5) break;
      try {
        final path = operation.workoutId == null
            ? '/api/workouts'
            : '/api/workouts/${operation.workoutId}';
        if (operation.method == 'POST') {
          await client.post<Map<String, dynamic>>(
            path,
            data: operation.payload,
            options: await _auth(),
          );
        } else {
          await client.put<Map<String, dynamic>>(
            path,
            data: operation.payload,
            options: await _auth(),
          );
        }
        await local.deleteQueuedWrite(
          ownerUid: owner,
          operationId: operation.operationId,
        );
      } on DioException catch (error) {
        await local.recordFailedAttempt(
          ownerUid: owner,
          operationId: operation.operationId,
          error:
              error.response?.statusCode?.toString() ??
              'Connection unavailable',
        );
        break;
      }
    }
  }
}
