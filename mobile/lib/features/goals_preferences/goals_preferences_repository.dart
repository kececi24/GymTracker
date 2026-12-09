import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import 'goals_preferences_models.dart';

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
    return UserPreferences.fromJson(response.data!);
  }

  Future<UserPreferences> updatePreferences(Map<String, Object?> patch) async {
    final (uid, options) = await _auth();
    final response = await client.put<Map<String, dynamic>>(
      '/api/users/$uid/preferences',
      data: patch,
      options: options,
    );
    return UserPreferences.fromJson(response.data!);
  }

  Future<List<UserGoal>> listGoals() async {
    final (uid, options) = await _auth();
    final response = await client.get<List<dynamic>>(
      '/api/users/$uid/goals',
      options: options,
    );
    return (response.data ?? const [])
        .map((raw) => UserGoal.fromJson(Map<String, dynamic>.from(raw as Map)))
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
    return UserGoal.fromJson(response.data!);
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
    return UserGoal.fromJson(response.data!);
  }

  Future<void> deleteGoal(String goalId) async {
    final (uid, options) = await _auth();
    await client.delete<void>(
      '/api/users/$uid/goals/$goalId',
      options: options,
    );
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
