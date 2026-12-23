import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../application/coach_models.dart';
import '../application/coach_purpose.dart';
import 'coach_conversation_link_store.dart';

final coachLinkStoreProvider = Provider<CoachConversationLinkStore>(
  (ref) => CoachConversationLinkStore(),
);

final coachRepositoryProvider = Provider<CoachRepository>(
  (ref) => CoachRepository(
    client: ref.watch(apiClientProvider),
    linkStore: ref.watch(coachLinkStoreProvider),
  ),
);

class CoachRepository {
  CoachRepository({
    required this._client,
    required this._linkStore,
    this._tokenProvider,
    this._ownerUidProvider,
  });

  final Dio _client;
  final CoachConversationLinkStore _linkStore;
  final Future<String?> Function()? _tokenProvider;
  final String? Function()? _ownerUidProvider;

  static const _aiTimeout = Duration(seconds: 35);

  String? get currentOwnerUid {
    if (_ownerUidProvider != null) return _ownerUidProvider();
    try {
      return FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {
      return null;
    }
  }

  Future<Options> _authOptions({Duration? receiveTimeout}) async {
    String? token;
    if (_tokenProvider != null) {
      token = await _tokenProvider();
    } else {
      try {
        token = await FirebaseAuth.instance.currentUser?.getIdToken();
      } catch (_) {
        token = null;
      }
    }
    if (token == null || token.isEmpty) {
      throw const CoachApiException(
        message: 'Sign in to use AI Coach.',
        reason: 'Unauthorized',
        statusCode: 401,
      );
    }
    return Options(
      headers: {'Authorization': 'Bearer $token'},
      receiveTimeout: receiveTimeout,
    );
  }

  CoachApiException _mapDioError(
    DioException error, {
    String? fallbackOriginalText,
  }) {
    if (error.type == DioExceptionType.cancel) {
      return CoachApiException(
        message: 'Request cancelled.',
        reason: 'Cancelled',
        originalText: fallbackOriginalText,
      );
    }
    if (error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.connectionTimeout) {
      return CoachApiException(
        message: 'Coach timed out. Your draft was preserved.',
        reason: 'Timeout',
        statusCode: 504,
        originalText: fallbackOriginalText,
      );
    }
    final statusCode = error.response?.statusCode;
    final data = error.response?.data;
    if (data is Map) {
      final reason =
          (data['reason'] ?? data['failureReason'] ?? 'ProviderUnavailable')
              .toString();
      final msg =
          (data['error'] ??
                  data['message'] ??
                  'Coach is unavailable right now.')
              .toString();
      final original = data['originalText'] as String? ?? fallbackOriginalText;
      return CoachApiException(
        message: msg,
        reason: reason,
        statusCode: statusCode,
        originalText: original,
      );
    }
    return CoachApiException(
      message: 'Could not reach AI Coach. Check your connection and retry.',
      reason: 'ProviderUnavailable',
      statusCode: statusCode,
      originalText: fallbackOriginalText,
    );
  }

  Future<CoachStatus> getStatus() async {
    try {
      final response = await _client.get<Map<String, dynamic>>(
        '/api/coach/conversations/status',
        options: await _authOptions(),
      );
      return CoachStatus.fromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<List<CoachConversationSummary>> listConversations({
    String? purpose,
  }) async {
    try {
      final response = await _client.get<List<dynamic>>(
        '/api/coach/conversations',
        queryParameters: purpose == null ? null : {'purpose': purpose},
        options: await _authOptions(),
      );
      return (response.data ?? const [])
          .map(
            (e) => CoachConversationSummary.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          )
          .toList();
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  /// Reconciles owner-scoped local conversation links with the authoritative
  /// server list so reinstalls or other devices stay synchronized.
  Future<Map<CoachPurpose, String>> reconcileLinks() async {
    final owner = currentOwnerUid;
    final list = await listConversations();
    final serverLinks = <CoachPurpose, String>{};
    for (final item in list) {
      final purpose = CoachPurpose.tryParse(item.purpose);
      if (purpose != null && !serverLinks.containsKey(purpose)) {
        serverLinks[purpose] = item.id;
      }
    }
    if (owner != null && owner.isNotEmpty) {
      await _linkStore.replaceOwnerLinks(owner, serverLinks);
    }
    return serverLinks;
  }

  Future<String?> readCachedConversationId(CoachPurpose purpose) async {
    final owner = currentOwnerUid;
    if (owner == null || owner.isEmpty) return null;
    return _linkStore.readLink(owner, purpose);
  }

  Future<CoachConversationSummary> ensurePurposeConversation(
    CoachPurpose purpose,
  ) async {
    try {
      final response = await _client.post<Map<String, dynamic>>(
        '/api/coach/conversations',
        data: {'purpose': purpose.apiValue},
        options: await _authOptions(),
      );
      final summary = CoachConversationSummary.fromJson(response.data!);
      final owner = currentOwnerUid;
      if (owner != null && owner.isNotEmpty) {
        await _linkStore.writeLink(owner, purpose, summary.id);
      }
      return summary;
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<CoachConversationDetail> openPurposeConversation(
    CoachPurpose purpose,
  ) async {
    // Reconcile server state so reinstall or remote creation always wins.
    final links = await reconcileLinks();
    var id = links[purpose];
    if (id == null) {
      final created = await ensurePurposeConversation(purpose);
      id = created.id;
    }
    try {
      return await getConversation(id);
    } on CoachApiException catch (e) {
      if (e.statusCode == 404) {
        final recreated = await ensurePurposeConversation(purpose);
        return getConversation(recreated.id);
      }
      rethrow;
    }
  }

  Future<CoachConversationDetail> getConversation(String id) async {
    try {
      final response = await _client.get<Map<String, dynamic>>(
        '/api/coach/conversations/$id',
        options: await _authOptions(),
      );
      return CoachConversationDetail.fromJson(response.data!);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<void> discardProgramDraft(
    String conversationId,
    String draftId,
  ) async {
    try {
      await _client.delete<void>(
        '/api/coach/conversations/$conversationId/program-drafts/$draftId',
        options: await _authOptions(),
      );
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<CoachSendResult> sendMessage({
    required String conversationId,
    required String purpose,
    required String text,
    Uint8List? imageBytes,
    CancelToken? cancelToken,
    bool requireDataAccess = false,
  }) async {
    try {
      final action = purpose == CoachPurpose.programCreation.apiValue
          ? 'program-draft'
          : 'messages';
      final response = await _client.post<Map<String, dynamic>>(
        '/api/coach/conversations/$conversationId/$action',
        data: {
          'text': text,
          'purpose': purpose,
          if (imageBytes != null) 'imageData': base64Encode(imageBytes),
          if (requireDataAccess) 'requireDataAccess': true,
        },
        options: await _authOptions(receiveTimeout: _aiTimeout),
        cancelToken: cancelToken,
      );
      return CoachSendResult.fromJson(response.data!);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<List<CoachPermissionState>> listPermissions() async {
    try {
      final response = await _client.get<List<dynamic>>(
        '/api/coach/permissions',
        options: await _authOptions(),
      );
      return (response.data ?? const [])
          .map(
            (item) => CoachPermissionState.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList();
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<CoachPermissionState> updatePermission(
    CoachPurpose purpose, {
    required bool granted,
  }) async {
    try {
      final response = await _client.put<Map<String, dynamic>>(
        '/api/coach/permissions/${purpose.apiValue}',
        data: {'granted': granted},
        options: await _authOptions(),
      );
      return CoachPermissionState.fromJson(response.data!);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<CoachPermissionState> revokePermission(CoachPurpose purpose) async {
    try {
      final response = await _client.delete<Map<String, dynamic>>(
        '/api/coach/permissions/${purpose.apiValue}',
        options: await _authOptions(),
      );
      return CoachPermissionState.fromJson(response.data!);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<CoachLoggingDraft> sendLoggingMessage({
    required String text,
    required String workoutDate,
    required String conversationId,
    String? pendingWorkoutNote,
    String? pendingWorkoutDate,
    Uint8List? imageBytes,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _client.post<Map<String, dynamic>>(
        '/api/coach/logging-draft',
        data: {
          'text': text,
          'interactive': true,
          'workoutDate': workoutDate,
          'conversationId': conversationId,
          'pendingWorkoutNote': ?pendingWorkoutNote,
          'pendingWorkoutDate': ?pendingWorkoutDate,
          if (imageBytes != null) 'imageData': base64Encode(imageBytes),
        },
        options: await _authOptions(receiveTimeout: _aiTimeout),
        cancelToken: cancelToken,
      );
      return CoachLoggingDraft.fromJson(response.data!);
    } on DioException catch (e) {
      throw _mapDioError(e, fallbackOriginalText: text);
    }
  }

  Future<List<({String name, CoachLoggingDraft draft})>> importWorkoutHistory(
    String text,
  ) async {
    try {
      final response = await _client.post<Map<String, dynamic>>(
        '/api/coach/logging-history-import',
        data: {'text': text},
        options: await _authOptions(receiveTimeout: _aiTimeout),
      );
      return (response.data!['workouts'] as List)
          .cast<Map<String, dynamic>>()
          .map(
            (workout) => (
              name: workout['name'] as String,
              draft: CoachLoggingDraft.fromJson(
                workout['draft'] as Map<String, dynamic>,
              ),
            ),
          )
          .toList();
    } on DioException catch (e) {
      throw _mapDioError(e, fallbackOriginalText: text);
    }
  }

  Future<Map<String, dynamic>> createCustomExercise({
    required String name,
    required String category,
    required String primaryTargetId,
    required bool confirmed,
    String? defaultEquipment,
  }) async {
    try {
      final response = await _client.post<Map<String, dynamic>>(
        '/api/exercises/custom',
        data: {
          'name': name,
          'category': category,
          'primaryTargetId': primaryTargetId,
          'confirmed': confirmed,
          'defaultEquipment': ?defaultEquipment,
        },
        options: await _authOptions(),
      );
      return Map<String, dynamic>.from(response.data!);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<Map<String, dynamic>> proposeProgram({
    String? instructions,
    String? conversationId,
    CancelToken? cancelToken,
  }) async {
    try {
      final body = <String, dynamic>{
        if (instructions != null && instructions.trim().isNotEmpty)
          'instructions': instructions.trim(),
        'conversationId': ?conversationId,
      };
      final response = await _client.post<Map<String, dynamic>>(
        '/api/ai/program-proposal',
        data: body.isEmpty ? null : body,
        options: await _authOptions(receiveTimeout: _aiTimeout),
        cancelToken: cancelToken,
      );
      return Map<String, dynamic>.from(response.data!['proposal'] as Map);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<void> clearLocalLinksForCurrentUser() async {
    final owner = currentOwnerUid;
    if (owner != null && owner.isNotEmpty) {
      await _linkStore.clearAccountData(owner);
    }
  }
}
