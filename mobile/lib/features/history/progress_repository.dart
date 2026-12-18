import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../workouts/training_programs.dart';

final progressRepositoryProvider = Provider<ProgressRepository>(
  (ref) => ProgressRepository(ref.watch(apiClientProvider)),
);

class ProgressRepository {
  const ProgressRepository(this.client);
  final Dio client;

  Future<Options> _auth() async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) throw StateError('Sign in to view progress.');
    return Options(headers: {'Authorization': 'Bearer $token'});
  }

  Future<ProgressData> load({int weeks = 8}) async {
    final response = await client.get<Map<String, dynamic>>(
      '/api/progress',
      queryParameters: {'weeks': weeks},
      options: await _auth(),
    );
    return ProgressData.fromJson(response.data!);
  }

  Future<List<MuscleCount>> currentWeekMuscles() async {
    final response = await client.get<List<dynamic>>(
      '/api/progress/muscles/current-week',
      options: await _auth(),
    );
    return response.data!.map(MuscleCount.fromJson).toList();
  }

  Future<BodyMapData> currentWeekBodyMap() async {
    final response = await client.get<Map<String, dynamic>>(
      '/api/progress/body-map/current-week',
      options: await _auth(),
    );
    return BodyMapData.fromJson(response.data!);
  }

  Future<HomeSummaryData> homeSummary() async {
    final response = await client.get<Map<String, dynamic>>(
      '/api/progress/home-summary',
      options: await _auth(),
    );
    return HomeSummaryData.fromJson(response.data!);
  }

  /// Requests a read-only explanation of the caller's computed progress.
  /// The response is never persisted as a workout or metric.
  Future<String> insight({CancelToken? cancelToken}) async {
    final response = await client.post<Map<String, dynamic>>(
      '/api/ai/progress-insight',
      options: await _auth(),
      cancelToken: cancelToken,
    );
    final body = response.data;
    if (body == null || body['persisted'] == true) {
      throw StateError('The AI progress insight cannot be persisted.');
    }
    final proposal = body['proposal'];
    if (proposal is! Map) {
      throw StateError(
        'The AI progress insight response is missing its proposal.',
      );
    }
    final explanation = proposal['explanation'];
    if (explanation is! String || explanation.trim().isEmpty) {
      throw StateError('The AI progress insight response is empty.');
    }
    return explanation.trim();
  }

  Future<void> respondToInvitation(String invitationId, String decision) async {
    await client.put<void>(
      '/api/joint-workout-invitations/${Uri.encodeComponent(invitationId)}/response',
      data: {'decision': decision},
      options: await _auth(),
    );
  }

  Future<List<Map<String, dynamic>>> loadPhotos() async {
    final response = await client.get<List<dynamic>>(
      '/api/progress/photos',
      options: await _auth(),
    );
    return response.data!.cast<Map<String, dynamic>>();
  }

  Future<void> savePhoto(
    String pose,
    int slot,
    Map<String, dynamic> photo,
  ) async {
    await client.put<void>(
      '/api/progress/photos/${Uri.encodeComponent(pose)}/$slot',
      data: photo,
      options: await _auth(),
    );
  }
}

class ProgressData {
  const ProgressData({
    required this.weeks,
    required this.muscles,
    required this.metrics,
    required this.history,
    this.currentWeightKg,
    this.weightPoints = const [],
    this.previousMuscles = const [],
  });
  final List<ProgressWeek> weeks;
  final List<MuscleCount> muscles;
  final List<ExerciseMetric> metrics;
  final List<WorkoutHistory> history;
  final double? currentWeightKg;
  final List<WeightPoint> weightPoints;
  final List<MuscleCount> previousMuscles;

  factory ProgressData.fromJson(Map<String, dynamic> json) => ProgressData(
    weeks: (json['weeks'] as List)
        .map((x) => ProgressWeek.fromJson(x))
        .toList(),
    muscles: (json['muscles'] as List)
        .map((x) => MuscleCount.fromJson(x))
        .toList(),
    metrics: (json['metrics'] as List)
        .map((x) => ExerciseMetric.fromJson(x))
        .toList(),
    history: (json['history'] as List)
        .map((x) => WorkoutHistory.fromJson(x))
        .toList(),
    currentWeightKg: (json['currentWeightKg'] as num?)?.toDouble(),
    weightPoints: (json['weightPoints'] as List? ?? const [])
        .map((x) => WeightPoint.fromJson(x))
        .toList(),
    previousMuscles: (json['previousMuscles'] as List? ?? const [])
        .map((x) => MuscleCount.fromJson(x))
        .toList(),
  );
}

class WeightPoint {
  const WeightPoint(this.date, this.weightKg);

  final DateTime date;
  final double weightKg;

  factory WeightPoint.fromJson(dynamic value) {
    final json = value as Map<String, dynamic>;
    return WeightPoint(
      DateTime.parse(json['date'] as String),
      (json['weightKg'] as num).toDouble(),
    );
  }
}

class ProgressWeek {
  const ProgressWeek(
    this.sessions,
    this.volumeKg, {
    this.startDate,
    this.bodyweightRepetitions,
  });

  final DateTime? startDate;
  final int? sessions;
  final double? volumeKg;
  final int? bodyweightRepetitions;

  factory ProgressWeek.fromJson(dynamic value) {
    final json = value as Map<String, dynamic>;
    return ProgressWeek(
      (json['sessions'] as num?)?.toInt(),
      (json['volumeKg'] as num?)?.toDouble(),
      startDate: json['startDate'] == null
          ? null
          : DateTime.parse(json['startDate'] as String),
      bodyweightRepetitions: (json['bodyweightRepetitions'] as num?)?.toInt(),
    );
  }
}

class MuscleCount {
  const MuscleCount(this.label, this.sets, {this.targetId});
  final String? targetId;
  final String label;
  final int sets;
  factory MuscleCount.fromJson(dynamic value) {
    final json = value as Map<String, dynamic>;
    return MuscleCount(
      json['label'] as String,
      json['sets'] as int,
      targetId: json['targetId'] as String?,
    );
  }
}

class BodyMapData {
  const BodyMapData({
    required this.hasWorkoutHistory,
    required this.groups,
    this.previousWeekGroups = const [],
  });
  final bool hasWorkoutHistory;
  final List<BodyMapGroup> groups;
  final List<BodyMapGroup> previousWeekGroups;

  factory BodyMapData.fromJson(Map<String, dynamic> json) => BodyMapData(
    hasWorkoutHistory: json['hasWorkoutHistory'] as bool,
    groups: (json['groups'] as List)
        .map((item) => BodyMapGroup.fromJson(item as Map<String, dynamic>))
        .toList(),
    previousWeekGroups: (json['previousWeekGroups'] as List? ?? const [])
        .map((item) => BodyMapGroup.fromJson(item as Map<String, dynamic>))
        .toList(),
  );
}

class BodyMapGroup {
  const BodyMapGroup(this.label, this.sets, this.status, {this.targetId});
  final String? targetId;
  final String label;
  final int sets;
  final String status;

  factory BodyMapGroup.fromJson(Map<String, dynamic> json) => BodyMapGroup(
    json['label'] as String,
    json['sets'] as int,
    json['status'] as String,
    targetId: json['targetId'] as String?,
  );
}

class ExerciseMetric {
  const ExerciseMetric(
    this.label,
    this.weeklyBestKg, {
    this.exerciseId,
    this.weeklyBestRepetitions = const [],
    this.bestLoadKg,
    this.bestRepetitions,
  });

  final String label;
  final String? exerciseId;
  final List<double?> weeklyBestKg;
  final List<int?> weeklyBestRepetitions;
  final double? bestLoadKg;
  final int? bestRepetitions;

  factory ExerciseMetric.fromJson(dynamic value) {
    final json = value as Map<String, dynamic>;
    return ExerciseMetric(
      json['label'] as String,
      (json['weeklyBestKg'] as List? ?? const [])
          .map((x) => (x as num?)?.toDouble())
          .toList(),
      exerciseId: json['exerciseId'] as String?,
      weeklyBestRepetitions:
          (json['weeklyBestRepetitions'] as List? ?? const [])
              .map((x) => (x as num?)?.toInt())
              .toList(),
      bestLoadKg: (json['bestLoadKg'] as num?)?.toDouble(),
      bestRepetitions: (json['bestRepetitions'] as num?)?.toInt(),
    );
  }
}

class WorkoutHistory {
  const WorkoutHistory(
    this.performedAtUtc,
    this.sets, {
    this.id,
    this.programVersionId,
    this.programName,
  });
  final String? id;
  final String? programVersionId;
  final String? programName;
  final DateTime performedAtUtc;
  final List<WorkoutHistorySet> sets;
  factory WorkoutHistory.fromJson(dynamic value) {
    final json = value as Map<String, dynamic>;
    return WorkoutHistory(
      DateTime.parse(json['performedAtUtc'] as String),
      (json['sets'] as List).map((x) => WorkoutHistorySet.fromJson(x)).toList(),
      id: json['id'] as String?,
      programVersionId: json['programVersionId'] as String?,
      programName: json['programName'] as String?,
    );
  }
}

class WorkoutHistorySet {
  const WorkoutHistorySet(
    this.exerciseId,
    this.repetitions,
    this.loadKg, {
    this.exerciseName,
    this.primaryMuscleGroup,
  });
  final String exerciseId;
  final int repetitions;
  final double? loadKg;
  final String? exerciseName;
  final String? primaryMuscleGroup;
  factory WorkoutHistorySet.fromJson(dynamic value) {
    final json = value as Map<String, dynamic>;
    return WorkoutHistorySet(
      json['exerciseId'] as String,
      json['repetitions'] as int,
      (json['loadKg'] as num?)?.toDouble(),
      exerciseName: json['exerciseName'] as String?,
      primaryMuscleGroup: json['primaryMuscleGroup'] as String?,
    );
  }
}

class HomeSummaryData {
  const HomeSummaryData({
    required this.bodyMap,
    required this.todaySession,
    required this.weeklySummary,
    required this.consistency,
    required this.pendingInvitations,
    this.dailyMotivation =
        'Small progress, repeated daily, becomes extraordinary strength.',
  });

  final BodyMapData bodyMap;
  final HomeTodaySession? todaySession;
  final HomeWeeklySummary weeklySummary;
  final HomeConsistency consistency;
  final List<HomePendingInvitation> pendingInvitations;
  final String dailyMotivation;

  factory HomeSummaryData.fromJson(Map<String, dynamic> json) =>
      HomeSummaryData(
        bodyMap: BodyMapData.fromJson(json['bodyMap'] as Map<String, dynamic>),
        todaySession: json['todaySession'] == null
            ? null
            : HomeTodaySession.fromJson(
                json['todaySession'] as Map<String, dynamic>,
              ),
        weeklySummary: HomeWeeklySummary.fromJson(
          json['weeklySummary'] as Map<String, dynamic>,
        ),
        consistency: HomeConsistency.fromJson(
          json['consistency'] as Map<String, dynamic>,
        ),
        pendingInvitations: (json['pendingInvitations'] as List? ?? const [])
            .map(
              (item) =>
                  HomePendingInvitation.fromJson(item as Map<String, dynamic>),
            )
            .toList(),
        dailyMotivation:
            json['dailyMotivation'] as String? ??
            'Small progress, repeated daily, becomes extraordinary strength.',
      );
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

  factory HomePlannedExercise.fromJson(Map<String, dynamic> json) =>
      HomePlannedExercise(
        exerciseId: json['exerciseId'] as String,
        exerciseName: json['exerciseName'] as String,
        targetSets: json['targetSets'] as int,
        targetReps: json['targetReps'] as int,
        targetLoadKg: (json['targetLoadKg'] as num?)?.toDouble(),
      );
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

  TrainingProgram toTrainingProgram({Color accent = const Color(0xFFFF3D00)}) =>
      TrainingProgram(
        id: programId ?? programVersionId ?? sessionId ?? '',
        name: programName,
        category: isScheduled ? 'Scheduled' : 'My Program',
        description: '',
        moves: exercises.map((e) => e.exerciseName).toList(),
        exerciseIds: exercises.map((e) => e.exerciseId).toList(),
        targetSets: exercises.map((e) => e.targetSets).toList(),
        targetReps: exercises.map((e) => e.targetReps).toList(),
        targetLoads: exercises.map((e) => e.targetLoadKg).toList(),
        accent: accent,
        versionId: programVersionId,
      );

  factory HomeTodaySession.fromJson(Map<String, dynamic> json) =>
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
            .map(
              (item) =>
                  HomePlannedExercise.fromJson(item as Map<String, dynamic>),
            )
            .toList(),
      );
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

  factory HomeDailyActivity.fromJson(Map<String, dynamic> json) =>
      HomeDailyActivity(
        label: json['label'] as String,
        sets: json['sets'] as int,
        reps: json['reps'] as int,
        sessions: json['sessions'] as int,
        isToday: json['isToday'] as bool,
      );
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

  factory HomeWeeklyTrendPoint.fromJson(Map<String, dynamic> json) =>
      HomeWeeklyTrendPoint(
        startDate: DateTime.parse(json['startDate'] as String),
        volumeKg: (json['volumeKg'] as num).toDouble(),
        bodyweightReps: (json['bodyweightReps'] as num).toInt(),
        sessions: (json['sessions'] as num).toInt(),
        sets: (json['sets'] as num).toInt(),
      );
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

  factory HomeWeeklySummary.fromJson(
    Map<String, dynamic> json,
  ) => HomeWeeklySummary(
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
        .map((x) => HomeDailyActivity.fromJson(x as Map<String, dynamic>))
        .toList(),
    weeklyVolumeTrend: (json['weeklyVolumeTrend'] as List)
        .map((x) => (x as num).toDouble())
        .toList(),
    weeklyBodyweightTrend: (json['weeklyBodyweightTrend'] as List? ?? const [])
        .map((x) => (x as num).toInt())
        .toList(),
    weeklyTrend: (json['weeklyTrend'] as List? ?? const [])
        .map((x) => HomeWeeklyTrendPoint.fromJson(x as Map<String, dynamic>))
        .toList(),
  );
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

  factory HomeConsistency.fromJson(Map<String, dynamic> json) =>
      HomeConsistency(
        currentStreakDays: json['currentStreakDays'] as int,
        bestStreakDays: json['bestStreakDays'] as int,
        sessionsLast30Days: json['sessionsLast30Days'] as int,
        sessionsThisWeek: json['sessionsThisWeek'] as int,
        sessionsLastWeek: json['sessionsLastWeek'] as int,
        last30Days: (json['last30Days'] as List).cast<bool>(),
        daysSinceStart: json['daysSinceStart'] as int?,
      );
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

  factory HomePendingInvitation.fromJson(Map<String, dynamic> json) =>
      HomePendingInvitation(
        invitationId: json['invitationId'] as String,
        sessionId: json['sessionId'] as String,
        ownerUid: json['ownerUid'] as String,
        ownerDisplayName: json['ownerDisplayName'] as String,
        programName: json['programName'] as String?,
        startAtUtc: DateTime.parse(json['startAtUtc'] as String),
        displayTimezone: json['displayTimezone'] as String,
      );
}
