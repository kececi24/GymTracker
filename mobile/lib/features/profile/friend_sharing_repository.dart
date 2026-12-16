import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';

final friendSharingRepositoryProvider = Provider<FriendSharingRepository>(
  (ref) => FriendSharingRepository(ref.watch(apiClientProvider)),
);

class FriendSharingRepository {
  const FriendSharingRepository(this._client);

  final Dio _client;

  Future<Options> _auth() async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) throw StateError('Sign in to manage your friends.');
    return Options(headers: {'Authorization': 'Bearer $token'});
  }

  Future<List<FriendConnection>> friends() async {
    final response = await _client.get<List<dynamic>>(
      '/api/friends',
      options: await _auth(),
    );
    return response.data!.map(FriendConnection.fromJson).toList();
  }

  Future<void> sendRequest(String friendCode) async {
    await _client.post<void>(
      '/api/friend-requests',
      data: {'friendCode': friendCode},
      options: await _auth(),
    );
  }

  Future<void> respond(String id, {required bool accept}) async {
    await _client.put<void>(
      '/api/friend-requests/$id/response',
      data: {'accept': accept},
      options: await _auth(),
    );
  }

  Future<void> removeConnection(String id) async {
    await _client.delete<void>('/api/friends/$id', options: await _auth());
  }

  Future<WorkoutSharing> workoutSharing(String workoutId) async {
    final response = await _client.get<Map<String, dynamic>>(
      '/api/workouts/$workoutId/shares',
      options: await _auth(),
    );
    return WorkoutSharing.fromJson(response.data!);
  }

  Future<void> shareWorkout(String workoutId, String recipientUid) async {
    await _client.post<void>(
      '/api/workouts/$workoutId/shares',
      data: {'recipientUid': recipientUid},
      options: await _auth(),
    );
  }

  Future<void> revokeShare(String workoutId, String shareId) async {
    await _client.delete<void>(
      '/api/workouts/$workoutId/shares/$shareId',
      options: await _auth(),
    );
  }

  Future<List<SharedWorkout>> receivedWorkouts() async {
    final response = await _client.get<List<dynamic>>(
      '/api/shared-workouts',
      options: await _auth(),
    );
    return response.data!.map(SharedWorkout.fromJson).toList();
  }

  Future<SharedWorkout> receivedWorkout(String shareId) async {
    final response = await _client.get<Map<String, dynamic>>(
      '/api/shared-workouts/$shareId',
      options: await _auth(),
    );
    return SharedWorkout.fromJson(response.data!);
  }
}

enum FriendStatus { incoming, outgoing, friend }

class FriendConnection {
  const FriendConnection(this.id, this.userUid, this.displayName, this.status);

  final String id;
  final String userUid;
  final String displayName;
  final FriendStatus status;

  factory FriendConnection.fromJson(dynamic value) {
    final json = value as Map<String, dynamic>;
    return FriendConnection(
      json['id'] as String,
      json['userUid'] as String,
      friendDisplayName(json['displayName'] as String),
      FriendStatus.values.byName(json['status'] as String),
    );
  }
}

class WorkoutSharing {
  WorkoutSharing(this.enabled, this.shares, {bool? hasUnrevokedShares})
    : hasUnrevokedShares = hasUnrevokedShares ?? shares.isNotEmpty;

  final bool enabled;
  final List<WorkoutShareRecipient> shares;
  final bool hasUnrevokedShares;

  factory WorkoutSharing.fromJson(dynamic value) {
    final json = value as Map<String, dynamic>;
    final shares = (json['shares'] as List)
        .map(WorkoutShareRecipient.fromJson)
        .toList();
    return WorkoutSharing(
      json['sharingEnabled'] as bool,
      shares,
      hasUnrevokedShares:
          (json['hasUnrevokedShares'] as bool?) ?? shares.isNotEmpty,
    );
  }
}

class WorkoutShareRecipient {
  const WorkoutShareRecipient(this.id, this.recipientUid, this.displayName);

  final String id;
  final String recipientUid;
  final String displayName;

  factory WorkoutShareRecipient.fromJson(dynamic value) {
    final json = value as Map<String, dynamic>;
    return WorkoutShareRecipient(
      json['id'] as String,
      json['recipientUid'] as String,
      friendDisplayName(json['displayName'] as String),
    );
  }
}

class SharedWorkout {
  const SharedWorkout({
    required this.id,
    required this.ownerName,
    required this.performedAt,
    required this.exerciseCount,
    required this.setCount,
    required this.totalRepetitions,
  });

  final String id;
  final String ownerName;
  final DateTime performedAt;
  final int exerciseCount;
  final int setCount;
  final int totalRepetitions;

  factory SharedWorkout.fromJson(dynamic value) {
    final json = value as Map<String, dynamic>;
    return SharedWorkout(
      id: json['id'] as String,
      ownerName: friendDisplayName(json['ownerName'] as String),
      performedAt: DateTime.parse(json['performedAtUtc'] as String),
      exerciseCount: json['exerciseCount'] as int,
      setCount: json['setCount'] as int,
      totalRepetitions: json['totalRepetitions'] as int,
    );
  }
}

String friendDisplayName(String name) =>
    name.trim().isEmpty ? 'GymTracker user' : name;

String friendSharingError(Object error, String fallback) {
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map && data['error'] is String) return data['error'] as String;
  }
  return fallback;
}
