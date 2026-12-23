import '../../workouts/domain/training_programs.dart';
import 'plan_models.dart';

abstract interface class PlanRepository {
  Future<PlanCalendar> calendar(DateTime fromDate, DateTime toDate);
  Future<List<PlanProgramChoice>> programs();
  Future<TrainingProgram> version(String id);
  Future<DateTime> create(
    DateTime localStart,
    String versionId,
    int reminderMinutes,
  );
  Future<DateTime> move(
    String id,
    DateTime localStart,
    String versionId,
    int reminderMinutes,
  );
  Future<void> cancel(String id);
  Future<bool> registerReminders();
}
