import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';

enum ReportTargetType { groupMessage, user, coachResponse }

class ReportTarget {
  const ReportTarget.groupMessage({required this.id, required String groupId})
    : groupId = groupId,
      type = ReportTargetType.groupMessage;

  const ReportTarget.user({required this.id, this.groupId})
    : type = ReportTargetType.user;

  const ReportTarget.coachResponse({required this.id})
    : type = ReportTargetType.coachResponse,
      groupId = null;

  final String id;
  final String? groupId;
  final ReportTargetType type;
}

enum ReportReason {
  harassment('Harassment or hate'),
  spam('Spam or scam'),
  inappropriate('Inappropriate content'),
  unsafe('Unsafe advice or behavior'),
  other('Something else');

  const ReportReason(this.label);
  final String label;
}

class ModerationReportException implements Exception {
  const ModerationReportException(this.message);
  final String message;
}

final moderationRepositoryProvider = Provider<ModerationRepository>(
  (ref) => ModerationRepository(ref.watch(apiClientProvider)),
);

class ModerationRepository {
  ModerationRepository(
    this._client, {
    Future<String?> Function(String expectedUid)? tokenProvider,
  }) : _tokenProvider = tokenProvider ?? _readToken;

  final Dio _client;
  final Future<String?> Function(String expectedUid) _tokenProvider;

  Future<void> submit({
    required String reporterUid,
    required ReportTarget target,
    required ReportReason reason,
  }) async {
    try {
      final token = await _tokenProvider(reporterUid);
      if (token == null || token.isEmpty) {
        throw const ModerationReportException('Sign in again to report.');
      }
      final response = await _client.post<Map<String, dynamic>>(
        '/api/moderation/reports',
        data: {
          'targetType': target.type.name,
          'targetId': target.id,
          'groupId': ?target.groupId,
          'reason': reason.name,
        },
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      final id = response.data?['id'];
      if ((response.statusCode != 200 && response.statusCode != 201) ||
          id is! String ||
          id.isEmpty) {
        throw const ModerationReportException(
          'Could not confirm your report. Try again.',
        );
      }
    } on DioException catch (error) {
      throw ModerationReportException(switch (error.response?.statusCode) {
        401 => 'Sign in again to report.',
        403 || 404 => 'This item is no longer available to report.',
        429 => 'Too many reports. Try again later.',
        _ => 'Could not send your report. Try again.',
      });
    }
  }

  static Future<String?> _readToken(String expectedUid) async {
    final auth = FirebaseAuth.instance;
    final user = auth.currentUser;
    if (user == null || user.uid != expectedUid) return null;
    final token = await user.getIdToken();
    return auth.currentUser?.uid == expectedUid ? token : null;
  }
}
