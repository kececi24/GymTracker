import '../domain/plan_models.dart';

ScheduledSession scheduledSessionFromJson(Map<String, dynamic> json) {
  final cancelledAtUtc = json['cancelledAtUtc'] as String?;
  return ScheduledSession(
    id: json['id'] as String,
    localStart: DateTime.parse(json['localStart'] as String),
    programVersionId: json['programVersionId'] as String?,
    reminderLeadMinutes: json['reminderLeadMinutes'] as int?,
    cancelledAtUtc: cancelledAtUtc == null
        ? null
        : DateTime.parse(cancelledAtUtc),
    completedWorkoutId: json['completedWorkoutId'] as String?,
  );
}

PlanProgramChoice planProgramChoiceFromJson(Map<String, dynamic> json) =>
    PlanProgramChoice(
      versionId: json['currentVersionId'] as String,
      name: json['name'] as String,
    );

PlanPreferences planPreferencesFromProfile(Map<String, dynamic> json) =>
    PlanPreferences(
      timezone: json['displayTimezone'] as String? ?? 'UTC',
      remindersEnabled: json['workoutRemindersEnabled'] as bool? ?? true,
      reminderLeadMinutes: (json['defaultReminderLeadMinutes'] as num?)
          ?.round(),
    );
