import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:gymtracker/core/storage/local_workout_repository.dart';
import 'package:gymtracker/features/profile/data/community_safety_repository.dart';
import 'package:gymtracker/features/workouts/data/workout_repository.dart';

const _exerciseNames = {
  'barbell-bench-press': 'Bench Press',
  'push-up': 'Push-up',
  'alice-press': 'Alice Press',
};

class ServerProgram {
  ServerProgram({
    required this.id,
    required this.owner,
    required this.name,
    this.description,
    required this.exercises,
  });

  final String id;
  final String owner;
  String name;
  String? description;
  List<Map<String, dynamic>> exercises;
  int version = 1;

  /// The pinned public title and exercises.
  ({String title, List<Map<String, dynamic>> exercises})? public;

  String get versionId => '$id-v$version';
}

/// In-memory stand-in for the program, publication, and import endpoints in
/// `docs/API_Reference.md`. Bearer tokens are account UIDs.
class PublicPlanServer implements HttpClientAdapter {
  final Map<String, ServerProgram> programs = {};
  final Map<(String, String), ({String source, String copy})> _imports = {};
  final List<RequestOptions> requests = [];
  final List<Object?> bodies = [];
  int pageSize = 20;

  /// Accounts that accepted the community terms.
  final Set<String> acceptedTerms = {'alice'};

  /// Runs before a request is handled. Returning a body replaces the response;
  /// throwing drops the request before it reaches the server.
  ResponseBody? Function(RequestOptions request)? before;

  /// When true for a request, it is applied but its response is lost.
  bool Function(RequestOptions request)? loseResponse;

  Iterable<RequestOptions> sent(String method, String pathPart) =>
      requests.where((r) => r.method == method && r.path.contains(pathPart));

  List<ServerProgram> ownedBy(String uid) => [
    for (final program in programs.values)
      if (program.owner == uid) program,
  ];

  void add(ServerProgram program) => programs[program.id] = program;

  static DioException offline(RequestOptions request) => DioException(
    requestOptions: request,
    type: DioExceptionType.connectionError,
  );

  static ResponseBody json(int status, Object? body) => ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  static ResponseBody error(int status, String message) =>
      json(status, {'error': message});

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    bodies.add(options.data);
    final replaced = before?.call(options);
    if (replaced != null) return replaced;
    final response = _handle(options);
    if (loseResponse?.call(options) ?? false) throw offline(options);
    return response;
  }

  ResponseBody _handle(RequestOptions request) {
    final uid = (request.headers['Authorization'] as String).split(' ').last;
    final path = request.uri.pathSegments.skip(1).toList();
    switch ((request.method, path)) {
      case ('GET', ['program-templates'] || ['workouts']):
        return json(200, []);
      case ('GET', ['exercises']):
        return json(200, [
          for (final MapEntry(:key, :value) in _exerciseNames.entries)
            if (key != 'alice-press' || uid == 'alice')
              {
                'id': key,
                'name': value,
                'primaryMuscleGroup': 'Chest',
                'category': 'Resistance',
                'isCustom': key == 'alice-press',
              },
        ]);
      case ('GET', ['programs']):
        return json(200, [
          for (final program in ownedBy(uid)) {'id': program.id},
        ]);
      case ('GET', ['programs', final id]):
        final program = programs[id];
        if (program == null || program.owner != uid) {
          return error(404, 'Program not found.');
        }
        return json(200, _detail(program));
      case ('PUT', ['programs', final id]):
        final program = programs[id]!;
        final body = request.data as Map;
        program
          ..name = body['name'] as String
          ..description = body['description'] as String?
          ..exercises = [
            for (final item in body['exercises'] as List)
              Map<String, dynamic>.from(item as Map),
          ]
          ..version += 1;
        return json(200, _detail(program));
      case ('PUT', ['programs', final id, 'publication']):
        return _publish(uid, programs[id], request.data as Map);
      case ('GET', ['shared-programs']):
        final public =
            programs.values.where((program) => program.public != null).toList()
              ..sort((a, b) => a.id.compareTo(b.id));
        final after = request.queryParameters['afterId'] as String?;
        final rest = public
            .where((p) => after == null || p.id.compareTo(after) > 0)
            .toList();
        final page = rest.take(pageSize).toList();
        return json(200, {
          'items': [
            for (final program in page)
              {'id': program.id, 'title': program.public!.title},
          ],
          'nextCursor': rest.length > pageSize ? page.last.id : null,
        });
      case ('GET', ['shared-programs', final id]):
        final public = programs[id]?.public;
        if (public == null) return error(404, 'Published program not found.');
        return json(200, {
          'id': id,
          'title': public.title,
          'exercises': _snapshot(public.exercises),
        });
      case ('POST', ['shared-programs', final id, 'imports']):
        return _import(uid, id, request.headers['Idempotency-Key'] as String);
    }
    throw StateError('Unexpected request: ${request.method} ${request.path}');
  }

  ResponseBody _publish(String uid, ServerProgram? program, Map body) {
    if (program == null) return error(404, 'Program not found.');
    if (program.owner != uid) return error(403, 'Forbidden.');
    if (body['published'] == true) {
      if (program.exercises.any((e) => e['exerciseId'] == 'alice-press')) {
        return error(
          400,
          'Programs containing owner-scoped custom exercises cannot be '
          'published publicly.',
        );
      }
      if (!acceptedTerms.contains(uid)) {
        return error(428, 'Accept the current community terms.');
      }
      if (body['versionId'] != program.versionId) {
        return error(409, 'This program changed after you previewed it.');
      }
      program.public = (title: program.name, exercises: program.exercises);
    } else {
      program.public = null;
    }
    return json(200, {
      'programId': program.id,
      'published': program.public != null,
    });
  }

  ResponseBody _import(String uid, String source, String key) {
    final previous = _imports[(uid, key)];
    if (previous != null) {
      if (previous.source != source) {
        return error(409, 'This Idempotency-Key was already used.');
      }
      return json(200, {'programId': previous.copy, 'replayed': true});
    }
    final public = programs[source]?.public;
    if (public == null) return error(404, 'Published program not found.');
    final copy = 'copy-${_imports.length + 1}';
    add(
      ServerProgram(
        id: copy,
        owner: uid,
        name: public.title,
        exercises: [for (final item in public.exercises) Map.of(item)],
      ),
    );
    _imports[(uid, key)] = (source: source, copy: copy);
    return json(201, {'programId': copy, 'replayed': false});
  }

  Map<String, dynamic> _detail(ServerProgram program) => {
    'id': program.id,
    'ownerUid': program.owner,
    'name': program.name,
    'description': program.description,
    'currentVersionId': program.versionId,
    'createdAtUtc': '2026-12-20T10:00:00Z',
    'currentVersion': {
      'versionId': program.versionId,
      'programId': program.id,
      'name': program.name,
      'description': program.description,
      'exercises': _snapshot(program.exercises),
    },
    'versions': <Object>[],
  };

  static List<Map<String, dynamic>> _snapshot(
    List<Map<String, dynamic>> exercises,
  ) => [
    for (final (index, item) in exercises.indexed)
      {
        'exerciseId': item['exerciseId'],
        'exerciseName': _exerciseNames[item['exerciseId']],
        'displayOrder': index + 1,
        'targetSets': item['targetSets'],
        'targetReps': item['targetReps'],
        'targetLoadKg': item['targetLoadKg'],
        'restSeconds': item['restSeconds'],
      },
  ];

  @override
  void close({bool force = false}) {}
}

/// Community terms as [PublicPlanServer] enforces them.
class PublicPlanTerms extends CommunitySafetyRepository {
  PublicPlanTerms(this.server) : super(Dio());

  final PublicPlanServer server;

  @override
  Future<({String version, bool accepted})> terms(String uid) async =>
      (version: 'v1', accepted: server.acceptedTerms.contains(uid));

  @override
  Future<void> accept(String uid, String version) async =>
      server.acceptedTerms.add(uid);
}

/// A signed-in account that talks to a [PublicPlanServer].
class PublicPlanAccount extends WorkoutRepository {
  PublicPlanAccount(
    PublicPlanServer server,
    String uid,
    LocalWorkoutRepository local,
  ) : super(
        Dio(BaseOptions(baseUrl: 'http://test.local'))
          ..httpClientAdapter = server,
        local,
        getUid: () => uid,
        getAuthToken: ({bool forceRefresh = false}) async => uid,
      );

  @override
  Future<List<LocalWorkoutDraft>> drafts() async => [];
  @override
  Future<List<QueuedWorkoutOperation>> pending() async => [];
  @override
  Future<void> sync({bool manual = false}) async {}
}
