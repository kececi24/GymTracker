class ScheduledSession {
  const ScheduledSession({
    required this.id,
    required this.localStart,
    this.programVersionId,
    this.reminderLeadMinutes,
    this.cancelledAtUtc,
    this.completedWorkoutId,
  });

  final String id;
  final DateTime localStart;
  final String? programVersionId;
  final int? reminderLeadMinutes;
  final DateTime? cancelledAtUtc;
  final String? completedWorkoutId;

  bool get isCancelled => cancelledAtUtc != null;
  bool get isCompleted => completedWorkoutId != null;
}

class PlanProgramChoice {
  const PlanProgramChoice({required this.versionId, required this.name});

  final String versionId;
  final String name;
}

const planReminderOptions = [0, 15, 30, 60];

class PlanPreferences {
  const PlanPreferences({
    this.timezone = 'UTC',
    this.remindersEnabled = true,
    this.reminderLeadMinutes,
  });

  final String timezone;
  final bool remindersEnabled;
  final int? reminderLeadMinutes;

  int get defaultReminderLeadMinutes {
    if (!remindersEnabled) return 0;
    final lead = reminderLeadMinutes;
    return lead != null && planReminderOptions.contains(lead) ? lead : 30;
  }
}

class ScheduleInput {
  const ScheduleInput({
    required this.localStart,
    required this.versionId,
    required this.reminderMinutes,
  });

  final DateTime localStart;
  final String versionId;
  final int reminderMinutes;
}
