import 'progress_models.dart';

class HomeSummaryData {
  const HomeSummaryData({
    required this.bodyMap,
    required this.todaySession,
    required this.weeklySummary,
    required this.consistency,
    required this.pendingInvitations,
    this.dailyMotivation =
        'Small progress, repeated daily, becomes extraordinary strength.',
    this.badges = const [],
  });

  final BodyMapData bodyMap;
  final HomeTodaySession? todaySession;
  final HomeWeeklySummary weeklySummary;
  final HomeConsistency consistency;
  final List<HomePendingInvitation> pendingInvitations;
  final String dailyMotivation;
  final List<AchievementBadge> badges;
}

class HomePlannedExercise {
  const HomePlannedExercise({
    required this.exerciseId,
    required this.exerciseName,
    required this.targetSets,
    required this.targetReps,
    this.targetLoadKg,
  });

  final String exerciseId;
  final String exerciseName;
  final int targetSets;
  final int targetReps;
  final double? targetLoadKg;
}

class HomeTodaySession {
  const HomeTodaySession({
    required this.source,
    required this.programName,
    required this.exercises,
    this.sessionId,
    this.programId,
    this.programVersionId,
    this.localStart,
    this.completedWorkoutId,
    this.completedSets = 0,
    this.completedVolumeKg = 0,
  });

  /// 'scheduled' | 'completed' | 'recent_program'
  final String source;
  final String? sessionId;
  final String? programId;
  final String? programVersionId;
  final String programName;
  final String? localStart;
  final String? completedWorkoutId;
  final int completedSets;
  final double completedVolumeKg;
  final List<HomePlannedExercise> exercises;

  bool get isScheduled => source == 'scheduled';
  bool get isCompleted => source == 'completed';
  bool get isRecentProgram => source == 'recent_program';
}

class HomeDailyActivity {
  const HomeDailyActivity({
    required this.label,
    required this.sets,
    required this.reps,
    required this.sessions,
    required this.isToday,
  });

  final String label;
  final int sets;
  final int reps;
  final int sessions;
  final bool isToday;
}

class HomeWeeklyTrendPoint {
  const HomeWeeklyTrendPoint({
    required this.startDate,
    required this.volumeKg,
    required this.bodyweightReps,
    required this.sessions,
    required this.sets,
  });

  final DateTime startDate;
  final double volumeKg;
  final int bodyweightReps;
  final int sessions;
  final int sets;
}

class HomeWeeklySummary {
  const HomeWeeklySummary({
    required this.sessions,
    required this.previousSessions,
    required this.totalSets,
    required this.previousTotalSets,
    required this.totalReps,
    required this.previousTotalReps,
    required this.volumeKg,
    required this.previousVolumeKg,
    required this.bodyweightReps,
    required this.previousBodyweightReps,
    required this.dailyActivity,
    required this.weeklyVolumeTrend,
    this.weeklyBodyweightTrend = const [],
    this.weeklyTrend = const [],
  });

  final int sessions;
  final int previousSessions;
  final int totalSets;
  final int previousTotalSets;
  final int totalReps;
  final int previousTotalReps;
  final double volumeKg;
  final double previousVolumeKg;
  final int bodyweightReps;
  final int previousBodyweightReps;
  final List<HomeDailyActivity> dailyActivity;
  final List<double> weeklyVolumeTrend;
  final List<int> weeklyBodyweightTrend;
  final List<HomeWeeklyTrendPoint> weeklyTrend;
}

class HomeConsistency {
  const HomeConsistency({
    required this.currentStreakDays,
    required this.bestStreakDays,
    required this.sessionsLast30Days,
    required this.sessionsThisWeek,
    required this.sessionsLastWeek,
    required this.last30Days,
    this.daysSinceStart,
  });

  final int currentStreakDays;
  final int bestStreakDays;
  final int sessionsLast30Days;
  final int sessionsThisWeek;
  final int sessionsLastWeek;
  final List<bool> last30Days;
  final int? daysSinceStart;
}

class HomePendingInvitation {
  const HomePendingInvitation({
    required this.invitationId,
    required this.sessionId,
    required this.ownerUid,
    required this.ownerDisplayName,
    required this.startAtUtc,
    required this.displayTimezone,
    this.programName,
  });

  final String invitationId;
  final String sessionId;
  final String ownerUid;
  final String ownerDisplayName;
  final String? programName;
  final DateTime startAtUtc;
  final String displayTimezone;
}
