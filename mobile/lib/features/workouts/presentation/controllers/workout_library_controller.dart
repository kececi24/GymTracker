import '../../domain/training_programs.dart';
import '../../domain/workout_library_repository.dart';

class WorkoutLibraryController {
  WorkoutLibraryController(this._repository);

  final WorkoutLibraryRepository _repository;
  List<TrainingProgram> programs = [];
  List<Map<String, dynamic>> history = [];
  List<Map<String, dynamic>> catalogue = [];
  bool loading = true;

  Future<void> load() async {
    try {
      final data = await _repository.load();
      programs = data.programs;
      history = data.history;
      catalogue = data.catalogue;
    } finally {
      loading = false;
    }
  }

  void addExercise(Map<String, dynamic> exercise) {
    catalogue = [...catalogue, exercise];
  }

  Future<void> refreshHistory() async {
    history = await _repository.history();
  }

  Future<TrainingProgram?> saveProgram(
    ProgramSaveRequest request, {
    String? id,
  }) => _repository.saveProgram(request, id: id);

  void showSavedProgram(TrainingProgram program) {
    programs = [
      program,
      ...programs.where((previous) => previous.id != program.id),
    ];
  }

  TrainingProgram reviewProposal(Map<String, dynamic> proposal) =>
      _repository.programFromProposal(proposal, catalogue);
}
