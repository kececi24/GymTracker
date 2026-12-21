import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../domain/friend_sharing_models.dart';

final friendSharingRepositoryProvider = Provider<FriendSharingRepository>(
  (ref) => FriendSharingRepository(ref.watch(apiClientProvider)),
);

class FriendSharingRepository {
  const FriendSharingRepository(this._client);

  final Dio _client;

  Future<Options> _auth([String? expectedUid]) async {
    final user = FirebaseAuth.instance.currentUser;
    if (expectedUid != null && user?.uid != expectedUid) {
      throw StateError('Account changed.');
    }
    final token = await user?.getIdToken();
    if (token == null) throw StateError('Sign in to manage your friends.');
    return Options(headers: {'Authorization': 'Bearer $token'});
  }

  Future<List<FriendConnection>> friends() async {
    final response = await _client.get<List<dynamic>>(
      '/api/friends',
      options: await _auth(),
    );
    return response.data!.map(_readFriend).toList();
  }

  static const _groups = '/api/friend-groups';

  Future<List<ChatGroup>> groups(String uid) async {
    final response = await _client.get<List<dynamic>>(
      _groups,
      options: await _auth(uid),
    );
    return response.data!
        .map(
          (g) => ChatGroup(g['id'], g['name'], g['creatorUid'], {
            for (final m in g['members'])
              m['userUid'] as String: m['displayName'] as String,
          }),
        )
        .toList();
  }

  Future<void> createGroup(String uid, String name) async {
    await _client.post(
      _groups,
      data: {'name': name},
      options: await _auth(uid),
    );
  }

  Future<void> changeMember(
    String uid,
    String group,
    String member,
    bool include,
  ) async {
    await _client.put(
      '$_groups/$group/members',
      data: {'userUid': member, 'include': include},
      options: await _auth(uid),
    );
  }

  Future<List<ChatMessage>> messages(
    String uid,
    String group, {
    int? before,
    int? after,
  }) async {
    final response = await _client.get<List<dynamic>>(
      '$_groups/$group/messages',
      queryParameters: {'before': ?before, 'after': ?after},
      options: await _auth(uid),
    );
    return response.data!
        .map(
          (m) => ChatMessage(
            m['id'],
            m['senderUid'],
            m['displayName'],
            m['text'],
            DateTime.parse(m['sentAtUtc']).toLocal(),
          ),
        )
        .toList();
  }

  Future<void> sendMessage(String uid, String group, String text) async {
    await _client.post(
      '$_groups/$group/messages',
      data: {'text': text},
      options: await _auth(uid),
    );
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
    return readWorkoutSharing(response.data!);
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
    return response.data!.map(_readSharedWorkout).toList();
  }

  Future<SharedWorkout> receivedWorkout(String shareId) async {
    final response = await _client.get<Map<String, dynamic>>(
      '/api/shared-workouts/$shareId',
      options: await _auth(),
    );
    return _readSharedWorkout(response.data!);
  }
}

String friendSharingError(Object error, String fallback) {
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map && data['error'] is String) return data['error'] as String;
  }
  return fallback;
}

FriendConnection _readFriend(dynamic value) {
  final json = value as Map<String, dynamic>;
  return FriendConnection(
    json['id'] as String,
    json['userUid'] as String,
    friendDisplayName(json['displayName'] as String),
    FriendStatus.values.byName(json['status'] as String),
  );
}

WorkoutSharing readWorkoutSharing(dynamic value) {
  final json = value as Map<String, dynamic>;
  final shares = (json['shares'] as List).map(_readRecipient).toList();
  return WorkoutSharing(
    json['sharingEnabled'] as bool,
    shares,
    hasUnrevokedShares:
        (json['hasUnrevokedShares'] as bool?) ?? shares.isNotEmpty,
  );
}

WorkoutShareRecipient _readRecipient(dynamic value) {
  final json = value as Map<String, dynamic>;
  return WorkoutShareRecipient(
    json['id'] as String,
    json['recipientUid'] as String,
    friendDisplayName(json['displayName'] as String),
  );
}

SharedWorkout _readSharedWorkout(dynamic value) {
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
