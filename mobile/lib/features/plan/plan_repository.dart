import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/notifications/device_push_service.dart';

final planRepositoryProvider = Provider<PlanRepository>(
  (ref) => PlanRepository(
    ref.watch(apiClientProvider),
    ref.watch(devicePushServiceProvider),
  ),
);

class PlanRepository {
  const PlanRepository(this.client, [this.pushService]);
  final Dio client;
  final DevicePushService? pushService;

  Future<Options> _auth() async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) throw StateError('Sign in to view your plan.');
    return Options(headers: {'Authorization': 'Bearer $token'});
  }

  Future<List<Map<String, dynamic>>> sessions(
    DateTime from,
    DateTime to,
  ) async {
    final response = await client.get<List<dynamic>>(
      '/api/scheduled-sessions',
      queryParameters: {
        'from': from.toUtc().toIso8601String(),
        'to': to.toUtc().toIso8601String(),
      },
      options: await _auth(),
    );
    return response.data!
        .map((x) => Map<String, dynamic>.from(x as Map))
        .toList();
  }

  Future<List<Map<String, dynamic>>> programs() async {
    final response = await client.get<List<dynamic>>(
      '/api/programs',
      options: await _auth(),
    );
    return response.data!
        .map((x) => Map<String, dynamic>.from(x as Map))
        .toList();
  }

  Future<Map<String, dynamic>> version(String id) async {
    final response = await client.get<Map<String, dynamic>>(
      '/api/program-versions/$id',
      options: await _auth(),
    );
    return response.data!;
  }

  Future<void> create(
    DateTime localStart,
    String versionId,
    int reminderMinutes,
  ) async {
    await client.post<void>(
      '/api/scheduled-sessions',
      data: {
        'localStart': _localIso(localStart),
        'programVersionId': versionId,
        'reminderLeadMinutes': reminderMinutes,
      },
      options: await _auth(),
    );
  }

  Future<void> move(
    String id,
    DateTime localStart,
    String versionId,
    int reminderMinutes,
  ) async {
    await client.put<void>(
      '/api/scheduled-sessions/$id',
      data: {
        'localStart': _localIso(localStart),
        'programVersionId': versionId,
        'reminderLeadMinutes': reminderMinutes,
      },
      options: await _auth(),
    );
  }

  Future<void> cancel(String id) async => client.delete<void>(
    '/api/scheduled-sessions/$id',
    options: await _auth(),
  );

  Future<bool> registerReminders() async {
    final service = pushService;
    if (service == null) {
      return false;
    }
    return service.registerReminders();
  }

  Future<void> registerToken(String token) async {
    final service = pushService;
    if (service == null) {
      return;
    }
    await service.upsertDeviceToken(token);
  }

  String _localIso(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}T${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
}
