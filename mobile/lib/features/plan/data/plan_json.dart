import '../domain/plan_models.dart';

ScheduledSession scheduledSessionFromJson(Map<String, dynamic> json) {
  final cancelledAtUtc = json['cancelledAtUtc'] as String?;
  return ScheduledSession(
    id: json['id'] as String,
    localStart: parsePlanLocalTime(json['localStart'] as String),
    programVersionId: json['programVersionId'] as String?,
    reminderLeadMinutes: json['reminderLeadMinutes'] as int?,
    cancelledAtUtc: cancelledAtUtc == null
        ? null
        : DateTime.parse(cancelledAtUtc),
    completedWorkoutId: json['completedWorkoutId'] as String?,
  );
}

// Treat these timezone-free calendar fields as civil values even when the
// device's own timezone has a different daylight-saving transition.
DateTime parsePlanLocalTime(String value) =>
    DateTime.parse(value.endsWith('Z') ? value : '${value}Z');

PlanCalendar planCalendarFromJson(Map<String, dynamic> json) => PlanCalendar(
  timezone: json['displayTimezone'] as String,
  sessions: (json['sessions'] as List)
      .cast<Map<String, dynamic>>()
      .map(scheduledSessionFromJson)
      .toList(),
  workouts: [
    for (final item in (json['workouts'] as List).cast<Map<String, dynamic>>())
      PlanWorkout(
        id: item['id'] as String,
        localPerformedAt: parsePlanLocalTime(
          item['localPerformedAt'] as String,
        ),
        programVersionId: item['programVersionId'] as String?,
      ),
  ],
);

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
