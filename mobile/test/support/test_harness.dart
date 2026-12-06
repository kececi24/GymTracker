import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymtracker/app/app.dart';
import 'package:gymtracker/core/storage/local_workout_repository.dart';
import 'package:gymtracker/core/storage/workout_database.dart';
import 'package:gymtracker/features/auth/auth_repository.dart';
import 'package:gymtracker/features/history/progress_repository.dart';
import 'package:gymtracker/features/plan/plan_repository.dart';
import 'package:gymtracker/features/profile/profile_repository.dart';
import 'package:dio/dio.dart';
import 'package:gymtracker/features/workouts/workout_repository.dart';

class FakeWorkoutRepository extends WorkoutRepository {
  FakeWorkoutRepository()
    : super(
        Dio(),
        LocalWorkoutRepository(WorkoutDatabase(NativeDatabase.memory())),
      );

  @override
  Future<List<Map<String, dynamic>>> exercises() async => [
    {
      'id': 'barbell-bench-press',
      'name': 'Bench Press',
      'primaryMuscleGroup': 'Chest',
    },
  ];
  @override
  Future<List<Map<String, dynamic>>> templates() async => [
    {
      'id': 'strength',
      'name': 'Total Strength',
      'description': 'Strength session',
      'recommendedExperienceLevel': 'Beginner',
      'exercises': [
        {
          'exerciseId': 'barbell-bench-press',
          'exerciseName': 'Bench Press',
          'targetSets': 3,
          'targetReps': 10,
          'targetLoadKg': 40,
        },
      ],
    },
  ];
  @override
  Future<List<Map<String, dynamic>>> programs() async => [];
  @override
  Future<List<Map<String, dynamic>>> workouts() async => [];
  @override
  Future<List<LocalWorkoutDraft>> drafts() async => [];
  @override
  Future<void> sync({bool manual = false}) async {}
}

class FakeProgressRepository extends ProgressRepository {
  FakeProgressRepository({
    BodyMapData? bodyMap,
    ProgressData? progress,
    this.failBodyMap = false,
    this.failProgress = false,
  }) : bodyMap =
           bodyMap ??
           const BodyMapData(
             hasWorkoutHistory: false,
             groups: [
               BodyMapGroup('Back', 0, 'starting'),
               BodyMapGroup('Chest', 0, 'starting'),
               BodyMapGroup('Shoulders', 0, 'starting'),
               BodyMapGroup('Arms', 0, 'starting'),
               BodyMapGroup('Core', 0, 'starting'),
               BodyMapGroup('Legs', 0, 'starting'),
             ],
           ),
       progress =
           progress ??
           const ProgressData(
             weeks: [],
             muscles: [
               MuscleCount('Back', 0),
               MuscleCount('Chest', 0),
               MuscleCount('Shoulders', 0),
               MuscleCount('Arms', 0),
               MuscleCount('Core', 0),
               MuscleCount('Legs', 0),
             ],
             metrics: [],
             history: [],
           ),
       super(Dio());

  BodyMapData bodyMap;
  ProgressData progress;
  bool failBodyMap;
  bool failProgress;

  @override
  Future<BodyMapData> currentWeekBodyMap() async {
    if (failBodyMap) throw StateError('Body map unavailable');
    return bodyMap;
  }

  @override
  Future<ProgressData> load() async {
    if (failProgress) throw StateError('Progress unavailable');
    return progress;
  }
}

class FakeProfileRepository extends ProfileRepository {
  FakeProfileRepository({this.profile = const {'displayName': 'Ahmet'}})
    : super(Dio());

  Map<String, dynamic> profile;

  @override
  Future<Map<String, dynamic>> load() async => profile;
}

class FakePlanRepository extends PlanRepository {
  FakePlanRepository({this.scheduledSessions = const []}) : super(Dio());

  List<Map<String, dynamic>> scheduledSessions;

  @override
  Future<List<Map<String, dynamic>>> sessions(
    DateTime from,
    DateTime to,
  ) async => scheduledSessions;
}

class FakeAuthRepository implements AuthRepository {
  AuthUser? _currentUser;

  @override
  AuthUser? get currentUser => _currentUser;

  @override
  Stream<AuthUser?> authStateChanges() => Stream<AuthUser?>.value(_currentUser);

  @override
  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  }) async {
    return _setUser(
      AuthUser(uid: 'test-uid', email: email.trim(), displayName: 'Ahmet'),
    );
  }

  @override
  Future<AuthUser> registerWithEmail({
    required String displayName,
    required String email,
    required String password,
  }) async {
    return _setUser(
      AuthUser(
        uid: 'test-uid',
        email: email.trim(),
        displayName: displayName.trim(),
      ),
    );
  }

  @override
  Future<AuthUser> signInWithGoogle() async {
    return _setUser(
      const AuthUser(
        uid: 'google-uid',
        email: 'google@example.com',
        displayName: 'Google Athlete',
      ),
    );
  }

  @override
  Future<void> signOut() async {
    _currentUser = null;
  }

  AuthUser _setUser(AuthUser user) {
    _currentUser = user;
    return user;
  }
}

Widget buildTestApp({
  AuthRepository? repository,
  ProgressRepository? progressRepository,
  ProfileRepository? profileRepository,
  PlanRepository? planRepository,
}) {
  return ProviderScope(
    overrides: [
      authRepositoryProvider.overrideWithValue(
        repository ?? FakeAuthRepository(),
      ),
      progressRepositoryProvider.overrideWithValue(
        progressRepository ?? FakeProgressRepository(),
      ),
      profileRepositoryProvider.overrideWithValue(
        profileRepository ?? FakeProfileRepository(),
      ),
      planRepositoryProvider.overrideWithValue(
        planRepository ?? FakePlanRepository(),
      ),
      workoutRepositoryProvider.overrideWithValue(FakeWorkoutRepository()),
      workoutDatabaseProvider.overrideWith((ref) {
        final database = WorkoutDatabase(NativeDatabase.memory());
        ref.onDispose(database.close);
        return database;
      }),
    ],
    child: const GymTrackerApp(),
  );
}
