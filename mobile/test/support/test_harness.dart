import 'dart:async';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymtracker/app/app.dart';
import 'package:gymtracker/core/notifications/device_push_service.dart';
import 'package:gymtracker/core/storage/local_workout_repository.dart';
import 'package:gymtracker/core/storage/workout_database.dart';
import 'package:gymtracker/core/sync/connectivity_monitor.dart';
import 'package:gymtracker/features/auth/auth_providers.dart';
import 'package:gymtracker/features/auth/domain/auth_models.dart';
import 'package:gymtracker/features/auth/domain/auth_repository.dart';
import 'package:gymtracker/features/auth/presentation/controllers/password_reset_controller.dart';
import 'package:gymtracker/features/auth/data/password_reset_cooldown_store.dart';
import 'package:gymtracker/features/coach/data/coach_conversation_link_store.dart';
import 'package:gymtracker/features/coach/data/coach_repository.dart';
import 'package:gymtracker/features/profile/domain/goals_preferences_models.dart';
import 'package:gymtracker/features/profile/data/goals_preferences_repository.dart';
import 'package:gymtracker/features/progress/data/progress_repository.dart';
import 'package:gymtracker/features/progress/domain/home_summary_models.dart';
import 'package:gymtracker/features/progress/domain/progress_models.dart';
import 'package:gymtracker/features/progress/domain/progress_repository.dart';
import 'package:gymtracker/features/onboarding/data/onboarding_draft_store.dart';
import 'package:gymtracker/features/plan/domain/joint_workouts.dart';
import 'package:gymtracker/features/plan/domain/plan_models.dart';
import 'package:gymtracker/features/plan/domain/plan_repository.dart';
import 'package:gymtracker/features/plan/plan_providers.dart';
import 'package:gymtracker/features/moderation/data/moderation_repository.dart';
import 'package:gymtracker/features/profile/data/community_safety_repository.dart';
import 'package:gymtracker/features/profile/data/friend_sharing_repository.dart';
import 'package:gymtracker/features/profile/data/profile_repository.dart';
import 'package:gymtracker/features/auth/domain/account_deletion_receipt.dart';
import 'package:gymtracker/features/workouts/data/workout_repository.dart';
import 'package:gymtracker/features/workouts/domain/training_programs.dart';
import 'package:gymtracker/core/time/device_timezone.dart';

class FakeWorkoutRepository extends WorkoutRepository {
  FakeWorkoutRepository(LocalWorkoutRepository local) : super(Dio(), local);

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
  Future<List<QueuedWorkoutOperation>> pending() async => pendingOperations;
  @override
  Future<void> sync({bool manual = false}) async {}

  List<QueuedWorkoutOperation> pendingOperations = [];
}

class FakeProgressRepository implements ProgressRepository {
  FakeProgressRepository({
    BodyMapData? bodyMap,
    ProgressData? progress,
    HomeSummaryData? summary,
    this.failBodyMap = false,
    this.failProgress = false,
    this.failSummary = false,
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
       _customSummary = summary;

  BodyMapData bodyMap;
  ProgressData progress;
  HomeSummaryData? _customSummary;
  bool failBodyMap;
  bool failProgress;
  bool failSummary;
  final List<(String, String)> invitationResponses = [];

  set summary(HomeSummaryData? value) => _customSummary = value;

  @override
  Future<List<MuscleCount>> currentWeekMuscles() async => progress.muscles;

  @override
  Future<BodyMapData> currentWeekBodyMap() async {
    if (failBodyMap) throw StateError('Body map unavailable');
    return bodyMap;
  }

  @override
  Future<HomeSummaryData> homeSummary() async {
    if (failSummary || failBodyMap) {
      throw StateError('Home summary unavailable');
    }
    if (_customSummary != null) return _customSummary!;
    return HomeSummaryData(
      bodyMap: bodyMap,
      todaySession: null,
      weeklySummary: HomeWeeklySummary(
        sessions: 0,
        previousSessions: 0,
        totalSets: bodyMap.groups.fold(0, (n, g) => n + g.sets),
        previousTotalSets: 0,
        totalReps: 0,
        previousTotalReps: 0,
        volumeKg: 0,
        previousVolumeKg: 0,
        bodyweightReps: 0,
        previousBodyweightReps: 0,
        dailyActivity: const [
          HomeDailyActivity(
            label: 'M',
            sets: 0,
            reps: 0,
            sessions: 0,
            isToday: false,
          ),
          HomeDailyActivity(
            label: 'T',
            sets: 0,
            reps: 0,
            sessions: 0,
            isToday: false,
          ),
          HomeDailyActivity(
            label: 'W',
            sets: 0,
            reps: 0,
            sessions: 0,
            isToday: false,
          ),
          HomeDailyActivity(
            label: 'T',
            sets: 0,
            reps: 0,
            sessions: 0,
            isToday: false,
          ),
          HomeDailyActivity(
            label: 'F',
            sets: 0,
            reps: 0,
            sessions: 0,
            isToday: false,
          ),
          HomeDailyActivity(
            label: 'S',
            sets: 0,
            reps: 0,
            sessions: 0,
            isToday: false,
          ),
          HomeDailyActivity(
            label: 'S',
            sets: 0,
            reps: 0,
            sessions: 0,
            isToday: true,
          ),
        ],
        weeklyVolumeTrend: const [0, 0, 0, 0, 0, 0, 0, 0],
        weeklyBodyweightTrend: const [0, 0, 0, 0, 0, 0, 0, 0],
      ),
      consistency: HomeConsistency(
        currentStreakDays: 0,
        bestStreakDays: 0,
        sessionsLast30Days: 0,
        sessionsThisWeek: 0,
        sessionsLastWeek: 0,
        last30Days: List<bool>.filled(30, false),
      ),
      pendingInvitations: const [],
    );
  }

  @override
  Future<void> respondToInvitation(String invitationId, String decision) async {
    invitationResponses.add((invitationId, decision));
  }

  @override
  Future<ProgressData> load({int weeks = 8}) async {
    if (failProgress) throw StateError('Progress unavailable');
    return progress;
  }
}

class FakeProfileRepository extends ProfileRepository {
  FakeProfileRepository({
    this.profile = const {'displayName': 'Ahmet'},
    this.deleteReceipt,
    this.deleteError,
  }) : super(Dio());

  Map<String, dynamic> profile;
  AccountDeletionReceipt? deleteReceipt;
  Object? deleteError;
  final List<(String uid, String idToken)> deletedAccounts = [];

  @override
  Future<Map<String, dynamic>> load() async => profile;

  @override
  Future<AccountDeletionReceipt> deleteAccount({
    required String uid,
    required String idToken,
  }) async {
    if (deleteError != null) {
      throw deleteError!;
    }
    deletedAccounts.add((uid, idToken));
    return deleteReceipt ??
        const AccountDeletionReceipt(
          deletionId: '11111111-2222-3333-4444-555555555555',
          status: 'completed',
          legalLogRetentionDays: 1096,
        );
  }
}

class FakePlanRepository implements PlanRepository {
  FakePlanRepository({
    this.scheduledSessions = const [],
    this.versions = const {},
  });

  List<ScheduledSession> scheduledSessions;
  List<PlanWorkout> workouts = const [];
  final Map<String, TrainingProgram> versions;

  @override
  Future<PlanCalendar> calendar(DateTime fromDate, DateTime toDate) async =>
      PlanCalendar(
        sessions: await sessions(fromDate, toDate),
        workouts: workouts,
      );

  Future<List<ScheduledSession>> sessions(DateTime from, DateTime to) async =>
      scheduledSessions;

  @override
  Future<List<PlanProgramChoice>> programs() async => const [];

  @override
  Future<TrainingProgram> version(String id) async =>
      versions[id] ?? (throw StateError('Missing fake program version $id'));

  @override
  Future<DateTime> create(
    DateTime localStart,
    String versionId,
    int reminderMinutes,
  ) async => throw UnimplementedError();

  @override
  Future<DateTime> move(
    String id,
    DateTime localStart,
    String versionId,
    int reminderMinutes,
  ) async => throw UnimplementedError();

  @override
  Future<void> cancel(String id) async => throw UnimplementedError();

  @override
  Future<bool> registerReminders() async => false;
}

class FakeJointWorkoutRepository implements JointWorkoutRepository {
  @override
  Future<List<JointInvitation>> invitations() async => const [];

  @override
  Future<void> invite(String sessionId, String inviteeUid) async =>
      throw UnimplementedError();

  @override
  Future<void> respond(String invitationId, {required bool accept}) async =>
      throw UnimplementedError();

  @override
  Future<void> cancelForEveryone(String sessionId) async =>
      throw UnimplementedError();
}

class FakeConnectivityMonitor implements ConnectivityMonitor {
  FakeConnectivityMonitor({bool initialOnline = true})
    : _online = initialOnline;

  final StreamController<bool> _controller = StreamController<bool>.broadcast();
  bool _online;

  bool get currentOnline => _online;

  void setOnline(bool value) {
    _online = value;
    if (!_controller.isClosed) {
      _controller.add(value);
    }
  }

  @override
  Stream<bool> get onConnectivityChanged => _controller.stream;

  @override
  Future<bool> isOnline() async => _online;

  @override
  void dispose() {
    if (!_controller.isClosed) {
      unawaited(_controller.close());
    }
  }
}

class FakeDevicePushGateway implements DevicePushGateway {
  @override
  Future<bool> isSupported() async => false;

  @override
  Future<AuthorizationStatus> getAuthorizationStatus() async =>
      AuthorizationStatus.notDetermined;

  @override
  Future<AuthorizationStatus> requestPermission() async =>
      AuthorizationStatus.denied;

  @override
  Stream<String> get onRegistered => const Stream<String>.empty();

  @override
  Future<void> register() async {}

  @override
  Future<void> unregister() async {}
}

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({
    this.requireEmailVerification = false,
    this.sendVerificationError,
    this.passwordResetError,
    this.passwordResetCooldown = const Duration(seconds: 120),
    this.expectedReauthPassword = 'Password123!',
    this.googleReauthError,
    this.googleReauthCancelled = false,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final bool requireEmailVerification;
  AuthFailure? sendVerificationError;
  AuthFailure? passwordResetError;
  Duration passwordResetCooldown;
  String expectedReauthPassword;
  AuthFailure? googleReauthError;
  bool googleReauthCancelled;
  final DateTime Function() _now;
  AuthUser? _currentUser;
  int verificationEmailsSent = 0;
  int passwordReauthCalls = 0;
  int googleReauthCalls = 0;
  final List<String> passwordResetEmailsSent = [];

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
      AuthUser(
        uid: 'test-uid',
        email: email.trim(),
        displayName: 'Ahmet',
        emailVerified: !requireEmailVerification,
      ),
    );
  }

  @override
  Future<AuthUser> registerWithEmail({
    required String displayName,
    required String email,
    required String password,
  }) async {
    if (requireEmailVerification) {
      verificationEmailsSent += 1;
    }
    return _setUser(
      AuthUser(
        uid: 'test-uid',
        email: email.trim(),
        displayName: displayName.trim(),
        isNewUser: true,
        emailVerified: !requireEmailVerification,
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
        hasPasswordProvider: false,
        hasGoogleProvider: true,
      ),
    );
  }

  @override
  Future<void> sendEmailVerification() async {
    if (_currentUser == null) {
      throw const AuthFailure('Please sign in to verify your email.');
    }
    if (sendVerificationError != null) {
      throw sendVerificationError!;
    }
    verificationEmailsSent += 1;
  }

  @override
  Future<AuthUser?> reloadCurrentUser() async => _currentUser;

  @override
  Future<DateTime> sendPasswordResetEmail({required String email}) async {
    if (passwordResetError != null) {
      throw passwordResetError!;
    }
    passwordResetEmailsSent.add(email.trim());
    return _now().add(passwordResetCooldown);
  }

  void markEmailVerified() {
    final user = _currentUser;
    if (user == null) return;
    _currentUser = AuthUser(
      uid: user.uid,
      email: user.email,
      displayName: user.displayName,
      isNewUser: user.isNewUser,
      emailVerified: true,
    );
  }

  @override
  Future<String> reauthenticateWithPassword({required String password}) async {
    passwordReauthCalls += 1;
    if (password != expectedReauthPassword) {
      throw const AuthFailure('Incorrect email or password.');
    }
    return 'fresh-password-token';
  }

  @override
  Future<String> reauthenticateWithGoogle() async {
    googleReauthCalls += 1;
    if (googleReauthCancelled) {
      throw const AuthCancelled();
    }
    if (googleReauthError != null) {
      throw googleReauthError!;
    }
    return 'fresh-google-token';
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

dynamic inMemoryWorkoutDatabaseOverride() =>
    workoutDatabaseProvider.overrideWith((ref) {
      final database = WorkoutDatabase(
        DatabaseConnection(
          NativeDatabase.memory(),
          closeStreamsSynchronously: true,
        ),
      );
      ref.onDispose(database.close);
      return database;
    });

class FakeHarnessGoalsPreferencesRepository extends GoalsPreferencesRepository {
  FakeHarnessGoalsPreferencesRepository({UserPreferences? initial})
    : preferences = initial ?? const UserPreferences(),
      super(Dio());

  UserPreferences preferences;
  bool failLoad = false;
  bool failUpdate = false;
  final List<Map<String, Object?>> updates = [];

  @override
  Future<UserPreferences> loadPreferences() async {
    if (failLoad) throw StateError('preferences load failed');
    return preferences;
  }

  @override
  Future<UserPreferences> updatePreferences(Map<String, Object?> patch) async {
    if (failUpdate) throw StateError('preferences save failed');
    updates.add(Map<String, Object?>.from(patch));
    preferences = preferences.copyWith(
      experienceLevel: patch['experienceLevel'] as String?,
      availableEquipment: patch['availableEquipment'] as String?,
      preferredTrainingStyles: patch['preferredTrainingStyles'] as String?,
      themePreference: patch['themePreference'] as String?,
      displayTimezone: patch['displayTimezone'] as String?,
      workoutRemindersEnabled: patch['workoutRemindersEnabled'] as bool?,
      defaultReminderLeadMinutes: patch['defaultReminderLeadMinutes'] as int?,
      allowFriendRequests: patch['allowFriendRequests'] as bool?,
      allowWorkoutSharing: patch['allowWorkoutSharing'] as bool?,
      friendRequestsPromptAnswered:
          patch['friendRequestsPromptAnswered'] as bool?,
      workoutSharingPromptDismissed:
          patch['workoutSharingPromptDismissed'] as bool?,
      sex: patch['sex'] as String?,
      progressExerciseRecordIds: (patch['progressExerciseRecordIds'] as List?)
          ?.cast<String>(),
      profilePersonalRecordIds: (patch['profilePersonalRecordIds'] as List?)
          ?.cast<String>(),
    );
    return preferences;
  }
}

Widget buildTestApp({
  AuthRepository? repository,
  PasswordResetCooldownStore? passwordResetCooldownStore,
  Future<void> Function()? savedCollageCleaner,
  DateTime Function()? passwordResetClock,
  ProgressRepository? progressRepository,
  ProfileRepository? profileRepository,
  PlanRepository? planRepository,
  JointWorkoutRepository? jointWorkoutRepository,
  DateTime Function(String)? planLocalNow,
  FriendSharingRepository? friendSharingRepository,
  CommunitySafetyRepository? communitySafetyRepository,
  ModerationRepository? moderationRepository,
  GoalsPreferencesRepository? goalsPreferencesRepository,
  ConnectivityMonitor? connectivityMonitor,
  Future<String?> Function()? deviceTimezoneReader,
  WorkoutRepository Function(LocalWorkoutRepository local)?
  workoutRepositoryFactory,
}) {
  return ProviderScope(
    overrides: [
      deviceTimezoneReaderProvider.overrideWithValue(
        deviceTimezoneReader ?? () async => null,
      ),
      authRepositoryProvider.overrideWithValue(
        repository ?? FakeAuthRepository(),
      ),
      passwordResetCooldownStoreProvider.overrideWithValue(
        passwordResetCooldownStore ?? PasswordResetCooldownStore.inMemory(),
      ),
      if (passwordResetClock != null)
        passwordResetClockProvider.overrideWithValue(passwordResetClock),
      progressRepositoryProvider.overrideWithValue(
        progressRepository ?? FakeProgressRepository(),
      ),
      profileRepositoryProvider.overrideWithValue(
        profileRepository ?? FakeProfileRepository(),
      ),
      planRepositoryProvider.overrideWithValue(
        planRepository ?? FakePlanRepository(),
      ),
      jointWorkoutRepositoryProvider.overrideWithValue(
        jointWorkoutRepository ?? FakeJointWorkoutRepository(),
      ),
      if (planLocalNow != null)
        planLocalNowProvider.overrideWithValue(planLocalNow),
      if (communitySafetyRepository != null)
        communitySafetyProvider.overrideWithValue(communitySafetyRepository),
      if (moderationRepository != null)
        moderationRepositoryProvider.overrideWithValue(moderationRepository),
      if (friendSharingRepository != null)
        friendSharingRepositoryProvider.overrideWithValue(
          friendSharingRepository,
        ),
      goalsPreferencesRepositoryProvider.overrideWithValue(
        goalsPreferencesRepository ?? FakeHarnessGoalsPreferencesRepository(),
      ),
      deviceIdStoreProvider.overrideWithValue(
        DeviceIdStore(
          readPersisted: () async => null,
          writePersisted: (_) async {},
        ),
      ),
      coachLinkStoreProvider.overrideWithValue(
        CoachConversationLinkStore.inMemory(),
      ),
      onboardingDraftStoreProvider.overrideWithValue(
        OnboardingDraftStore(
          readRaw: (_) async => null,
          writeRaw: (_, _) async {},
          deleteRaw: (_) async {},
        ),
      ),
      savedCollageCleanerProvider.overrideWithValue(
        savedCollageCleaner ?? () async {},
      ),
      devicePushGatewayProvider.overrideWithValue(FakeDevicePushGateway()),
      connectivityMonitorProvider.overrideWith((ref) {
        if (connectivityMonitor != null) return connectivityMonitor;
        final monitor = FakeConnectivityMonitor();
        ref.onDispose(monitor.dispose);
        return monitor;
      }),
      inMemoryWorkoutDatabaseOverride(),
      workoutRepositoryProvider.overrideWith(
        (ref) =>
            workoutRepositoryFactory?.call(
              ref.watch(localWorkoutRepositoryProvider),
            ) ??
            FakeWorkoutRepository(ref.watch(localWorkoutRepositoryProvider)),
      ),
    ],
    child: const GymTrackerApp(),
  );
}
