import '../../workouts/domain/training_programs.dart';
import 'plan_models.dart';

abstract interface class PlanRepository {
  Future<List<ScheduledSession>> sessions(DateTime from, DateTime to);
  Future<List<PlanProgramChoice>> programs();
  Future<TrainingProgram> version(String id);
  Future<void> create(
    DateTime localStart,
    String versionId,
    int reminderMinutes,
  );
  Future<void> move(
    String id,
    DateTime localStart,
    String versionId,
    int reminderMinutes,
  );
  Future<void> cancel(String id);
  Future<bool> registerReminders();
}
