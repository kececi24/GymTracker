import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../domain/goals_preferences_models.dart';

final goalsPreferencesRepositoryProvider = Provider<GoalsPreferencesRepository>(
  (ref) => GoalsPreferencesRepository(ref.watch(apiClientProvider)),
);

class GoalsPreferencesRepository {
  const GoalsPreferencesRepository(this.client);

  final Dio client;

  Future<(String uid, Options options)> _auth() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('Sign in to manage your goals and preferences.');
    }
    final token = await user.getIdToken();
    return (
      Uri.encodeComponent(user.uid),
      Options(headers: {'Authorization': 'Bearer $token'}),
    );
  }

  Future<UserPreferences> loadPreferences() async {
    final (uid, options) = await _auth();
    final response = await client.get<Map<String, dynamic>>(
      '/api/users/$uid/preferences',
      options: options,
    );
    return _readPreferences(response.data!);
  }

  Future<UserPreferences> updatePreferences(Map<String, Object?> patch) async {
    final (uid, options) = await _auth();
    final response = await client.put<Map<String, dynamic>>(
      '/api/users/$uid/preferences',
      data: patch,
      options: options,
    );
    return _readPreferences(response.data!);
  }

  Future<List<UserGoal>> listGoals() async {
    final (uid, options) = await _auth();
    final response = await client.get<List<dynamic>>(
      '/api/users/$uid/goals',
      options: options,
    );
    return (response.data ?? const [])
        .map((raw) => _readGoal(Map<String, dynamic>.from(raw as Map)))
        .toList();
  }

  Future<UserGoal> createGoal({
    required GoalType goalType,
    required String title,
    String? targetMetric,
    String? targetDate,
    bool? isPrimary,
  }) async {
    final (uid, options) = await _auth();
    final response = await client.post<Map<String, dynamic>>(
      '/api/users/$uid/goals',
      data: {
        'goalType': goalType.apiValue,
        'title': title.trim(),
        'targetMetric': targetMetric?.trim().isEmpty == true
            ? null
            : targetMetric?.trim(),
        'targetDate': targetDate,
        'isPrimary': isPrimary,
      },
      options: options,
    );
    return _readGoal(response.data!);
  }

  Future<UserGoal> updateGoal({
    required String goalId,
    required GoalType goalType,
    required String title,
    String? targetMetric,
    String? targetDate,
    bool? isPrimary,
    bool? isActive,
  }) async {
    final (uid, options) = await _auth();
    final response = await client.put<Map<String, dynamic>>(
      '/api/users/$uid/goals/$goalId',
      data: {
        'goalType': goalType.apiValue,
        'title': title.trim(),
        'targetMetric': targetMetric?.trim().isEmpty == true
            ? null
            : targetMetric?.trim(),
        'targetDate': targetDate,
        'isPrimary': isPrimary,
        'isActive': isActive,
      },
      options: options,
    );
    return _readGoal(response.data!);
  }

  Future<void> deleteGoal(String goalId) async {
    final (uid, options) = await _auth();
    await client.delete<void>(
      '/api/users/$uid/goals/$goalId',
      options: options,
    );
  }

  /// Requests an editable goal proposal. The proposal is never persisted by
  /// this call; the caller must show it for review and save it explicitly.
  Future<String> suggestGoal({CancelToken? cancelToken}) async {
    final (_, options) = await _auth();
    final response = await client.post<Map<String, dynamic>>(
      '/api/ai/goal-suggestion',
      options: options,
      cancelToken: cancelToken,
    );
    return _readProposalText(
      response.data,
      field: 'primaryGoal',
      label: 'goal suggestion',
    );
  }

  String _readProposalText(
    Map<String, dynamic>? body, {
    required String field,
    required String label,
  }) {
    if (body == null || body['persisted'] == true) {
      throw StateError('The AI $label cannot be persisted automatically.');
    }
    final proposal = body['proposal'];
    if (proposal is! Map) {
      throw StateError('The AI $label response is missing its proposal.');
    }
    final value = proposal[field];
    if (value is! String || value.trim().isEmpty) {
      throw StateError('The AI $label response is empty.');
    }
    return value.trim();
  }

  Future<String> uploadAvatar(String base64Image) async {
    final (uid, options) = await _auth();
    final response = await client.put<Map<String, dynamic>>(
      '/api/users/$uid/avatar',
      data: {'imageData': base64Image},
      options: options,
    );
    return response.data!['imageData'] as String;
  }

  Future<void> deleteAvatar() async {
    final (uid, options) = await _auth();
    await client.delete<void>('/api/users/$uid/avatar', options: options);
  }

  /// Sends the user's voluntary gym history to the AI review gateway so the
  /// server can store a private internal coaching note (never returned to UI).
  Future<void> reviewGymStory({String? gymStory}) async {
    final (_, options) = await _auth();
    await client.post<Map<String, dynamic>>(
      '/api/ai/review-gym-story',
      data: {'gymStory': ?gymStory},
      options: options,
    );
  }

  /// Marks the user's gym story as viewed once on the Profile screen.
  Future<void> acknowledgeGymStoryViewed() async {
    final (uid, options) = await _auth();
    await client.post<void>(
      '/api/users/$uid/gym-story/acknowledge',
      options: options,
    );
  }
}

UserGoal _readGoal(Map<String, dynamic> json) => UserGoal(
  id: json['id'] as String,
  goalType: GoalType.fromApi(json['goalType'] as String?),
  title: json['title'] as String? ?? '',
  targetMetric: json['targetMetric'] as String?,
  targetDate: json['targetDate'] as String?,
  isPrimary: json['isPrimary'] as bool? ?? false,
  isActive: json['isActive'] as bool? ?? true,
);

UserPreferences _readPreferences(Map<String, dynamic> json) => UserPreferences(
  experienceLevel: json['experienceLevel'] as String?,
  availableEquipment: json['availableEquipment'] as String?,
  preferredTrainingStyles: json['preferredTrainingStyles'] as String?,
  themePreference: json['themePreference'] as String? ?? 'dark',
  displayTimezone: json['displayTimezone'] as String? ?? 'UTC',
  workoutRemindersEnabled: json['workoutRemindersEnabled'] as bool? ?? true,
  defaultReminderLeadMinutes:
      (json['defaultReminderLeadMinutes'] as num?)?.round() ?? 30,
  allowFriendRequests: json['allowFriendRequests'] as bool? ?? false,
  allowWorkoutSharing: json['allowWorkoutSharing'] as bool? ?? false,
  friendRequestsPromptAnswered:
      json['friendRequestsPromptAnswered'] as bool? ?? false,
  workoutSharingPromptDismissed:
      json['workoutSharingPromptDismissed'] as bool? ?? false,
  sex: json['sex'] as String?,
  progressExerciseRecordIds: _readIdList(json['progressExerciseRecordIds']),
  profilePersonalRecordIds: _readIdList(json['profilePersonalRecordIds']),
);

List<String> _readIdList(Object? raw) {
  if (raw is! List) return const [];
  return raw
      .whereType<String>()
      .map((id) => id.trim())
      .where((id) => id.isNotEmpty)
      .toList(growable: false);
}

String goalsPreferencesError(Object error, String fallback) {
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map) {
      final backendError = data['error'];
      if (backendError is String && backendError.trim().isNotEmpty) {
        return backendError.trim();
      }
    }
  }
  return fallback;
}
