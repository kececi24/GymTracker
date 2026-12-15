import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:gymtracker/core/storage/local_workout_repository.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/core/widgets/muscle_map.dart';
import 'package:gymtracker/features/auth/auth_repository.dart';
import 'package:gymtracker/features/dashboard/presentation/home_tab.dart';
import 'package:gymtracker/features/dashboard/presentation/muscle_map_screen.dart';
import 'package:gymtracker/features/dashboard/presentation/widgets/body_map_visual.dart';
import 'package:gymtracker/features/dashboard/presentation/widgets/dashboard_components.dart';
import 'package:gymtracker/features/dashboard/presentation/widgets/home_bento_cards.dart';
import 'package:gymtracker/features/history/progress_repository.dart';
import 'package:gymtracker/features/home/home_page.dart';
import 'package:gymtracker/features/profile/profile_repository.dart';
import 'package:gymtracker/features/workouts/workout_repository.dart';

import 'support/test_harness.dart';

const _sampleActiveMap = BodyMapData(
  hasWorkoutHistory: true,
  groups: [
    BodyMapGroup('Back', 0, 'rest'),
    BodyMapGroup('Chest', 4, 'low'),
    BodyMapGroup('Shoulders', 8, 'building'),
    BodyMapGroup('Arms', 12, 'strong'),
    BodyMapGroup('Core', 0, 'rest'),
    BodyMapGroup('Legs', 6, 'building'),
  ],
);

const _sampleStartingMap = BodyMapData(
  hasWorkoutHistory: false,
  groups: [
    BodyMapGroup('Back', 0, 'starting'),
    BodyMapGroup('Chest', 0, 'starting'),
    BodyMapGroup('Shoulders', 0, 'starting'),
    BodyMapGroup('Arms', 0, 'starting'),
    BodyMapGroup('Core', 0, 'starting'),
    BodyMapGroup('Legs', 0, 'starting'),
  ],
);

const _sampleRestingMap = BodyMapData(
  hasWorkoutHistory: true,
  groups: [
    BodyMapGroup('Back', 0, 'rest'),
    BodyMapGroup('Chest', 0, 'rest'),
    BodyMapGroup('Shoulders', 0, 'rest'),
    BodyMapGroup('Arms', 0, 'rest'),
    BodyMapGroup('Core', 0, 'rest'),
    BodyMapGroup('Legs', 0, 'rest'),
  ],
);

final _sampleHomeSummary = HomeSummaryData(
  bodyMap: _sampleActiveMap,
  todaySession: const HomeTodaySession(
    source: 'scheduled',
    sessionId: 'session-1',
    programId: 'prog-1',
    programVersionId: 'ver-1',
    programName: 'Upper Power',
    localStart: '2026-12-06T18:30:00',
    exercises: [
      HomePlannedExercise(
        exerciseId: 'barbell-bench-press',
        exerciseName: 'Barbell Bench Press',
        targetSets: 4,
        targetReps: 8,
        targetLoadKg: 80,
      ),
      HomePlannedExercise(
        exerciseId: 'pull-up',
        exerciseName: 'Pull-Up',
        targetSets: 3,
        targetReps: 10,
      ),
    ],
  ),
  weeklySummary: const HomeWeeklySummary(
    sessions: 3,
    previousSessions: 2,
    totalSets: 30,
    previousTotalSets: 24,
    totalReps: 260,
    previousTotalReps: 220,
    volumeKg: 12400,
    previousVolumeKg: 11000,
    bodyweightReps: 40,
    previousBodyweightReps: 30,
    dailyActivity: [
      HomeDailyActivity(
        label: 'M',
        sets: 12,
        reps: 96,
        sessions: 1,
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
        sets: 10,
        reps: 88,
        sessions: 1,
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
        sets: 1,
        reps: 10,
        sessions: 1,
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
    weeklyVolumeTrend: [6000, 7200, 8100, 9000, 9500, 10200, 11000, 12400],
    weeklyBodyweightTrend: [10, 20, 25, 30, 30, 35, 30, 40],
  ),
  consistency: HomeConsistency(
    currentStreakDays: 3,
    bestStreakDays: 9,
    sessionsLast30Days: 14,
    sessionsThisWeek: 3,
    sessionsLastWeek: 2,
    last30Days: List<bool>.generate(30, (i) => i.isEven),
  ),
  pendingInvitations: [
    HomePendingInvitation(
      invitationId: 'inv-1',
      sessionId: 'sess-9',
      ownerUid: 'friend-1',
      ownerDisplayName: 'Can',
      programName: 'Leg Day',
      startAtUtc: DateTime.utc(2026, 12, 7, 15, 0),
      displayTimezone: 'UTC',
    ),
  ],
);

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
  test('BodyMapVisual maps statuses to expected colors and leaves decorative paths unmapped', () {
    final startingColors = BodyMapVisual.colors(_sampleStartingMap);
    expect(startingColors['chest'], BodyMapVisual.red);
    expect(startingColors['quadriceps'], BodyMapVisual.red);
    expect(startingColors['upper-back'], BodyMapVisual.red);

    final restingColors = BodyMapVisual.colors(_sampleRestingMap);
    expect(restingColors['chest'], BodyMapVisual.rest);
    expect(restingColors['abs'], BodyMapVisual.rest);

    final activeColors = BodyMapVisual.colors(_sampleActiveMap);
    expect(activeColors['trapezius'], BodyMapVisual.rest);
    expect(activeColors['chest'], BodyMapVisual.red);
    expect(activeColors['deltoids'], BodyMapVisual.yellow);
    expect(activeColors['biceps'], BodyMapVisual.green);
    expect(activeColors['triceps'], BodyMapVisual.green);
    expect(activeColors['forearm'], BodyMapVisual.green);
    expect(activeColors['abs'], BodyMapVisual.rest);
    expect(activeColors['quadriceps'], BodyMapVisual.yellow);

    for (final decorative in const [
      'head',
      'hair',
      'neck',
      'knees',
      'hands',
      'ankles',
      'feet',
    ]) {
      expect(activeColors.containsKey(decorative), isFalse);
    }
  });

  test('muscleFocusNudge reports untouched groups and balanced training', () {
    expect(
      muscleFocusNudge(_sampleStartingMap),
      'Log your first workout to light up your weekly muscle map.',
    );
    expect(
      muscleFocusNudge(_sampleActiveMap),
      'Back and Core are still at 0 sets this week.',
    );
  });

  test('calculateWorkoutStreak counts consecutive local workout days', () {
    final now = DateTime(2026, 12, 6, 18, 0);
    expect(calculateWorkoutStreak(const [], now: now), 0);

    final threeDaysToday = [
      WorkoutHistory(DateTime(2026, 12, 6, 9, 0).toUtc(), const []),
      WorkoutHistory(DateTime(2026, 12, 5, 19, 0).toUtc(), const []),
      WorkoutHistory(DateTime(2026, 12, 4, 10, 0).toUtc(), const []),
    ];
    expect(calculateWorkoutStreak(threeDaysToday, now: now), 3);

    final twoDaysEndingYesterday = [
      WorkoutHistory(DateTime(2026, 12, 5, 19, 0).toUtc(), const []),
      WorkoutHistory(DateTime(2026, 12, 4, 10, 0).toUtc(), const []),
      WorkoutHistory(DateTime(2026, 12, 2, 10, 0).toUtc(), const []),
    ];
    expect(calculateWorkoutStreak(twoDaysEndingYesterday, now: now), 2);

    final staleHistory = [
      WorkoutHistory(DateTime(2026, 12, 3, 10, 0).toUtc(), const []),
    ];
    expect(calculateWorkoutStreak(staleHistory, now: now), 0);
  });

  testWidgets(
    'home displays real Bento cards, smart banners, and real WeekActivityChart',
    (tester) async {
      await _pumpHome(
        tester,
        now: DateTime(2026, 12, 6, 12, 0),
        summary: _sampleHomeSummary,
        pendingSyncCount: 2,
      );

      expect(find.text('GYMTRACKER'), findsOneWidget);
      expect(find.text('AHMET'), findsOneWidget);
      expect(find.text('Sunday, December 6'), findsOneWidget);
      expect(find.text('DAY 3 · Sun Dec 6'), findsNothing);
      expect(find.byType(MuscleMap), findsNWidgets(2));
      final frontMap = tester.widget<MuscleMap>(
        find.byKey(const Key('home-muscle-map-front')),
      );
      final backMap = tester.widget<MuscleMap>(
        find.byKey(const Key('home-muscle-map-back')),
      );
      expect(frontMap.side, BodySide.front);
      expect(backMap.side, BodySide.back);
      expect(frontMap.gender, BodyGender.male);
      expect(backMap.gender, BodyGender.male);
      final frontRect = tester.getRect(
        find.byKey(const Key('home-muscle-map-front')),
      );
      final backRect = tester.getRect(
        find.byKey(const Key('home-muscle-map-back')),
      );
      expect(frontRect.top, closeTo(backRect.top, 0.5));
      expect(frontRect.height, closeTo(backRect.height, 0.5));
      expect(frontRect.height, closeTo(405.12, 1.0));
      expect(frontRect.right, lessThan(backRect.left));
      expect(find.byKey(const Key('morph-toggle')), findsNothing);
      expect(find.text('SAMPLE PREVIEW'), findsNothing);

      await tester.scrollUntilVisible(
        find.byKey(const Key('home-offline-sync-banner')),
        200,
        scrollable: find.byType(Scrollable),
      );
      expect(find.text('2 workouts waiting to sync'), findsOneWidget);
      expect(find.byKey(const Key('home-joint-invite-inv-1')), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('today-workout-card')),
        200,
        scrollable: find.byType(Scrollable),
      );
      expect(find.text('Upper Power'), findsOneWidget);
      expect(find.text('Barbell Bench Press'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('muscle-focus-nudge')),
        200,
        scrollable: find.byType(Scrollable),
      );
      expect(
        find.text('Back and Core are still at 0 sets this week.'),
        findsOneWidget,
      );

      await tester.scrollUntilVisible(
        find.byKey(const Key('home-volume-card')),
        200,
        scrollable: find.byType(Scrollable),
      );
      expect(find.byKey(const Key('home-kpi-card')), findsOneWidget);
      expect(find.text('12.4k'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('home-week-activity-card')),
        200,
        scrollable: find.byType(Scrollable),
      );
      final chart = tester.widget<WeekActivityChart>(
        find.byType(WeekActivityChart),
      );
      expect(chart.highlightIndex, 6);
      expect(chart.activity.first.percent, 100);
      expect(chart.activity[4].percent, 12.0);

      await tester.scrollUntilVisible(
        find.byKey(const Key('home-consistency-card')),
        250,
        scrollable: find.byType(Scrollable),
      );
      expect(find.text('3 day streak'), findsOneWidget);
      expect(find.text('BEST: 9'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'home shows neutral MuscleMap with unavailable message on API failure',
    (tester) async {
      await _pumpHome(
        tester,
        bodyMap: null,
        bodyMapUnavailable: true,
        summary: null,
        summaryUnavailable: true,
        streak: null,
        now: DateTime(2026, 12, 6, 12, 0),
      );

      expect(find.text('Sunday, December 6'), findsOneWidget);
      expect(find.text('TODAY · Sun Dec 6'), findsNothing);
      expect(find.text('Muscle map unavailable'), findsOneWidget);
      final maps = tester
          .widgetList<MuscleMap>(find.byType(MuscleMap))
          .toList();
      expect(maps, hasLength(2));
      expect(maps.map((m) => m.side), [BodySide.front, BodySide.back]);
      for (final map in maps) {
        expect(map.colorsBySlug, isEmpty);
        expect(map.setsBySlug, isEmpty);
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'home date label formats full weekday and month accurately across weekdays and long month names',
    (tester) async {
      await _pumpHome(
        tester,
        now: DateTime(2026, 12, 14, 12, 0),
        summary: _sampleHomeSummary,
      );
      expect(find.byKey(const Key('home-date-label')), findsOneWidget);
      expect(find.text('Monday, December 14'), findsOneWidget);

      await _pumpHome(
        tester,
        size: const Size(320, 568),
        now: DateTime(2026, 9, 30, 12, 0),
        summary: _sampleHomeSummary,
      );
      expect(find.text('Wednesday, September 30'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('map entry points retain navigation callbacks', (tester) async {
    var opens = 0;
    await _pumpHome(tester, onOpenMuscleMap: () => opens++);
    await tester.tap(find.byKey(const Key('muscle-map-preview')));
    await tester.pump();
    expect(opens, 1);

    final card = find.byKey(const Key('muscle-focus-card'));
    await tester.scrollUntilVisible(
      card,
      200,
      scrollable: find.byType(Scrollable),
    );
    await tester.tap(card);
    await tester.pump();
    expect(opens, 2);
  });

  testWidgets('home shows the supplied body map view without gender controls', (
    tester,
  ) async {
    var opens = 0;
    await _pumpHome(
      tester,
      onOpenMuscleMap: () => opens++,
      bodyGender: BodyGender.female,
    );

    MuscleMap frontMap() => tester.widget<MuscleMap>(
      find.byKey(const Key('home-muscle-map-front')),
    );
    MuscleMap backMap() =>
        tester.widget<MuscleMap>(find.byKey(const Key('home-muscle-map-back')));

    expect(frontMap().gender, BodyGender.female);
    expect(backMap().gender, BodyGender.female);
    expect(opens, 0);
    expect(find.byKey(const Key('home-muscle-map-gender-male')), findsNothing);
    expect(find.byKey(const Key('home-muscle-map-gender-female')), findsNothing);

    final femaleFrontRect = tester.getRect(
      find.byKey(const Key('home-muscle-map-front')),
    );
    final femaleBackRect = tester.getRect(
      find.byKey(const Key('home-muscle-map-back')),
    );
    expect(femaleFrontRect.top, closeTo(femaleBackRect.top, 0.5));
    expect(femaleFrontRect.height, closeTo(femaleBackRect.height, 0.5));
    expect(femaleFrontRect.height, closeTo(405.12, 1.0));
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'home has no overflow at 320x568 with SafeArea inset in ${brightness.name} mode',
      (tester) async {
        await _pumpHome(
          tester,
          brightness: brightness,
          size: const Size(320, 568),
          topInset: 48,
          summary: _sampleHomeSummary,
          pendingSyncCount: 1,
        );
        expect(tester.takeException(), isNull);
        await tester.drag(
          find.byKey(const Key('home-screen')),
          const Offset(0, -600),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'expanded muscle map has no overflow at 320x568 in ${brightness.name} mode',
      (tester) async {
        await _pumpExpandedMap(
          tester,
          brightness: brightness,
          size: const Size(320, 568),
          data: _sampleActiveMap,
        );
        expect(find.byType(MuscleMap), findsOneWidget);
        expect(find.text('Start / Low'), findsOneWidget);
        expect(find.text('Rest'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'expanded muscle map keeps its supplied view while switching sides',
    (tester) async {
      await _pumpExpandedMap(
        tester,
        data: _sampleActiveMap,
        bodyGender: BodyGender.female,
      );

      MuscleMap currentMap() =>
          tester.widget<MuscleMap>(find.byType(MuscleMap));
      expect(currentMap().side, BodySide.front);
      expect(currentMap().gender, BodyGender.female);

      await tester.tap(find.byKey(const Key('muscle-map-control-back')));
      await tester.pumpAndSettle();
      expect(currentMap().side, BodySide.back);

      expect(currentMap().gender, BodyGender.female);
      expect(find.byKey(const Key('muscle-map-control-male')), findsNothing);
      expect(find.byKey(const Key('muscle-map-control-female')), findsNothing);
    },
  );

  testWidgets('expanded map places profile measurements around the figure', (
    tester,
  ) async {
    tester.platformDispatcher.localeTestValue = const Locale('tr', 'TR');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    await _pumpExpandedMap(
      tester,
      data: _sampleActiveMap,
      profileName: 'Efe Aytemur',
      heightCm: 180,
      weightKg: 78.5,
    );

    expect(find.text('Efe'), findsOneWidget);
    expect(find.text('Efe Aytemur'), findsNothing);
    expect(find.text('180 cm'), findsOneWidget);
    expect(find.text('78.5 kg'), findsOneWidget);
    final map = tester.getRect(find.byType(MuscleMap));
    final ruler = tester.getRect(
      find.byKey(const Key('muscle-map-height-ruler')),
    );
    final weight = tester.getRect(find.byKey(const Key('muscle-map-weight')));
    final screenWidth = tester.view.physicalSize.width;
    expect(map.center.dx, closeTo(screenWidth / 2, 1));
    expect(ruler.left, greaterThanOrEqualTo(map.right));
    expect(ruler.right, closeTo(screenWidth - 16, 1));
    expect(ruler.center.dy, closeTo(map.center.dy, 1));
    expect(ruler.bottom, closeTo(map.bottom, 1));
    expect(weight.top, greaterThan(map.bottom));
    expect(weight.center.dx, closeTo(map.center.dx, 1));
    final weightDecoration = tester
        .widget<Container>(find.byKey(const Key('muscle-map-weight')))
        .decoration! as BoxDecoration;
    final heightDecoration = tester
        .widget<Container>(find.byKey(const Key('muscle-map-height')))
        .decoration! as BoxDecoration;
    expect(weightDecoration.borderRadius, heightDecoration.borderRadius);
    expect(weightDecoration.border, heightDecoration.border);
    expect(tester.takeException(), isNull);
  });

  testWidgets('expanded map uses feet and pounds for a US region', (
    tester,
  ) async {
    tester.platformDispatcher.localeTestValue = const Locale('en', 'US');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    await _pumpExpandedMap(
      tester,
      data: _sampleActiveMap,
      profileName: 'Alex',
      heightCm: 180,
      weightKg: 78,
    );

    expect(find.text('5 ft 11 in'), findsOneWidget);
    expect(find.text('172 lb'), findsOneWidget);
    expect(find.text('180 cm'), findsNothing);
    expect(find.text('78 kg'), findsNothing);
  });

  testWidgets(
    'expanded muscle map shows neutral map with retry when unavailable and recovers on retry',
    (tester) async {
      final progressRepo = FakeProgressRepository(
        bodyMap: _sampleActiveMap,
        failBodyMap: true,
      );
      await _pumpExpandedMap(
        tester,
        data: null,
        unavailable: true,
        progressRepository: progressRepo,
      );

      final neutralMap = tester.widget<MuscleMap>(find.byType(MuscleMap));
      expect(neutralMap.colorsBySlug, isEmpty);
      expect(find.byKey(const Key('muscle-map-retry')), findsOneWidget);

      progressRepo.failBodyMap = false;
      await tester.tap(find.byKey(const Key('muscle-map-retry')));
      await tester.pumpAndSettle();

      final loadedMap = tester.widget<MuscleMap>(find.byType(MuscleMap));
      expect(loadedMap.colorsBySlug, isNotEmpty);
      expect(tester.takeException(), isNull);
    },
  );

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

      final progressRepo = FakeProgressRepository(summary: _sampleHomeSummary);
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
              onStartScheduled: (_, sessionId) => startedSessionId = sessionId,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('EFE'), findsOneWidget);

      // The expanded map uses the signed-in user's saved profile view.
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

      // Refreshing after a profile edit updates both maps and the expanded view.
      profileRepo.profile = {
        'displayName': 'Efe Aytemur',
        'sex': 'female',
        'heightCm': 181,
        'weightKg': 77.5,
      };
      await homeKey.currentState!.refresh();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<MuscleMap>(find.byKey(const Key('home-muscle-map-front')))
            .gender,
        BodyGender.female,
      );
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
      progressRepo.bodyMap = _sampleRestingMap;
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
}

Future<void> _pumpHome(
  WidgetTester tester, {
  Brightness brightness = Brightness.dark,
  VoidCallback? onOpenMuscleMap,
  Size size = const Size(390, 844),
  double topInset = 0,
  BodyMapData? bodyMap = _sampleActiveMap,
  bool bodyMapUnavailable = false,
  HomeSummaryData? summary,
  bool summaryUnavailable = false,
  int pendingSyncCount = 0,
  int? streak = 3,
  DateTime? now,
  BodyGender bodyGender = BodyGender.male,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildGymTheme(Brightness.light),
      darkTheme: buildGymTheme(Brightness.dark),
      themeMode: brightness == Brightness.dark
          ? ThemeMode.dark
          : ThemeMode.light,
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(padding: EdgeInsets.only(top: topInset)),
          child: Scaffold(
            body: HomeTab(
              onOpenMuscleMap: onOpenMuscleMap ?? () {},
              displayName: 'Ahmet',
              motivation: "Ready for today's planned workout?",
              streak: streak,
              bodyMapUnavailable: bodyMapUnavailable,
              bodyMap: bodyMap,
              summary: summary,
              summaryUnavailable: summaryUnavailable,
              pendingSyncCount: pendingSyncCount,
              now: now,
              bodyGender: bodyGender,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpExpandedMap(
  WidgetTester tester, {
  Brightness brightness = Brightness.dark,
  Size size = const Size(390, 844),
  BodyMapData? data,
  bool unavailable = false,
  ProgressRepository? progressRepository,
  BodyGender bodyGender = BodyGender.male,
  String? profileName,
  num? heightCm,
  num? weightKg,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        if (progressRepository != null)
          progressRepositoryProvider.overrideWithValue(progressRepository),
      ],
      child: MaterialApp(
        theme: buildGymTheme(Brightness.light),
        darkTheme: buildGymTheme(Brightness.dark),
        themeMode: brightness == Brightness.dark
            ? ThemeMode.dark
            : ThemeMode.light,
        home: MuscleMapScreen(
          data: data,
          unavailable: unavailable,
          initialGender: bodyGender,
          profileName: profileName,
          heightCm: heightCm,
          weightKg: weightKg,
          onBack: () {},
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
