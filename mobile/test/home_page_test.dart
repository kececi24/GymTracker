import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/storage/local_workout_repository.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/core/widgets/muscle_map.dart';
import 'package:gymtracker/features/auth/auth_providers.dart';
import 'package:gymtracker/features/auth/domain/auth_models.dart';
import 'package:gymtracker/features/auth/domain/auth_repository.dart';
import 'package:gymtracker/features/home/presentation/home_page.dart';
import 'package:gymtracker/features/profile/data/profile_repository.dart';
import 'package:gymtracker/features/progress/data/progress_repository.dart';
import 'package:gymtracker/features/progress/domain/home_summary_models.dart';
import 'package:gymtracker/features/workouts/data/workout_repository.dart';
import 'package:gymtracker/features/workouts/domain/training_programs.dart';

import 'support/home_fixtures.dart';
import 'support/test_harness.dart';

class _SwitchableAuthRepository implements AuthRepository {
  _SwitchableAuthRepository(this._currentUser);

  final _controller = StreamController<AuthUser?>.broadcast();
  AuthUser? _currentUser;

  void emitUser(AuthUser? user) {
    _currentUser = user;
    _controller.add(user);
  }

  void dispose() => _controller.close();

  @override
  AuthUser? get currentUser => _currentUser;

  @override
  Stream<AuthUser?> authStateChanges() async* {
    yield _currentUser;
    yield* _controller.stream;
  }

  @override
  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  }) async => _currentUser!;

  @override
  Future<AuthUser> registerWithEmail({
    required String displayName,
    required String email,
    required String password,
  }) async => _currentUser!;

  @override
  Future<AuthUser> signInWithGoogle() async => _currentUser!;

  @override
  Future<void> sendEmailVerification() async {}

  @override
  Future<AuthUser?> reloadCurrentUser() async => _currentUser;

  @override
  Future<DateTime> sendPasswordResetEmail({required String email}) async =>
      DateTime.now().add(const Duration(seconds: 60));

  @override
  Future<String> reauthenticateWithPassword({required String password}) async =>
      'test-reauth-token';

  @override
  Future<String> reauthenticateWithGoogle() async => 'test-google-reauth-token';

  @override
  Future<void> signOut() async => emitUser(null);
}

void main() {
  testWidgets(
    'HomePage navigates to expanded map, refreshes updates, responds to invites, and clears on account switch',
    (tester) async {
      tester.platformDispatcher.localeTestValue = const Locale('tr', 'TR');
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);
      final authRepo = _SwitchableAuthRepository(
        const AuthUser(
          uid: 'user-a',
          email: 'a@example.com',
          displayName: 'Efe',
        ),
      );
      addTearDown(authRepo.dispose);

      final progressRepo = FakeProgressRepository(summary: sampleHomeSummary);
      final profileRepo = FakeProfileRepository(
        profile: {
          'displayName': 'Efe Aytemur',
          'sex': 'male',
          'heightCm': 180,
          'weightKg': 78,
        },
      );
      final homeKey = GlobalKey<HomePageState>();
      String? startedSessionId;
      TrainingProgram? startedProgram;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(authRepo),
            progressRepositoryProvider.overrideWithValue(progressRepo),
            profileRepositoryProvider.overrideWithValue(profileRepo),
            inMemoryWorkoutDatabaseOverride(),
            workoutRepositoryProvider.overrideWith(
              (ref) => FakeWorkoutRepository(
                ref.watch(localWorkoutRepositoryProvider),
              ),
            ),
          ],
          child: MaterialApp(
            theme: buildGymTheme(Brightness.light),
            darkTheme: buildGymTheme(Brightness.dark),
            themeMode: ThemeMode.dark,
            home: HomePage(
              key: homeKey,
              onStartScheduled: (program, sessionId) {
                startedProgram = program;
                startedSessionId = sessionId;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('EFE'), findsOneWidget);

      // The expanded map uses the signed-in user's saved profile view.
      await revealHomeMap(tester);
      await tester.tap(find.byKey(const Key('muscle-map-preview')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('muscle-map-screen')), findsOneWidget);
      expect(find.byType(MuscleMap), findsOneWidget);
      expect(find.text('Efe'), findsOneWidget);
      expect(find.text('Efe Aytemur'), findsNothing);
      expect(find.text('180 cm'), findsOneWidget);
      expect(find.text('78 kg'), findsOneWidget);
      expect(
        tester.widget<MuscleMap>(find.byType(MuscleMap)).gender,
        BodyGender.male,
      );
      expect(find.byKey(const Key('muscle-map-control-male')), findsNothing);
      expect(find.byKey(const Key('muscle-map-control-female')), findsNothing);

      await tester.tap(find.byKey(const Key('muscle-map-back')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('home-screen')), findsOneWidget);
      expect(
        tester
            .widget<MuscleMap>(find.byKey(const Key('home-muscle-map-front')))
            .gender,
        BodyGender.male,
      );
      expect(
        tester
            .widget<MuscleMap>(find.byKey(const Key('home-muscle-map-back')))
            .gender,
        BodyGender.male,
      );

      await returnHomeToTop(tester);
      // Accept pending joint workout invite and start today's scheduled workout.
      final inviteAccept = find.byKey(const Key('home-invite-accept-inv-1'));
      await tester.scrollUntilVisible(
        inviteAccept,
        200,
        scrollable: find.byType(Scrollable),
      );
      await tester.ensureVisible(inviteAccept);
      await tester.pumpAndSettle();
      await tester.tap(inviteAccept);
      await tester.pumpAndSettle();
      expect(progressRepo.invitationResponses, contains(('inv-1', 'accepted')));

      final startWorkout = find.byKey(const Key('home-start-workout'));
      await tester.scrollUntilVisible(
        startWorkout,
        200,
        scrollable: find.byType(Scrollable),
      );
      await tester.ensureVisible(startWorkout);
      await tester.pumpAndSettle();
      await tester.tap(startWorkout);
      await tester.pumpAndSettle();
      expect(startedSessionId, 'session-1');
      _expectProgram(startedProgram!, id: 'prog-1', category: 'Scheduled');

      // Refreshing after a profile edit updates both maps and the expanded view.
      profileRepo.profile = {
        'displayName': 'Efe Aytemur',
        'sex': 'female',
        'heightCm': 181,
        'weightKg': 77.5,
      };
      await homeKey.currentState!.refresh();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('muscle-map-preview')),
        -300,
        scrollable: find.byType(Scrollable),
      );
      await tester.ensureVisible(find.byKey(const Key('muscle-map-preview')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<MuscleMap>(find.byKey(const Key('home-muscle-map-front')))
            .gender,
        BodyGender.female,
      );
      await revealHomeMap(tester);
      await tester.tap(find.byKey(const Key('muscle-map-preview')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<MuscleMap>(find.byType(MuscleMap)).gender,
        BodyGender.female,
      );
      expect(find.text('181 cm'), findsOneWidget);
      expect(find.text('77.5 kg'), findsOneWidget);
      await tester.tap(find.byKey(const Key('muscle-map-back')));
      await tester.pumpAndSettle();

      // Switching signed-in account clears prior user's profile and loads the new account (including saved sex).
      profileRepo.profile = {'displayName': 'Deniz', 'sex': 'male'};
      progressRepo.summary = null;
      progressRepo.bodyMap = sampleRestingMap;
      authRepo.emitUser(
        const AuthUser(
          uid: 'user-b',
          email: 'b@example.com',
          displayName: 'Deniz',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('DENIZ'), findsOneWidget);
      expect(find.text('EFE'), findsNothing);
      expect(
        tester
            .widget<MuscleMap>(find.byKey(const Key('home-muscle-map-front')))
            .gender,
        BodyGender.male,
      );
      expect(
        tester
            .widget<MuscleMap>(find.byKey(const Key('home-muscle-map-back')))
            .gender,
        BodyGender.male,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Home refreshes at local midnight and after resuming on a new day',
    (tester) async {
      var now = DateTime(2026, 12, 6, 23, 59, 55);
      final profile = FakeProfileRepository();
      await _pumpPage(tester, HomePage(now: () => now), profile: profile);

      final date = find.byKey(const Key('home-date-label'));
      expect(tester.widget<Text>(date).data, 'Sunday, December 6');
      profile.profile = const {'displayName': 'Midnight'};
      now = DateTime(2026, 12, 7, 0, 0, 1);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(date).data, 'Monday, December 7');
      expect(find.text('MIDNIGHT'), findsOneWidget);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      profile.profile = const {'displayName': 'Resumed'};
      now = DateTime(2026, 12, 8, 12);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(date).data, 'Tuesday, December 8');
      expect(find.text('RESUMED'), findsOneWidget);
    },
  );

  testWidgets(
    'Home starts an active program and opens Workouts for incomplete sessions',
    (tester) async {
      final progress = FakeProgressRepository(
        summary: _summaryWithSession(
          HomeTodaySession(
            source: 'recent_program',
            programName: sampleHomeSummary.todaySession!.programName,
            programVersionId: 'ver-1',
            exercises: sampleHomeSummary.todaySession!.exercises,
          ),
        ),
      );
      final key = GlobalKey<HomePageState>();
      final started = <TrainingProgram>[];
      var openedWorkouts = 0;
      await _pumpPage(
        tester,
        HomePage(
          key: key,
          onStartProgram: started.add,
          onStartScheduled: (_, _) => fail('No scheduled session to start'),
          onOpenWorkouts: () => openedWorkouts++,
        ),
        progress: progress,
      );

      final start = find.byKey(const Key('home-start-workout'));
      await tester.scrollUntilVisible(start, 200);
      await tester.ensureVisible(start);
      await tester.pumpAndSettle();
      await tester.tap(start);
      _expectProgram(started.single, id: 'ver-1', category: 'My Program');

      progress.summary = _summaryWithSession(
        HomeTodaySession(
          source: 'scheduled',
          programName: 'Missing session ID',
          exercises: sampleHomeSummary.todaySession!.exercises,
        ),
      );
      await key.currentState!.refresh();
      await tester.pumpAndSettle();
      await tester.ensureVisible(start);
      await tester.tap(start);
      expect(openedWorkouts, 1);
      expect(started, hasLength(1));
    },
  );
}

void _expectProgram(
  TrainingProgram program, {
  required String id,
  required String category,
}) {
  expect(program.id, id);
  expect(program.name, 'Upper Power');
  expect(program.category, category);
  expect(program.description, isEmpty);
  expect(program.versionId, 'ver-1');
  expect(program.moves, ['Barbell Bench Press', 'Pull-Up']);
  expect(program.exerciseIds, ['barbell-bench-press', 'pull-up']);
  expect(program.targetSets, [4, 3]);
  expect(program.targetReps, [8, 10]);
  expect(program.targetLoads, [80, null]);
  expect(program.accent, const Color(0xFFFF3D00));
}

HomeSummaryData _summaryWithSession(HomeTodaySession session) =>
    HomeSummaryData(
      bodyMap: sampleActiveMap,
      todaySession: session,
      weeklySummary: sampleHomeSummary.weeklySummary,
      consistency: sampleHomeSummary.consistency,
      pendingInvitations: const [],
    );

Future<void> _pumpPage(
  WidgetTester tester,
  HomePage page, {
  FakeProgressRepository? progress,
  FakeProfileRepository? profile,
}) async {
  final auth = _SwitchableAuthRepository(
    const AuthUser(uid: 'user-a', email: 'a@example.com', displayName: 'Efe'),
  );
  addTearDown(auth.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        progressRepositoryProvider.overrideWithValue(
          progress ?? FakeProgressRepository(summary: sampleHomeSummary),
        ),
        profileRepositoryProvider.overrideWithValue(
          profile ?? FakeProfileRepository(),
        ),
        inMemoryWorkoutDatabaseOverride(),
        workoutRepositoryProvider.overrideWith(
          (ref) =>
              FakeWorkoutRepository(ref.watch(localWorkoutRepositoryProvider)),
        ),
      ],
      child: MaterialApp(theme: buildGymTheme(Brightness.dark), home: page),
    ),
  );
  await tester.pumpAndSettle();
}
