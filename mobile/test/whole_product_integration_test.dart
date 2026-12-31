import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/features/auth/domain/auth_models.dart';
import 'package:gymtracker/features/profile/domain/goals_preferences_models.dart';
import 'package:gymtracker/features/progress/domain/progress_models.dart';
import 'package:gymtracker/features/plan/data/plan_json.dart';
import 'package:gymtracker/features/plan/domain/plan_models.dart';
import 'package:gymtracker/features/profile/data/friend_sharing_repository.dart';
import 'package:gymtracker/features/profile/domain/friend_sharing_models.dart';
import 'package:gymtracker/features/profile/data/profile_repository.dart';
import 'package:gymtracker/features/workouts/data/training_program_mapper.dart';
import 'package:gymtracker/features/workouts/domain/training_programs.dart';

import 'support/progress_studio_navigation.dart';
import 'support/test_harness.dart';

// WBS-11.4 client-side cross-screen integration test:
// exercises scheduling (Plan), linked workout logging, server-computed
// progress across periods, private sharing, revocation, edit/delete
// recalculation, unfriending, and third-account isolation across screens.
void main() {
  testWidgets(
    'scheduling, logging, progress recalculation, sharing, revocation, edit/delete, and isolation work across screens',
    (tester) async {
      tester.platformDispatcher.localeTestValue = const Locale('tr', 'TR');
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final backend = _WholeProductBackend();

      Future<void> useAccount(String uid) async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await tester.pumpWidget(
          buildTestApp(
            repository: _SignedInAccount(uid),
            profileRepository: _AccountProfileRepository(backend, uid),
            planRepository: _AccountPlanRepository(backend, uid),
            progressRepository: _AccountProgressRepository(backend, uid),
            friendSharingRepository: _AccountFriendRepository(backend, uid),
            goalsPreferencesRepository: FakeHarnessGoalsPreferencesRepository(
              initial: const UserPreferences(
                allowFriendRequests: true,
                friendRequestsPromptAnswered: true,
                allowWorkoutSharing: true,
                workoutSharingPromptDismissed: true,
              ),
            ),
            workoutRepositoryFactory: (local) =>
                _AccountWorkoutRepository(backend, uid, local),
          ),
        );
        await tester.pumpAndSettle();
      }

      Future<void> openFriends() async {
        await tester.tap(find.byKey(const Key('dashboard-nav-Profile')));
        await tester.pumpAndSettle();
        final link = find.byKey(const ValueKey('profile-open-friends'));
        await tester.scrollUntilVisible(link.hitTestable(), 200);
        await tester.pumpAndSettle();
        await tester.tap(link);
        await tester.pumpAndSettle();
      }

      Future<void> openWorkoutDetail(String dateLabel) async {
        await tester.tap(find.byKey(const Key('dashboard-nav-Progress')));
        await tester.pumpAndSettle();
        await openProgressHistory(tester);
        final entry = find.text(dateLabel);
        await tester.scrollUntilVisible(entry.hitTestable(), 250);
        await tester.pumpAndSettle();
        await tester.tap(entry);
        await tester.pumpAndSettle();
      }

      // 1. Alice schedules a session for today on the Plan screen.
      await useAccount('alice');
      await tester.tap(find.byKey(const Key('dashboard-nav-Plan')));
      await tester.pumpAndSettle();
      final planScroll = find
          .descendant(
            of: find.byKey(const Key('plan-overview-screen')),
            matching: find.byType(Scrollable),
          )
          .first;
      final scheduleButton = find.text('SCHEDULE WORKOUT');
      await tester.scrollUntilVisible(
        scheduleButton.hitTestable(),
        250,
        scrollable: planScroll,
      );
      await tester.pumpAndSettle();
      await tester.tap(scheduleButton);
      await tester.pumpAndSettle();
      expect(find.text('Schedule workout'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(backend.sessionsFor('alice'), hasLength(1));

      // 2. Log a workout linked to the scheduled session and verify Progress recalculates.
      final sessionId = backend.sessionsFor('alice').single['id'] as String;
      final loggedDate = backend.logWorkout(
        uid: 'alice',
        scheduledSessionId: sessionId,
        sets: [
          {'exerciseId': 'barbell-bench-press', 'repetitions': 5, 'loadKg': 80},
          {'exerciseId': 'barbell-back-squat', 'repetitions': 8, 'loadKg': 50},
        ],
      );
      expect(
        backend.sessionsFor('alice').single['completedWorkoutId'],
        isNotNull,
      );

      await tester.tap(find.byKey(const Key('dashboard-nav-Progress')));
      await tester.pumpAndSettle();
      final sessionsChart = find.byKey(const Key('progress-sessions-chart'));
      await Scrollable.ensureVisible(
        tester.element(sessionsChart),
        alignment: .5,
      );
      await tester.pumpAndSettle();
      await tester.tap(sessionsChart.hitTestable());
      await tester.pumpAndSettle();
      expect(find.text('1 session this week'), findsOneWidget);
      await tester.tap(find.byKey(const Key('progress-sessions-detail-close')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('progress-period-4')),
        -250,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('progress-screen')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(find.byKey(const Key('progress-period-4')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('progress-period-12')));
      await tester.pumpAndSettle();
      await openProgressHistory(tester);
      await tester.scrollUntilVisible(find.text('80 kg'), 250);
      expect(find.text('80 kg'), findsOneWidget);
      expect(
        backend.requestedProgressWeeks['alice'],
        containsAllInOrder([8, 4, 12]),
      );

      // 3. Connect Alice & Bob, share the summary, and confirm Bob reads it while Charlie cannot.
      await openFriends();
      await tester.tap(find.text('Add friend'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'bob');
      await tester.tap(find.text('Send request'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Bob'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Bob'), findsOneWidget);

      await useAccount('bob');
      await openFriends();
      await tester.scrollUntilVisible(
        find.text('Accept'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.ensureVisible(find.text('Accept'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Accept'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byTooltip('Remove Alice'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.byTooltip('Remove Alice'), findsOneWidget);

      await useAccount('alice');
      await openWorkoutDetail(loggedDate);
      await tester.tap(find.byKey(const Key('workout-share-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose a friend'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bob').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share summary'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Revoke access for Bob'), findsOneWidget);

      await useAccount('bob');
      await openFriends();
      await tester.scrollUntilVisible(
        find.text('Shared with you'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      final received = find.widgetWithText(ListTile, 'Alice').last;
      await tester.ensureVisible(received);
      await tester.pumpAndSettle();
      await tester.tap(received);
      await tester.pumpAndSettle();
      expect(find.text('Exercises: 2'), findsOneWidget);
      expect(find.text('Sets: 2'), findsOneWidget);
      expect(find.text('Repetitions: 13'), findsOneWidget);

      // Third-account isolation (Charlie sees neither Alice's progress nor her share).
      await useAccount('charlie');
      await tester.tap(find.byKey(const Key('dashboard-nav-Progress')));
      await tester.pumpAndSettle();
      await openProgressHistory(tester);
      await tester.scrollUntilVisible(
        find.textContaining('No completed workouts yet.'),
        250,
      );
      expect(find.textContaining('No completed workouts yet.'), findsOneWidget);
      await openFriends();
      await tester.scrollUntilVisible(
        find.text('No workout summaries shared with you.'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(
        find.text('No workout summaries shared with you.'),
        findsOneWidget,
      );

      // 4. Alice revokes Bob's share; Bob loses access immediately.
      await useAccount('alice');
      await openWorkoutDetail(loggedDate);
      await tester.tap(find.byKey(const Key('workout-share-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Revoke access for Bob'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Revoke access'));
      await tester.pumpAndSettle();
      expect(find.text('You haven’t shared this workout.'), findsOneWidget);

      await useAccount('bob');
      await openFriends();
      await tester.scrollUntilVisible(
        find.text('No workout summaries shared with you.'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(
        find.text('No workout summaries shared with you.'),
        findsOneWidget,
      );

      // 5. Alice edits the workout load (80 -> 100 kg), verifying Progress recalculates,
      // then deletes the workout, verifying history empties and session unlinks.
      await useAccount('alice');
      await openWorkoutDetail(loggedDate);
      await tester.tap(find.byKey(const Key('workout-edit-button')));
      await tester.pumpAndSettle();
      expect(find.text('EDIT WORKOUT'), findsOneWidget);
      await tester.tap(
        find
            .descendant(
              of: find.byType(BottomSheet),
              matching: find.byType(ListTile),
            )
            .first,
      );
      await tester.pumpAndSettle();
      final loadField = find.widgetWithText(
        TextField,
        'Load kg (blank for bodyweight)',
      );
      await tester.enterText(loadField, '100');
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('SAVE CHANGES'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('100 kg'), 250);
      expect(find.text('100 kg'), findsOneWidget);

      await openWorkoutDetail(loggedDate);
      await tester.tap(find.byKey(const Key('workout-delete-button')));
      await tester.pumpAndSettle();
      expect(find.text('Delete workout?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.textContaining('No completed workouts yet.'),
        250,
      );
      expect(find.textContaining('No completed workouts yet.'), findsOneWidget);
      expect(backend.sessionsFor('alice').single['completedWorkoutId'], isNull);

      // 6. Alice unfriends Bob; both accounts lose the connection.
      await openFriends();
      await tester.scrollUntilVisible(
        find.byTooltip('Remove Bob'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.ensureVisible(find.byTooltip('Remove Bob'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Remove Bob'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove friend'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Remove Bob'), findsNothing);

      await useAccount('bob');
      await openFriends();
      expect(find.byTooltip('Remove Alice'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}

class _SignedInAccount extends FakeAuthRepository {
  _SignedInAccount(this.uid);
  final String uid;

  @override
  AuthUser get currentUser => AuthUser(
    uid: uid,
    email: '$uid@example.com',
    displayName: _WholeProductBackend.displayName(uid),
  );

  @override
  Stream<AuthUser?> authStateChanges() => Stream.value(currentUser);
}

class _WholeProductBackend {
  final Map<String, List<Map<String, dynamic>>> _sessions = {};
  final Map<String, List<Map<String, dynamic>>> _workouts = {};
  final Map<String, List<int>> requestedProgressWeeks = {};
  bool _pendingFriend = false;
  bool _friends = false;
  String? _sharedWorkoutId;
  int _counter = 0;

  static String displayName(String uid) => switch (uid) {
    'alice' => 'Alice',
    'bob' => 'Bob',
    _ => 'Charlie',
  };

  List<Map<String, dynamic>> sessionsFor(String uid) =>
      _sessions.putIfAbsent(uid, () => []);

  List<Map<String, dynamic>> workoutsFor(String uid) =>
      _workouts.putIfAbsent(uid, () => []);

  void createSession(
    String uid,
    DateTime localStart,
    String versionId,
    int reminderMinutes,
  ) {
    final id = 'session-${++_counter}';
    sessionsFor(uid).add({
      'id': id,
      'localStart': localStart.toIso8601String(),
      'programVersionId': versionId,
      'reminderLeadMinutes': reminderMinutes,
      'completedWorkoutId': null,
      'cancelledAtUtc': null,
    });
  }

  String logWorkout({
    required String uid,
    required String scheduledSessionId,
    required List<Map<String, dynamic>> sets,
  }) {
    final now = DateTime.now().toUtc();
    final id = 'workout-${++_counter}';
    workoutsFor(uid).add({
      'id': id,
      'performedAtUtc': now.toIso8601String(),
      'programVersionId': 'version-1',
      'scheduledSessionId': scheduledSessionId,
      'sets': sets,
    });
    for (final session in sessionsFor(uid)) {
      if (session['id'] == scheduledSessionId) {
        session['completedWorkoutId'] = id;
      }
    }
    return '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  void updateWorkout(String uid, String workoutId, Map<String, Object?> body) {
    final list = workoutsFor(uid);
    final index = list.indexWhere((item) => item['id'] == workoutId);
    if (index == -1) return;
    list[index] = {
      ...list[index],
      'performedAtUtc': body['performedAtUtc'],
      'programVersionId': body['programVersionId'],
      'sets': (body['sets'] as List)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList(),
    };
  }

  void deleteWorkout(String uid, String workoutId) {
    workoutsFor(uid).removeWhere((item) => item['id'] == workoutId);
    for (final session in sessionsFor(uid)) {
      if (session['completedWorkoutId'] == workoutId) {
        session['completedWorkoutId'] = null;
      }
    }
    if (_sharedWorkoutId == workoutId) {
      _sharedWorkoutId = null;
    }
  }

  ProgressData progressFor(String uid, int weeks) {
    requestedProgressWeeks.putIfAbsent(uid, () => []).add(weeks);
    final workouts = workoutsFor(uid);
    var totalVolume = 0.0;
    var chestSets = 0;
    var legSets = 0;
    double? benchBestKg;
    int? benchBestReps;
    final history = <WorkoutHistory>[];

    for (final workout in workouts) {
      final sets = (workout['sets'] as List)
          .map((raw) => Map<String, dynamic>.from(raw as Map))
          .toList();
      final historySets = <WorkoutHistorySet>[];
      for (final set in sets) {
        final exerciseId = set['exerciseId'] as String;
        final reps = (set['repetitions'] as num).toInt();
        final load = (set['loadKg'] as num?)?.toDouble();
        if (load != null) totalVolume += reps * load;
        if (exerciseId == 'barbell-bench-press') {
          chestSets++;
          if (load != null && (benchBestKg == null || load > benchBestKg)) {
            benchBestKg = load;
          }
          if (benchBestReps == null || reps > benchBestReps) {
            benchBestReps = reps;
          }
        } else if (exerciseId == 'barbell-back-squat') {
          legSets++;
        }
        historySets.add(WorkoutHistorySet(exerciseId, reps, load));
      }
      history.add(
        WorkoutHistory(
          DateTime.parse(workout['performedAtUtc'] as String),
          historySets,
          id: workout['id'] as String,
          programVersionId: workout['programVersionId'] as String?,
        ),
      );
    }

    final today = DateTime.now().toUtc();
    return ProgressData(
      weeks: [
        for (var i = 0; i < weeks; i++)
          ProgressWeek(
            i == weeks - 1 ? workouts.length : 0,
            i == weeks - 1 ? totalVolume : 0,
            startDate: today.subtract(Duration(days: 7 * (weeks - i - 1))),
          ),
      ],
      muscles: [
        const MuscleCount('Back', 0),
        MuscleCount('Chest', chestSets),
        const MuscleCount('Shoulders', 0),
        const MuscleCount('Arms', 0),
        const MuscleCount('Core', 0),
        MuscleCount('Legs', legSets),
      ],
      metrics: [
        if (benchBestKg != null || benchBestReps != null)
          ExerciseMetric(
            'Bench Press',
            [
              for (var i = 0; i < weeks; i++)
                i == weeks - 1 ? benchBestKg : null,
            ],
            exerciseId: 'barbell-bench-press',
            weeklyBestRepetitions: [
              for (var i = 0; i < weeks; i++)
                i == weeks - 1 ? benchBestReps : null,
            ],
            bestLoadKg: benchBestKg,
            bestRepetitions: benchBestReps,
          ),
      ],
      history: history,
    );
  }
}

class _AccountProfileRepository extends ProfileRepository {
  _AccountProfileRepository(this.backend, this.uid) : super(Dio());
  final _WholeProductBackend backend;
  final String uid;

  @override
  Future<Map<String, dynamic>> load() async => {
    'displayName': _WholeProductBackend.displayName(uid),
    'displayTimezone': 'UTC',
    'allowFriendRequests': true,
    'allowWorkoutSharing': true,
    'workoutRemindersEnabled': false,
    'defaultReminderLeadMinutes': 0,
  };
}

class _AccountPlanRepository extends FakePlanRepository {
  _AccountPlanRepository(this.backend, this.uid);
  final _WholeProductBackend backend;
  final String uid;

  @override
  Future<List<ScheduledSession>> sessions(DateTime from, DateTime to) async =>
      backend.sessionsFor(uid).map(scheduledSessionFromJson).toList();

  @override
  Future<List<PlanProgramChoice>> programs() async => const [
    PlanProgramChoice(versionId: 'version-1', name: 'Full Body Foundation'),
  ];

  @override
  Future<TrainingProgram> version(String id) async => trainingProgramFromApi({
    'id': id,
    'name': 'Full Body Foundation',
    'exercises': [
      {
        'exerciseId': 'barbell-bench-press',
        'exerciseName': 'Bench Press',
        'targetSets': 1,
        'targetReps': 5,
        'targetLoadKg': 80,
      },
    ],
  }, versionId: id);

  @override
  Future<DateTime> create(
    DateTime localStart,
    String versionId,
    int reminderMinutes,
  ) async {
    backend.createSession(uid, localStart, versionId, reminderMinutes);
    return localStart;
  }

  @override
  Future<bool> registerReminders() async => true;
}

class _AccountProgressRepository extends FakeProgressRepository {
  _AccountProgressRepository(this.backend, this.uid);
  final _WholeProductBackend backend;
  final String uid;

  @override
  Future<ProgressData> load({int weeks = 8}) async =>
      backend.progressFor(uid, weeks);
}

class _AccountWorkoutRepository extends FakeWorkoutRepository {
  _AccountWorkoutRepository(this.backend, this.uid, super.local);
  final _WholeProductBackend backend;
  @override
  final String uid;

  @override
  Future<Map<String, dynamic>> workout(String id) async =>
      backend.workoutsFor(uid).firstWhere((item) => item['id'] == id);

  @override
  Future<void> finish({
    required String draftId,
    required Map<String, Object?> body,
    String? workoutId,
  }) async {
    if (workoutId != null) {
      backend.updateWorkout(uid, workoutId, body);
    }
  }

  @override
  Future<void> deleteWorkout(String id) async {
    backend.deleteWorkout(uid, id);
  }
}

class _AccountFriendRepository extends FriendSharingRepository {
  _AccountFriendRepository(this.backend, this.uid) : super(Dio());
  final _WholeProductBackend backend;
  final String uid;

  @override
  Future<List<FriendConnection>> friends() async {
    if (uid == 'charlie') return const [];
    if (!backend._pendingFriend && !backend._friends) return const [];
    final alice = uid == 'alice';
    return [
      FriendConnection(
        'connection-1',
        alice ? 'bob' : 'alice',
        alice ? 'Bob' : 'Alice',
        backend._friends
            ? FriendStatus.friend
            : alice
            ? FriendStatus.outgoing
            : FriendStatus.incoming,
      ),
    ];
  }

  @override
  Future<void> sendRequest(String friendCode) async {
    expect((uid, friendCode), ('alice', 'bob'));
    backend._pendingFriend = true;
  }

  @override
  Future<void> respond(String id, {required bool accept}) async {
    expect((uid, id, accept), ('bob', 'connection-1', true));
    backend._pendingFriend = false;
    backend._friends = true;
  }

  @override
  Future<void> removeConnection(String id) async {
    backend._pendingFriend = false;
    backend._friends = false;
    backend._sharedWorkoutId = null;
  }

  @override
  Future<WorkoutSharing> workoutSharing(String workoutId) async =>
      WorkoutSharing(true, [
        if (backend._sharedWorkoutId == workoutId)
          const WorkoutShareRecipient('share-1', 'bob', 'Bob'),
      ]);

  @override
  Future<void> shareWorkout(String workoutId, String recipientUid) async {
    expect((uid, recipientUid), ('alice', 'bob'));
    backend._sharedWorkoutId = workoutId;
  }

  @override
  Future<void> revokeShare(String workoutId, String shareId) async {
    expect((uid, shareId), ('alice', 'share-1'));
    backend._sharedWorkoutId = null;
  }

  SharedWorkout? _summary() {
    final sharedId = backend._sharedWorkoutId;
    if (uid != 'bob' || !backend._friends || sharedId == null) return null;
    final workout = backend
        .workoutsFor('alice')
        .where((w) => w['id'] == sharedId)
        .firstOrNull;
    if (workout == null) return null;
    final sets = (workout['sets'] as List)
        .map((raw) => Map<String, dynamic>.from(raw as Map))
        .toList();
    final exercises = sets.map((s) => s['exerciseId'] as String).toSet().length;
    final totalReps = sets.fold<int>(
      0,
      (sum, s) => sum + (s['repetitions'] as num).toInt(),
    );
    return SharedWorkout(
      id: 'share-1',
      ownerName: 'Alice',
      performedAt: DateTime.parse(workout['performedAtUtc'] as String),
      exerciseCount: exercises,
      setCount: sets.length,
      totalRepetitions: totalReps,
    );
  }

  @override
  Future<List<SharedWorkout>> receivedWorkouts() async {
    final summary = _summary();
    return summary == null ? const [] : [summary];
  }

  @override
  Future<SharedWorkout> receivedWorkout(String shareId) async {
    final summary = _summary();
    if (summary == null) throw StateError('Share not found');
    return summary;
  }
}
