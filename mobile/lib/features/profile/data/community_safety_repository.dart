import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';

final communitySafetyProvider = Provider<CommunitySafetyRepository>(
  (ref) => CommunitySafetyRepository(ref.watch(apiClientProvider)),
);

class CommunitySafetyRepository {
  const CommunitySafetyRepository(this.client);

  final Dio client;

  Future<Options> _auth(String uid) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.uid != uid) throw StateError('Account changed.');
    final token = await user.getIdToken();
    if (token == null || FirebaseAuth.instance.currentUser?.uid != uid) {
      throw StateError('Sign in again.');
    }
    return Options(headers: {'Authorization': 'Bearer $token'});
  }

  Future<({String version, bool accepted})> terms(String uid) async {
    final response = await client.get<Map<String, dynamic>>(
      '/api/community/terms',
      options: await _auth(uid),
    );
    return (
      version: response.data!['version'] as String,
      accepted: response.data!['accepted'] as bool,
    );
  }

  Future<void> accept(String uid, String version) async {
    await client.put<void>(
      '/api/community/terms',
      data: {'version': version},
      options: await _auth(uid),
    );
  }

  Future<void> block(String uid, String target) async {
    await client.post<void>(
      '/api/community/blocks',
      data: {'userUid': target},
      options: await _auth(uid),
    );
  }

  Future<void> unblock(String uid, String target) async {
    await client.delete<void>(
      '/api/community/blocks/${Uri.encodeComponent(target)}',
      options: await _auth(uid),
    );
  }

  Future<List<({String uid, String name})>> blockedUsers(String uid) async {
    final response = await client.get<List<dynamic>>(
      '/api/community/blocks',
      options: await _auth(uid),
    );
    return [
      for (final row in response.data!)
        (uid: row['userUid'] as String, name: row['displayName'] as String),
    ];
  }
}
