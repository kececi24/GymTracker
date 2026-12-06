import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';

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

  Future<ProgressData> load() async {
    final response = await client.get<Map<String, dynamic>>(
      '/api/progress',
      options: await _auth(),
    );
    return ProgressData.fromJson(response.data!);
  }

  Future<List<MuscleCount>> currentWeekMuscles() async {
    final response = await client.get<List<dynamic>>(
      '/api/progress/muscles/current-week', options: await _auth());
    return response.data!.map(MuscleCount.fromJson).toList();
  }

  Future<BodyMapData> currentWeekBodyMap() async {
    final response = await client.get<Map<String, dynamic>>(
      '/api/progress/body-map/current-week', options: await _auth());
    return BodyMapData.fromJson(response.data!);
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
  });
  final List<ProgressWeek> weeks;
  final List<MuscleCount> muscles;
  final List<ExerciseMetric> metrics;
  final List<WorkoutHistory> history;
  final double? currentWeightKg;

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
  );
}

class ProgressWeek {
  const ProgressWeek(this.sessions, this.volumeKg);
  final int sessions;
  final double volumeKg;
  factory ProgressWeek.fromJson(dynamic value) {
    final json = value as Map<String, dynamic>;
    return ProgressWeek(
      json['sessions'] as int,
      (json['volumeKg'] as num).toDouble(),
    );
  }
}

class MuscleCount {
  const MuscleCount(this.label, this.sets);
  final String label;
  final int sets;
  factory MuscleCount.fromJson(dynamic value) {
    final json = value as Map<String, dynamic>;
    return MuscleCount(json['label'] as String, json['sets'] as int);
  }
}

class BodyMapData {
  const BodyMapData({required this.hasWorkoutHistory, required this.groups});
  final bool hasWorkoutHistory;
  final List<BodyMapGroup> groups;

  factory BodyMapData.fromJson(Map<String, dynamic> json) => BodyMapData(
    hasWorkoutHistory: json['hasWorkoutHistory'] as bool,
    groups: (json['groups'] as List)
        .map((item) => BodyMapGroup.fromJson(item as Map<String, dynamic>))
        .toList(),
  );
}

class BodyMapGroup {
  const BodyMapGroup(this.label, this.sets, this.status);
  final String label;
  final int sets;
  final String status;

  factory BodyMapGroup.fromJson(Map<String, dynamic> json) => BodyMapGroup(
    json['label'] as String,
    json['sets'] as int,
    json['status'] as String,
  );
}

class ExerciseMetric {
  const ExerciseMetric(this.label, this.weeklyBestKg);
  final String label;
  final List<double?> weeklyBestKg;
  factory ExerciseMetric.fromJson(dynamic value) {
    final json = value as Map<String, dynamic>;
    return ExerciseMetric(
      json['label'] as String,
      (json['weeklyBestKg'] as List)
          .map((x) => (x as num?)?.toDouble())
          .toList(),
    );
  }
}

class WorkoutHistory {
  const WorkoutHistory(
    this.performedAtUtc,
    this.sets, {
    this.id,
    this.programVersionId,
  });
  final String? id;
  final String? programVersionId;
  final DateTime performedAtUtc;
  final List<WorkoutHistorySet> sets;
  factory WorkoutHistory.fromJson(dynamic value) {
    final json = value as Map<String, dynamic>;
    return WorkoutHistory(
      DateTime.parse(json['performedAtUtc'] as String),
      (json['sets'] as List).map((x) => WorkoutHistorySet.fromJson(x)).toList(),
      id: json['id'] as String?,
      programVersionId: json['programVersionId'] as String?,
    );
  }
}

class WorkoutHistorySet {
  const WorkoutHistorySet(this.exerciseId, this.repetitions, this.loadKg);
  final String exerciseId;
  final int repetitions;
  final double? loadKg;
  factory WorkoutHistorySet.fromJson(dynamic value) {
    final json = value as Map<String, dynamic>;
    return WorkoutHistorySet(
      json['exerciseId'] as String,
      json['repetitions'] as int,
      (json['loadKg'] as num?)?.toDouble(),
    );
  }
}
