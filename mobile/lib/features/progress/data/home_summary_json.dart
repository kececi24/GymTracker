import '../domain/home_summary_models.dart';
import 'progress_json.dart';

HomeSummaryData parseHomeSummaryData(Map<String, dynamic> json) =>
    HomeSummaryData(
      bodyMap: parseBodyMapData(json['bodyMap'] as Map<String, dynamic>),
      todaySession: json['todaySession'] == null
          ? null
          : parseHomeTodaySession(json['todaySession'] as Map<String, dynamic>),
      weeklySummary: parseHomeWeeklySummary(
        json['weeklySummary'] as Map<String, dynamic>,
      ),
      consistency: parseHomeConsistency(
        json['consistency'] as Map<String, dynamic>,
      ),
      pendingInvitations: (json['pendingInvitations'] as List? ?? const [])
          .map(
            (item) => parseHomePendingInvitation(item as Map<String, dynamic>),
          )
          .toList(),
      dailyMotivation:
          json['dailyMotivation'] as String? ??
          'Small progress, repeated daily, becomes extraordinary strength.',
      badges: (json['badges'] as List? ?? const [])
          .map((item) => parseAchievementBadge(item))
          .toList(),
    );

HomePlannedExercise parseHomePlannedExercise(Map<String, dynamic> json) =>
    HomePlannedExercise(
      exerciseId: json['exerciseId'] as String,
      exerciseName: json['exerciseName'] as String,
      targetSets: json['targetSets'] as int,
      targetReps: json['targetReps'] as int,
      targetLoadKg: (json['targetLoadKg'] as num?)?.toDouble(),
    );

HomeTodaySession parseHomeTodaySession(Map<String, dynamic> json) =>
    HomeTodaySession(
      source: json['source'] as String,
      sessionId: json['sessionId'] as String?,
      programId: json['programId'] as String?,
      programVersionId: json['programVersionId'] as String?,
      programName: json['programName'] as String,
      localStart: json['localStart'] as String?,
      completedWorkoutId: json['completedWorkoutId'] as String?,
      completedSets: (json['completedSets'] as num?)?.toInt() ?? 0,
      completedVolumeKg: (json['completedVolumeKg'] as num?)?.toDouble() ?? 0,
      exercises: (json['exercises'] as List? ?? const [])
          .map((item) => parseHomePlannedExercise(item as Map<String, dynamic>))
          .toList(),
    );

HomeDailyActivity parseHomeDailyActivity(Map<String, dynamic> json) =>
    HomeDailyActivity(
      label: json['label'] as String,
      sets: json['sets'] as int,
      reps: json['reps'] as int,
      sessions: json['sessions'] as int,
      isToday: json['isToday'] as bool,
    );

HomeWeeklyTrendPoint parseHomeWeeklyTrendPoint(Map<String, dynamic> json) =>
    HomeWeeklyTrendPoint(
      startDate: DateTime.parse(json['startDate'] as String),
      volumeKg: (json['volumeKg'] as num).toDouble(),
      bodyweightReps: (json['bodyweightReps'] as num).toInt(),
      sessions: (json['sessions'] as num).toInt(),
      sets: (json['sets'] as num).toInt(),
    );

HomeWeeklySummary parseHomeWeeklySummary(Map<String, dynamic> json) =>
    HomeWeeklySummary(
      sessions: json['sessions'] as int,
      previousSessions: json['previousSessions'] as int,
      totalSets: json['totalSets'] as int,
      previousTotalSets: json['previousTotalSets'] as int,
      totalReps: json['totalReps'] as int,
      previousTotalReps: json['previousTotalReps'] as int,
      volumeKg: (json['volumeKg'] as num).toDouble(),
      previousVolumeKg: (json['previousVolumeKg'] as num).toDouble(),
      bodyweightReps: json['bodyweightReps'] as int,
      previousBodyweightReps: json['previousBodyweightReps'] as int,
      dailyActivity: (json['dailyActivity'] as List)
          .map((x) => parseHomeDailyActivity(x as Map<String, dynamic>))
          .toList(),
      weeklyVolumeTrend: (json['weeklyVolumeTrend'] as List)
          .map((x) => (x as num).toDouble())
          .toList(),
      weeklyBodyweightTrend:
          (json['weeklyBodyweightTrend'] as List? ?? const [])
              .map((x) => (x as num).toInt())
              .toList(),
      weeklyTrend: (json['weeklyTrend'] as List? ?? const [])
          .map((x) => parseHomeWeeklyTrendPoint(x as Map<String, dynamic>))
          .toList(),
    );

HomeConsistency parseHomeConsistency(Map<String, dynamic> json) =>
    HomeConsistency(
      currentStreakDays: json['currentStreakDays'] as int,
      bestStreakDays: json['bestStreakDays'] as int,
      sessionsLast30Days: json['sessionsLast30Days'] as int,
      sessionsThisWeek: json['sessionsThisWeek'] as int,
      sessionsLastWeek: json['sessionsLastWeek'] as int,
      last30Days: (json['last30Days'] as List).cast<bool>(),
      daysSinceStart: json['daysSinceStart'] as int?,
    );

HomePendingInvitation parseHomePendingInvitation(Map<String, dynamic> json) =>
    HomePendingInvitation(
      invitationId: json['invitationId'] as String,
      sessionId: json['sessionId'] as String,
      ownerUid: json['ownerUid'] as String,
      ownerDisplayName: json['ownerDisplayName'] as String,
      programName: json['programName'] as String?,
      startAtUtc: DateTime.parse(json['startAtUtc'] as String),
      displayTimezone: json['displayTimezone'] as String,
    );
