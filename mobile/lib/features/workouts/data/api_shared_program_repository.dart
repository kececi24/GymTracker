import 'package:dio/dio.dart';

import '../../../core/storage/local_workout_repository.dart';
import '../domain/shared_programs.dart';
import 'workout_repository.dart';

class ApiSharedProgramRepository implements SharedProgramRepository {
  ApiSharedProgramRepository(
    this._workouts, {
    String Function()? newIdempotencyKey,
  }) : _newIdempotencyKey =
           newIdempotencyKey ?? LocalWorkoutRepository.newOperationId;

  final WorkoutRepository _workouts;
  final String Function() _newIdempotencyKey;

  /// Keys of imports without a confirmed result, by account and source plan.
  final Map<(String, String), String> _pendingImportKeys = {};

  @override
  Future<SharedProgramPage> browse({String? afterId}) => _guard(() async {
    final response = await _workouts.client.get<Map<String, dynamic>>(
      '/api/shared-programs',
      queryParameters: {'afterId': ?afterId},
      options: await _workouts.authOptions(),
    );
    final data = response.data!;
    return SharedProgramPage(
      items: [
        for (final item in (data['items'] as List).cast<Map<String, dynamic>>())
          SharedProgramSummary(
            id: item['id'] as String,
            title: item['title'] as String,
          ),
      ],
      nextCursor: data['nextCursor'] as String?,
    );
  });

  @override
  Future<SharedProgram> publishedProgram(String programId) => _guard(() async {
    final response = await _workouts.client.get<Map<String, dynamic>>(
      '/api/shared-programs/${Uri.encodeComponent(programId)}',
      options: await _workouts.authOptions(),
    );
    final data = response.data!;
    return SharedProgram(
      id: data['id'] as String,
      title: data['title'] as String,
      exercises: _exercises(data),
    );
  });

  @override
  Future<SharedProgram> ownedProgram(String programId) => _guard(() async {
    final detail = await _workouts.program(programId);
    final version = detail['currentVersion'] as Map<String, dynamic>;
    return SharedProgram(
      id: programId,
      title: version['name'] as String,
      exercises: _exercises(version),
    );
  });

  @override
  Future<void> setPublished(String programId, {required bool published}) =>
      _guard(() async {
        await _workouts.client.put<void>(
          '/api/programs/${Uri.encodeComponent(programId)}/publication',
          data: {'published': published},
          options: await _workouts.authOptions(),
        );
      });

  @override
  Future<String> importProgram(String programId) => _guard(() async {
    final import = (_workouts.uid, programId);
    final key = _pendingImportKeys.putIfAbsent(import, _newIdempotencyKey);
    final auth = await _workouts.authOptions();
    final response = await _workouts.client.post<Map<String, dynamic>>(
      '/api/shared-programs/${Uri.encodeComponent(programId)}/imports',
      options: auth.copyWith(
        headers: {...?auth.headers, 'Idempotency-Key': key},
      ),
    );
    final importedId = response.data!['programId'] as String;
    _pendingImportKeys.remove(import);
    return importedId;
  });

  static List<SharedProgramExercise> _exercises(Map<String, dynamic> json) => [
    for (final item in (json['exercises'] as List).cast<Map<String, dynamic>>())
      SharedProgramExercise(
        exerciseId: item['exerciseId'] as String,
        name: item['exerciseName'] as String? ?? item['exerciseId'] as String,
        targetSets: item['targetSets'] as int,
        targetReps: item['targetReps'] as int,
        targetLoadKg: (item['targetLoadKg'] as num?)?.toDouble(),
        restSeconds: item['restSeconds'] as int?,
      ),
  ];

  static Future<T> _guard<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (error) {
      final response = error.response;
      final status = response?.statusCode;
      if (status == 404) throw const SharedProgramUnavailable();
      final data = response?.data;
      final message = data is Map ? data['error'] : null;
      if (status != null &&
          status >= 400 &&
          status < 500 &&
          message is String &&
          message.isNotEmpty) {
        throw SharedProgramRejected(message);
      }
      rethrow;
    }
  }
}
