import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/features/plan/data/api_plan_repository.dart';

void main() {
  test(
    'Plan requests preserve the schedule wire format and version snapshot',
    () async {
      final adapter = _PlanApi();
      final client = Dio(BaseOptions(baseUrl: 'https://plan.test'))
        ..httpClientAdapter = adapter;
      addTearDown(client.close);
      final repository = ApiPlanRepository(
        client,
        null,
        getAuthToken: () async => 'test-token',
      );
      final from = DateTime(2026, 12, 1);
      final to = DateTime(2027, 1, 1);
      final start = DateTime(2026, 12, 20, 9, 5, 42);

      final calendar = await repository.calendar(from, to);
      final sessions = calendar.sessions;
      final programs = await repository.programs();
      final program = await repository.version('specific-version');
      await repository.create(start, 'specific-version', 15);
      await repository.move('session', start, 'specific-version', 0);
      await repository.cancel('session');

      expect(
        adapter.requests.map((request) => (request.method, request.path)),
        [
          ('GET', '/api/plan/calendar'),
          ('GET', '/api/programs'),
          ('GET', '/api/program-versions/specific-version'),
          ('POST', '/api/scheduled-sessions'),
          ('PUT', '/api/scheduled-sessions/session'),
          ('DELETE', '/api/scheduled-sessions/session'),
        ],
      );
      expect(
        adapter.requests.map((request) => request.headers['Authorization']),
        everyElement('Bearer test-token'),
      );
      expect(adapter.requests.first.queryParameters, {
        'fromDate': '2026-12-01',
        'toDate': '2027-01-01',
      });
      expect(adapter.requests[3].data, {
        'localStart': '2026-12-20T09:05',
        'programVersionId': 'specific-version',
        'reminderLeadMinutes': 15,
      });
      expect(adapter.requests[4].data, {
        'localStart': '2026-12-20T09:05',
        'programVersionId': 'specific-version',
        'reminderLeadMinutes': 0,
      });
      expect(adapter.requests.last.data, isNull);

      expect(sessions.single.localStart, DateTime.utc(2026, 12, 20, 9, 5));
      expect(calendar.timezone, 'Europe/Istanbul');
      expect(calendar.workouts.single.id, 'workout');
      expect(sessions.single.programVersionId, 'specific-version');
      expect(sessions.single.reminderLeadMinutes, 15);
      expect(programs.single.versionId, 'current-version');
      expect(program.versionId, 'specific-version');
      expect(program.name, 'Original program');
      expect(program.description, 'Full prescription');
      expect(program.category, 'Intermediate');
      expect(program.moves, ['Bench Press']);
      expect(program.exerciseIds, ['bench-press']);
      expect(program.targetSets, [4]);
      expect(program.targetReps, [7]);
      expect(program.targetLoads, [52.5]);
      expect(program.restSeconds, [90]);
    },
  );
}

class _PlanApi implements HttpClientAdapter {
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final response = switch ((options.method, options.path)) {
      ('GET', '/api/plan/calendar') => {
        'displayTimezone': 'Europe/Istanbul',
        'sessions': [
          {
            'id': 'session',
            'localStart': '2026-12-20T09:05:00',
            'programVersionId': 'specific-version',
            'reminderLeadMinutes': 15,
          },
        ],
        'workouts': [
          {'id': 'workout', 'localPerformedAt': '2026-12-19T09:05:00'},
        ],
      },
      ('GET', '/api/programs') => [
        {'name': 'Revised program', 'currentVersionId': 'current-version'},
      ],
      ('GET', '/api/program-versions/specific-version') => {
        'id': 'specific-version',
        'programId': 'program',
        'name': 'Original program',
        'description': 'Full prescription',
        'recommendedExperienceLevel': 'Intermediate',
        'exercises': [
          {
            'exerciseId': 'bench-press',
            'exerciseName': 'Bench Press',
            'targetSets': 4,
            'targetReps': 7,
            'targetLoadKg': 52.5,
            'restSeconds': 90,
          },
        ],
      },
      ('POST' || 'PUT', _) => {'localStart': '2026-12-20T09:05:00'},
      _ => null,
    };
    return ResponseBody.fromString(
      response == null ? '' : jsonEncode(response),
      response == null ? 204 : 200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
