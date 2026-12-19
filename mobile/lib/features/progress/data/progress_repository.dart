import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../domain/home_summary_models.dart';
import '../domain/progress_models.dart';
import '../domain/progress_repository.dart';
import 'home_summary_json.dart';
import 'progress_auth.dart';
import 'progress_json.dart';

final progressRepositoryProvider = Provider<ProgressRepository>(
  (ref) => DioProgressRepository(ref.watch(apiClientProvider)),
);

class DioProgressRepository implements ProgressRepository {
  const DioProgressRepository(this.client);
  final Dio client;

  @override
  Future<ProgressData> load({int weeks = 8}) async {
    final response = await client.get<Map<String, dynamic>>(
      '/api/progress',
      queryParameters: {'weeks': weeks},
      options: await progressAuthOptions(),
    );
    return parseProgressData(response.data!);
  }

  @override
  Future<List<MuscleCount>> currentWeekMuscles() async {
    final response = await client.get<List<dynamic>>(
      '/api/progress/muscles/current-week',
      options: await progressAuthOptions(),
    );
    return response.data!.map(parseMuscleCount).toList();
  }

  @override
  Future<BodyMapData> currentWeekBodyMap() async {
    final response = await client.get<Map<String, dynamic>>(
      '/api/progress/body-map/current-week',
      options: await progressAuthOptions(),
    );
    return parseBodyMapData(response.data!);
  }

  @override
  Future<HomeSummaryData> homeSummary() async {
    final response = await client.get<Map<String, dynamic>>(
      '/api/progress/home-summary',
      options: await progressAuthOptions(),
    );
    return parseHomeSummaryData(response.data!);
  }

  /// Requests a read-only explanation of the caller's computed progress.
  /// The response is never persisted as a workout or metric.
  Future<String> insight({CancelToken? cancelToken}) async {
    final response = await client.post<Map<String, dynamic>>(
      '/api/ai/progress-insight',
      options: await progressAuthOptions(),
      cancelToken: cancelToken,
    );
    final body = response.data;
    if (body == null || body['persisted'] == true) {
      throw StateError('The AI progress insight cannot be persisted.');
    }
    final proposal = body['proposal'];
    if (proposal is! Map) {
      throw StateError(
        'The AI progress insight response is missing its proposal.',
      );
    }
    final explanation = proposal['explanation'];
    if (explanation is! String || explanation.trim().isEmpty) {
      throw StateError('The AI progress insight response is empty.');
    }
    return explanation.trim();
  }

  @override
  Future<void> respondToInvitation(String invitationId, String decision) async {
    await client.put<void>(
      '/api/joint-workout-invitations/${Uri.encodeComponent(invitationId)}/response',
      data: {'decision': decision},
      options: await progressAuthOptions(),
    );
  }
}
