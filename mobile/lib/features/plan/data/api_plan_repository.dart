import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/notifications/device_push_service.dart';
import '../../workouts/data/training_program_mapper.dart';
import '../../workouts/domain/training_programs.dart';
import '../domain/plan_models.dart';
import '../domain/plan_repository.dart';
import 'plan_json.dart';

class ApiPlanRepository implements PlanRepository {
  const ApiPlanRepository(this._client, this._pushService, {this.getAuthToken});

  final Dio _client;
  final DevicePushService? _pushService;
  final Future<String?> Function()? getAuthToken;

  Future<Options> _auth() async {
    final token = getAuthToken == null
        ? await FirebaseAuth.instance.currentUser?.getIdToken()
        : await getAuthToken!();
    if (token == null) throw StateError('Sign in to view your plan.');
    return Options(headers: {'Authorization': 'Bearer $token'});
  }

  @override
  Future<List<ScheduledSession>> sessions(DateTime from, DateTime to) async {
    final response = await _client.get<List<dynamic>>(
      '/api/scheduled-sessions',
      queryParameters: {
        'from': from.toUtc().toIso8601String(),
        'to': to.toUtc().toIso8601String(),
      },
      options: await _auth(),
    );
    return response.data!
        .map((item) => scheduledSessionFromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<PlanProgramChoice>> programs() async {
    final response = await _client.get<List<dynamic>>(
      '/api/programs',
      options: await _auth(),
    );
    return response.data!
        .map((item) => planProgramChoiceFromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<TrainingProgram> version(String id) async {
    final response = await _client.get<Map<String, dynamic>>(
      '/api/program-versions/$id',
      options: await _auth(),
    );
    return trainingProgramFromApi(response.data!, versionId: id);
  }

  @override
  Future<void> create(
    DateTime localStart,
    String versionId,
    int reminderMinutes,
  ) async {
    await _client.post<void>(
      '/api/scheduled-sessions',
      data: _scheduleBody(localStart, versionId, reminderMinutes),
      options: await _auth(),
    );
  }

  @override
  Future<void> move(
    String id,
    DateTime localStart,
    String versionId,
    int reminderMinutes,
  ) async {
    await _client.put<void>(
      '/api/scheduled-sessions/$id',
      data: _scheduleBody(localStart, versionId, reminderMinutes),
      options: await _auth(),
    );
  }

  @override
  Future<void> cancel(String id) async => _client.delete<void>(
    '/api/scheduled-sessions/$id',
    options: await _auth(),
  );

  @override
  Future<bool> registerReminders() async {
    final service = _pushService;
    if (service == null) {
      return false;
    }
    return service.registerReminders();
  }

  Future<void> registerToken(String token) async {
    final service = _pushService;
    if (service == null) {
      return;
    }
    await service.upsertDeviceToken(token);
  }

  Map<String, Object> _scheduleBody(
    DateTime localStart,
    String versionId,
    int reminderMinutes,
  ) => {
    'localStart':
        '${localStart.year.toString().padLeft(4, '0')}-'
        '${localStart.month.toString().padLeft(2, '0')}-'
        '${localStart.day.toString().padLeft(2, '0')}T'
        '${localStart.hour.toString().padLeft(2, '0')}:'
        '${localStart.minute.toString().padLeft(2, '0')}',
    'programVersionId': versionId,
    'reminderLeadMinutes': reminderMinutes,
  };
}
