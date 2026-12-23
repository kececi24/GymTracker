import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../domain/joint_workouts.dart';

class ApiJointWorkoutRepository implements JointWorkoutRepository {
  const ApiJointWorkoutRepository(this._client, {this.getAuthToken});

  final Dio _client;
  final Future<String?> Function()? getAuthToken;

  Future<Options> _auth() async {
    final token = getAuthToken == null
        ? await FirebaseAuth.instance.currentUser?.getIdToken()
        : await getAuthToken!();
    if (token == null) throw StateError('Sign in to view joint workouts.');
    return Options(headers: {'Authorization': 'Bearer $token'});
  }

  @override
  Future<List<JointInvitation>> invitations() async {
    final response = await _client.get<List<dynamic>>(
      '/api/joint-workout-invitations',
      options: await _auth(),
    );
    return [
      for (final item in response.data!.cast<Map<String, dynamic>>())
        JointInvitation(
          id: item['id'] as String,
          sessionId: item['sessionId'] as String,
          participantUid: item['participantUid'] as String,
          participantName: item['participantDisplayName'] as String,
          isOrganizer: item['role'] == 'owner',
          status: JointInvitationStatus.values.byName(item['status'] as String),
          startAtUtc: DateTime.parse(item['startAtUtc'] as String).toUtc(),
          programName: item['programName'] as String?,
          isCancelled: item['cancelledAtUtc'] != null,
          isCompleted: item['isCompleted'] as bool,
        ),
    ];
  }

  @override
  Future<void> invite(String sessionId, String inviteeUid) => _send(
    'POST',
    '/api/scheduled-sessions/${Uri.encodeComponent(sessionId)}/invitations',
    {'inviteeUid': inviteeUid},
  );

  @override
  Future<void> respond(String invitationId, {required bool accept}) => _send(
    'PUT',
    '/api/joint-workout-invitations/${Uri.encodeComponent(invitationId)}'
        '/response',
    {'decision': accept ? 'accepted' : 'declined'},
  );

  @override
  Future<void> cancelForEveryone(String sessionId) =>
      _send('DELETE', '/api/joint-workouts/${Uri.encodeComponent(sessionId)}');

  Future<void> _send(String method, String path, [Object? data]) async {
    try {
      await _client.request<void>(
        path,
        data: data,
        options: (await _auth()).copyWith(method: method),
      );
    } on DioException catch (error) {
      final status = error.response?.statusCode ?? 0;
      final body = error.response?.data;
      final message = body is Map ? body['error'] : null;
      if (status >= 400 && status < 500 && message is String) {
        throw JointWorkoutRejected(message);
      }
      rethrow;
    }
  }
}
