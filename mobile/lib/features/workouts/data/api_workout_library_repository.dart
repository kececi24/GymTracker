import 'dart:ui' show Color;

import 'package:dio/dio.dart';

import '../domain/training_programs.dart';
import '../domain/workout_library_repository.dart';
import 'training_program_mapper.dart';
import 'workout_repository.dart';

class ApiWorkoutLibraryRepository implements WorkoutLibraryRepository {
  const ApiWorkoutLibraryRepository(this._repository);

  final WorkoutRepository _repository;

  static const _accents = [
    Color(0xFFFF3D00),
    Color(0xFF00B8D4),
    Color(0xFFA855F7),
    Color(0xFF22C55E),
  ];

  @override
  Future<WorkoutLibraryData> load() async {
    final templates = await _repository.templates();
    final catalogue = await _repository.exercises();
    final programs = await _repository.programs();
    final workouts = await history();
    final owned = <TrainingProgram>[];
    for (final summary in programs) {
      final detail = await _repository.program(summary['id'] as String);
      owned.add(
        ownedTrainingProgramFromApi(
          detail,
          accent: _accents[(templates.length + owned.length) % _accents.length],
        ),
      );
    }
    return WorkoutLibraryData(
      programs: [
        for (final (index, template) in templates.indexed)
          trainingProgramFromApi(
            template,
            accent: _accents[index % _accents.length],
          ),
        ...owned,
      ],
      catalogue: catalogue,
      history: workouts,
    );
  }

  @override
  Future<List<Map<String, dynamic>>> history() => _repository.workouts();

  @override
  Future<TrainingProgram?> saveProgram(
    ProgramSaveRequest request, {
    String? id,
  }) async {
    try {
      final detail = await _repository.saveProgram({
        'name': request.name,
        'description': request.description,
        'exercises': [
          for (final item in request.exercises)
            Map<String, Object?>.of(item)..remove('exerciseName'),
        ],
        if (id == null && request.templateId != null)
          'templateId': request.templateId,
        if (id == null && request.clientProgramId != null)
          'clientProgramId': request.clientProgramId,
        if (id == null && request.coachConversationId != null)
          'coachConversationId': request.coachConversationId,
      }, id: id);
      if (detail['currentVersion'] is! Map ||
          detail['currentVersionId'] is! String) {
        return null;
      }
      // A successful save can still be followed by a library reload when the
      // server's response cannot be shown immediately.
      try {
        return ownedTrainingProgramFromApi(detail);
      } on TypeError {
        return null;
      }
    } on DioException catch (error) {
      final data = error.response?.data;
      final detail = data is Map ? data['error'] : null;
      if (detail is String && detail.isNotEmpty) {
        throw ProgramSaveFailure(detail);
      }
      rethrow;
    }
  }

  @override
  TrainingProgram programFromProposal(
    Map<String, dynamic> proposal,
    List<Map<String, dynamic>> catalogue,
  ) {
    final names = {for (final item in catalogue) item['id']: item['name']};
    return trainingProgramFromApi({
      ...proposal,
      'exercises': [
        for (final item
            in (proposal['exercises'] as List).cast<Map<String, dynamic>>())
          {
            ...item,
            'exerciseName': names[item['exerciseId']] ?? item['exerciseName'],
          },
      ],
    });
  }
}
