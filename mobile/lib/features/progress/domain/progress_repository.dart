import 'home_summary_models.dart';
import 'progress_models.dart';

abstract interface class ProgressRepository {
  Future<ProgressData> load({int weeks = 8});
  Future<List<MuscleCount>> currentWeekMuscles();
  Future<BodyMapData> currentWeekBodyMap();
  Future<HomeSummaryData> homeSummary();
  Future<void> respondToInvitation(String invitationId, String decision);
}
