import 'training_programs.dart';

class WorkoutLibraryData {
  const WorkoutLibraryData({
    required this.programs,
    required this.catalogue,
    required this.history,
  });

  final List<TrainingProgram> programs;
  final List<Map<String, dynamic>> catalogue;
  final List<Map<String, dynamic>> history;
}

class ProgramSaveRequest {
  const ProgramSaveRequest({
    required this.name,
    required this.description,
    required this.exercises,
    this.templateId,
    this.clientProgramId,
    this.coachConversationId,
  });

  final String name;
  final String description;
  final List<Map<String, Object?>> exercises;

  /// The library template this new program is copied from, if any.
  final String? templateId;
  final String? clientProgramId;
  final String? coachConversationId;
}

class ProgramSaveFailure implements Exception {
  const ProgramSaveFailure(this.message);

  final String message;
}

abstract interface class WorkoutLibraryRepository {
  Future<WorkoutLibraryData> load();
  Future<List<Map<String, dynamic>>> history();
  Future<TrainingProgram?> saveProgram(
    ProgramSaveRequest request, {
    String? id,
  });
  TrainingProgram programFromProposal(
    Map<String, dynamic> proposal,
    List<Map<String, dynamic>> catalogue,
  );
}
