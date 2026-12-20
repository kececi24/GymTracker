import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:gymtracker/core/storage/local_workout_repository.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/core/widgets/muscle_map.dart';
import 'package:gymtracker/features/auth/auth_repository.dart';
import 'package:gymtracker/features/dashboard/domain/home_metrics.dart';
import 'package:gymtracker/features/dashboard/presentation/home_tab.dart';
import 'package:gymtracker/features/dashboard/presentation/details/muscle_focus_detail_screen.dart';
import 'package:gymtracker/features/dashboard/presentation/muscle_map_screen.dart';
import 'package:gymtracker/features/dashboard/presentation/details/target_exercises_screen.dart';
import 'package:gymtracker/features/dashboard/presentation/widgets/body_map_visual.dart';
import 'package:gymtracker/features/dashboard/presentation/widgets/dashboard_components.dart';
import 'package:gymtracker/features/dashboard/presentation/widgets/radar_chart.dart';
import 'package:gymtracker/features/progress/data/progress_repository.dart';
import 'package:gymtracker/features/progress/domain/progress_models.dart';
import 'package:gymtracker/features/progress/domain/home_summary_models.dart';
import 'package:gymtracker/features/progress/domain/progress_repository.dart';
import 'package:gymtracker/features/home/home_page.dart';
import 'package:gymtracker/features/profile/data/profile_repository.dart';
import 'package:gymtracker/features/workouts/data/workout_repository.dart';
import 'package:gymtracker/features/workouts/domain/exercise_targets.dart';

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

      expect(find.text('GYMVIA'), findsOneWidget);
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
        find.byKey(const Key('muscle-focus-card')),
        200,
        scrollable: find.byType(Scrollable),
      );
      expect(find.byKey(const Key('muscle-focus-item-chest')), findsNothing);
      expect(
        find.byKey(const Key('muscle-focus-item-shoulders')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('muscle-focus-item-arms')), findsOneWidget);
      expect(find.byKey(const Key('muscle-focus-item-legs')), findsOneWidget);
      expect(find.byKey(const Key('muscle-focus-item-back')), findsNothing);
      expect(find.byKey(const Key('muscle-focus-item-core')), findsNothing);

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
      await tester.scrollUntilVisible(
        find.byKey(const Key('home-daily-motivation-card')),
        200,
        scrollable: find.byType(Scrollable),
      );
      expect(find.text('DAILY MOTIVATION'), findsOneWidget);
      expect(
        find.text(
          'Small progress, repeated daily, becomes extraordinary strength.',
        ),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.format_quote), findsNothing);
      expect(
        tester
            .getTopLeft(find.byKey(const Key('home-daily-motivation-card')))
            .dy,
        greaterThan(
          tester.getTopLeft(find.byKey(const Key('home-consistency-card'))).dy,
        ),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Muscle Focus card explains weeks with no trained groups', (
    tester,
  ) async {
    for (final (map, message) in [
      (_sampleStartingMap, 'Log your first workout to see muscle focus here.'),
      (_sampleRestingMap, 'No muscle groups trained this week yet.'),
    ]) {
      await tester.pumpWidget(const SizedBox.shrink());
      await _pumpHome(tester, bodyMap: map, summary: _sampleHomeSummary);
      await tester.scrollUntilVisible(
        find.byKey(const Key('muscle-focus-card')),
        200,
        scrollable: find.byType(Scrollable),
      );
      expect(find.byKey(const Key('muscle-focus-empty')), findsOneWidget);
      expect(find.text(message), findsOneWidget);
      expect(find.byKey(const Key('muscle-focus-item-back')), findsNothing);
      expect(find.byKey(const Key('muscle-focus-item-chest')), findsNothing);
    }
  });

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
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(opens, 1);
    expect(find.byKey(const Key('muscle-focus-detail-screen')), findsOneWidget);
    await tester.tap(find.byKey(const Key('muscle-focus-detail-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('muscle-focus-detail-screen')), findsNothing);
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
    expect(
      find.byKey(const Key('home-muscle-map-gender-female')),
      findsNothing,
    );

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

  testWidgets('body-map muscle taps still open a target after list removal', (
    tester,
  ) async {
    await _pumpExpandedMap(
      tester,
      data: const BodyMapData(
        hasWorkoutHistory: true,
        groups: [BodyMapGroup('Chest', 3, 'low', targetId: 'chest')],
      ),
    );
    expect(find.byKey(const Key('map-target-chest')), findsNothing);

    final map = tester.widget<MuscleMap>(find.byType(MuscleMap));
    expect(map.onMuscleTap, isNotNull);
    map.onMuscleTap!('chest');
    await tester.pumpAndSettle();
    final targetScreen = find.byType(TargetExercisesScreen);
    expect(targetScreen, findsOneWidget);
    expect(
      tester.widget<TargetExercisesScreen>(targetScreen).target.targetId,
      'chest',
    );
  });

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
    final weightDecoration =
        tester
                .widget<Container>(find.byKey(const Key('muscle-map-weight')))
                .decoration!
            as BoxDecoration;
    final heightDecoration =
        tester
                .widget<Container>(find.byKey(const Key('muscle-map-height')))
                .decoration!
            as BoxDecoration;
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

  test('BodyMapVisual.muscleColor assigns 6 distinct non-red colors in dark and light themes', () {
    const groups = ['Back', 'Chest', 'Shoulders', 'Arms', 'Core', 'Legs'];
    for (final brightness in const [Brightness.dark, Brightness.light]) {
      final mapped = [
        for (final g in groups) BodyMapVisual.muscleColor(g, brightness),
      ];
      expect(mapped.toSet().length, 6);
      for (final color in mapped) {
        expect(color, isNot(BodyMapVisual.red));
      }
    }
  });

  test(
    'resolveConsistencyWindow handles Day 1, Day 5, Day 30+, and fallback',
    () {
      final full30 = List<bool>.generate(30, (i) => i == 25 || i == 29);

      final day1 = resolveConsistencyWindow(
        HomeConsistency(
          currentStreakDays: 1,
          bestStreakDays: 1,
          sessionsLast30Days: 1,
          sessionsThisWeek: 1,
          sessionsLastWeek: 0,
          last30Days: full30,
          daysSinceStart: 1,
        ),
      );
      expect(day1.isColdStart, isTrue);
      expect(day1.headerLabel, 'DAY 1 OF 30');
      expect(day1.days, [true]);
      expect(day1.todayIndex, 0);

      final day5 = resolveConsistencyWindow(
        HomeConsistency(
          currentStreakDays: 1,
          bestStreakDays: 1,
          sessionsLast30Days: 2,
          sessionsThisWeek: 2,
          sessionsLastWeek: 0,
          last30Days: full30,
          daysSinceStart: 5,
        ),
      );
      expect(day5.isColdStart, isTrue);
      expect(day5.headerLabel, 'DAY 5 OF 30');
      expect(day5.days, [true, false, false, false, true]);
      expect(day5.todayIndex, 4);

      final mature = resolveConsistencyWindow(
        HomeConsistency(
          currentStreakDays: 1,
          bestStreakDays: 4,
          sessionsLast30Days: 2,
          sessionsThisWeek: 1,
          sessionsLastWeek: 1,
          last30Days: full30,
          daysSinceStart: 35,
        ),
      );
      expect(mature.isColdStart, isFalse);
      expect(mature.headerLabel, 'LAST 30 DAYS');
      expect(mature.days.length, 30);
      expect(mature.todayIndex, 29);

      // Fallback to accountCreatedAtUtc when backend omits daysSinceStart.
      final fallback = resolveConsistencyWindow(
        HomeConsistency(
          currentStreakDays: 1,
          bestStreakDays: 1,
          sessionsLast30Days: 1,
          sessionsThisWeek: 1,
          sessionsLastWeek: 0,
          last30Days: List<bool>.generate(30, (i) => i == 29),
        ),
        accountCreatedAtUtc: DateTime.utc(2026, 12, 4, 10, 0),
        now: DateTime.utc(2026, 12, 6, 12, 0),
      );
      expect(fallback.isColdStart, isTrue);
      expect(fallback.daysSinceStart, 3);
      expect(fallback.headerLabel, 'DAY 3 OF 30');
      expect(fallback.days, [false, false, true]);
      expect(fallback.todayIndex, 2);
    },
  );

  testWidgets(
    'lower Home analytics cards open dedicated details without navigating to Progress',
    (tester) async {
      var progressCalls = 0;
      await _pumpHome(
        tester,
        now: DateTime(2026, 12, 6, 12, 0),
        summary: _sampleHomeSummary,
        onOpenProgress: () => progressCalls++,
      );

      // 1. Volume card -> volume detail sheet
      final volumeCard = find.byKey(const Key('home-volume-card'));
      await tester.scrollUntilVisible(
        volumeCard,
        200,
        scrollable: find.byType(Scrollable),
      );
      await tester.ensureVisible(volumeCard);
      await tester.pumpAndSettle();
      await tester.tap(volumeCard);
      await tester.pumpAndSettle();
      final volumeScreen = find.byKey(const Key('volume-detail-screen'));
      expect(volumeScreen, findsOneWidget);
      expect(find.byKey(const Key('home-detail-backdrop')), findsOneWidget);
      expect(find.byKey(const Key('volume-detail-scroll')), findsOneWidget);
      expect(tester.getRect(volumeScreen).top, greaterThan(0));
      expect(find.text('Volume'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('volume-hero-value'))).data,
        '12.4k',
      );
      expect(
        find.byKey(const Key('volume-selected-week-range')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('volume-y-axis-zero')), findsOneWidget);
      expect(progressCalls, 0);
      await tester.tap(find.byKey(const Key('volume-detail-back')));
      await tester.pumpAndSettle();
      expect(volumeScreen, findsNothing);

      // 2. Training output card -> TrainingOutputDetailScreen
      final kpiCard = find.byKey(const Key('home-kpi-card'));
      await tester.ensureVisible(kpiCard);
      await tester.pumpAndSettle();
      await tester.tap(kpiCard);
      await tester.pumpAndSettle();
      final outputScreen = find.byKey(
        const Key('training-output-detail-screen'),
      );
      expect(outputScreen, findsOneWidget);
      expect(
        find.byKey(const Key('training-output-detail-scroll')),
        findsOneWidget,
      );
      expect(tester.getRect(outputScreen).top, greaterThan(0));
      expect(
        find.descendant(
          of: outputScreen,
          matching: find.text('Training output'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: outputScreen, matching: find.text('Workouts')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: outputScreen, matching: find.text('Sets')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: outputScreen, matching: find.text('Reps')),
        findsOneWidget,
      );
      expect(progressCalls, 0);
      await tester.tap(find.byKey(const Key('training-output-detail-back')));
      await tester.pumpAndSettle();
      expect(outputScreen, findsNothing);

      // 3. This Week sets card -> chart detail without the daily breakdown
      final weekCard = find.byKey(const Key('home-week-activity-card'));
      await tester.scrollUntilVisible(
        weekCard,
        200,
        scrollable: find.byType(Scrollable),
      );
      await tester.ensureVisible(weekCard);
      await tester.pumpAndSettle();
      await tester.tap(weekCard);
      await tester.pumpAndSettle();
      final weekScreen = find.byKey(const Key('week-activity-detail-screen'));
      expect(weekScreen, findsOneWidget);
      expect(
        find.byKey(const Key('week-activity-detail-scroll')),
        findsOneWidget,
      );
      expect(tester.getRect(weekScreen).top, greaterThan(0));
      expect(
        find.descendant(
          of: weekScreen,
          matching: find.text('DAILY SET BREAKDOWN'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: weekScreen,
          matching: find.byType(WeekActivityChart),
        ),
        findsOneWidget,
      );
      expect(progressCalls, 0);
      await tester.tap(find.byKey(const Key('week-activity-detail-back')));
      await tester.pumpAndSettle();
      expect(weekScreen, findsNothing);

      // 4. Consistency card -> Last30DaysDetailScreen
      final consistencyCard = find.byKey(const Key('home-consistency-card'));
      await tester.scrollUntilVisible(
        consistencyCard,
        250,
        scrollable: find.byType(Scrollable),
      );
      await tester.ensureVisible(consistencyCard);
      await tester.pumpAndSettle();
      await tester.tap(consistencyCard);
      await tester.pumpAndSettle();
      final consistencyScreen = find.byKey(
        const Key('consistency-detail-screen'),
      );
      expect(consistencyScreen, findsOneWidget);
      expect(
        find.byKey(const Key('consistency-detail-scroll')),
        findsOneWidget,
      );
      expect(tester.getRect(consistencyScreen).top, greaterThan(0));
      expect(
        find.descendant(
          of: consistencyScreen,
          matching: find.text('3 day streak'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: consistencyScreen, matching: find.text('BEST: 9')),
        findsOneWidget,
      );
      expect(progressCalls, 0);
      await tester.tap(find.byKey(const Key('consistency-detail-back')));
      await tester.pumpAndSettle();
      expect(consistencyScreen, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'cold-start consistency displays Day 1..N pills on Home and in detail screen',
    (tester) async {
      final coldStartSummary = HomeSummaryData(
        bodyMap: _sampleStartingMap,
        todaySession: null,
        weeklySummary: _sampleHomeSummary.weeklySummary,
        consistency: HomeConsistency(
          currentStreakDays: 1,
          bestStreakDays: 1,
          sessionsLast30Days: 2,
          sessionsThisWeek: 2,
          sessionsLastWeek: 0,
          last30Days: List<bool>.generate(30, (i) => i == 25 || i == 29),
          daysSinceStart: 5,
        ),
        pendingInvitations: const [],
      );

      await _pumpHome(
        tester,
        now: DateTime(2026, 12, 6, 12, 0),
        bodyMap: _sampleStartingMap,
        summary: coldStartSummary,
      );

      final consistencyCard = find.byKey(const Key('home-consistency-card'));
      await tester.scrollUntilVisible(
        consistencyCard,
        250,
        scrollable: find.byType(Scrollable),
      );
      await tester.ensureVisible(consistencyCard);
      await tester.pumpAndSettle();

      expect(find.text('DAY 5 OF 30'), findsOneWidget);
      expect(find.text('LAST 30 DAYS'), findsNothing);
      for (var i = 0; i < 5; i++) {
        expect(find.byKey(Key('consistency-day-pill-$i')), findsOneWidget);
      }
      expect(find.byKey(const Key('consistency-day-pill-5')), findsNothing);

      await tester.tap(consistencyCard);
      await tester.pumpAndSettle();
      final detailScreen = find.byKey(const Key('consistency-detail-screen'));
      expect(detailScreen, findsOneWidget);
      expect(
        find.byKey(const Key('consistency-detail-header-label')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(const Key('consistency-detail-header-label')),
            )
            .data,
        'DAY 5 OF 30',
      );
      expect(
        find.descendant(
          of: detailScreen,
          matching: find.text(
            'Day 5 of your first 30 days — building from Day 1.',
          ),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'enlarged Muscle Focus card and all 4 detail screens render cleanly at 320x568 in dark and light modes',
    (tester) async {
      for (final brightness in const [Brightness.dark, Brightness.light]) {
        await tester.pumpWidget(const SizedBox.shrink());
        await _pumpHome(
          tester,
          brightness: brightness,
          size: const Size(320, 568),
          now: DateTime(2026, 12, 6, 12, 0),
          summary: _sampleHomeSummary,
        );

        await tester.scrollUntilVisible(
          find.byKey(const Key('muscle-focus-card')),
          200,
          scrollable: find.byType(Scrollable),
        );
        expect(find.byKey(const Key('muscle-focus-item-back')), findsNothing);
        expect(find.byKey(const Key('muscle-focus-item-legs')), findsOneWidget);

        for (final entry in const [
          ('muscle-focus-card', 'muscle-focus-detail-back'),
          ('home-volume-card', 'volume-detail-back'),
          ('home-kpi-card', 'training-output-detail-back'),
          ('home-week-activity-card', 'week-activity-detail-back'),
          ('home-consistency-card', 'consistency-detail-back'),
        ]) {
          final cardFinder = find.byKey(Key(entry.$1));
          if (cardFinder.evaluate().isEmpty) {
            await tester.scrollUntilVisible(
              cardFinder,
              200,
              scrollable: find.byType(Scrollable),
            );
          }
          await tester.ensureVisible(cardFinder);
          await tester.pumpAndSettle();
          await tester.tap(cardFinder);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final backFinder = find.byKey(Key(entry.$2));
          expect(backFinder, findsOneWidget);
          final backSize = tester.getSize(backFinder);
          expect(backSize.width, greaterThanOrEqualTo(48));
          expect(backSize.height, greaterThanOrEqualTo(48));
          await tester.tap(backFinder);
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'MuscleMapScreen opens zoomed Height and Weight detail screens with metric, imperial, and BMI info',
    (tester) async {
      tester.platformDispatcher.localeTestValue = const Locale('tr', 'TR');
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);
      await _pumpExpandedMap(
        tester,
        data: _sampleActiveMap,
        profileName: 'Efe',
        heightCm: 180,
        weightKg: 75,
      );

      // Tap small height badge -> HeightDetailScreen
      final heightBadge = find.byKey(const Key('muscle-map-height'));
      await tester.ensureVisible(heightBadge);
      await tester.pumpAndSettle();
      await tester.tap(heightBadge);
      await tester.pumpAndSettle();

      final heightScreen = find.byKey(const Key('height-detail-screen'));
      expect(heightScreen, findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('height-detail-value'))).data,
        '180 cm',
      );
      expect(
        find.descendant(of: heightScreen, matching: find.text('5 ft 11 in')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: heightScreen, matching: find.text('23.1')),
        findsOneWidget,
      );
      final heightBack = find.byKey(const Key('height-detail-back'));
      expect(tester.getSize(heightBack).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(heightBack).height, greaterThanOrEqualTo(48));
      await tester.tap(heightBack);
      await tester.pumpAndSettle();
      expect(heightScreen, findsNothing);

      // Tap small weight badge -> WeightDetailScreen
      final weightBadge = find.byKey(const Key('muscle-map-weight'));
      await tester.ensureVisible(weightBadge);
      await tester.pumpAndSettle();
      await tester.tap(weightBadge);
      await tester.pumpAndSettle();

      final weightScreen = find.byKey(const Key('weight-detail-screen'));
      expect(weightScreen, findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('weight-detail-value'))).data,
        '75 kg',
      );
      expect(
        find.descendant(of: weightScreen, matching: find.text('165 lb')),
        findsNothing,
      );
      expect(
        find.descendant(of: weightScreen, matching: find.text('NORMAL')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: weightScreen, matching: find.text('23.1')),
        findsOneWidget,
      );
      final weightBack = find.byKey(const Key('weight-detail-back'));
      expect(tester.getSize(weightBack).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(weightBack).height, greaterThanOrEqualTo(48));
      await tester.tap(weightBack);
      await tester.pumpAndSettle();
      expect(weightScreen, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'MuscleMapScreen Height and Weight detail screens handle imperial US locale, unset values, and 320x568 dark/light',
    (tester) async {
      tester.platformDispatcher.localeTestValue = const Locale('en', 'US');
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);

      // US imperial with real measurements at 320x568 in dark and light modes.
      for (final brightness in const [Brightness.dark, Brightness.light]) {
        await tester.pumpWidget(const SizedBox.shrink());
        await _pumpExpandedMap(
          tester,
          brightness: brightness,
          size: const Size(320, 568),
          data: _sampleActiveMap,
          profileName: 'Alex',
          heightCm: 180,
          weightKg: 78,
        );

        await tester.ensureVisible(find.byKey(const Key('muscle-map-height')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('muscle-map-height')));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<Text>(find.byKey(const Key('height-detail-value')))
              .data,
          '5 ft 11 in',
        );
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const Key('height-detail-back')));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(const Key('muscle-map-weight')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('muscle-map-weight')));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<Text>(find.byKey(const Key('weight-detail-value')))
              .data,
          '172 lb',
        );
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const Key('weight-detail-back')));
        await tester.pumpAndSettle();
      }

      // Unset (null) measurements render clean guidance without crashing.
      await tester.pumpWidget(const SizedBox.shrink());
      await _pumpExpandedMap(
        tester,
        data: _sampleActiveMap,
        heightCm: null,
        weightKg: null,
      );
      await tester.ensureVisible(find.byKey(const Key('muscle-map-height')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('muscle-map-height')));
      await tester.pumpAndSettle();
      expect(
        find.text('Add your height in Profile to see your scale marker.'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('height-detail-back')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('muscle-map-weight')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('muscle-map-weight')));
      await tester.pumpAndSettle();
      expect(
        find.text('Add your weight in Profile to see your scale marker.'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('weight-detail-back')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'MuscleFocusDetailScreen displays enlarged RadarChart and percentage legend first, then 6 colorful ordered rows below',
    (tester) async {
      await _pumpHome(
        tester,
        now: DateTime(2026, 12, 6, 12, 0),
        bodyMap: _sampleActiveMap,
        summary: _sampleHomeSummary,
      );

      final card = find.byKey(const Key('muscle-focus-card'));
      await tester.scrollUntilVisible(
        card,
        200,
        scrollable: find.byType(Scrollable),
      );
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      await tester.tap(card);
      await tester.pumpAndSettle();

      final detailScreen = find.byKey(const Key('muscle-focus-detail-screen'));
      expect(detailScreen, findsOneWidget);

      // 1. Radar card appears FIRST, with enlarged RadarChart + non-zero visual floor.
      final radarCardFinder = find.byKey(
        const Key('muscle-focus-detail-radar-card'),
      );
      final radarFinder = find.byKey(const Key('muscle-focus-detail-radar'));
      expect(radarCardFinder, findsOneWidget);
      expect(radarFinder, findsOneWidget);
      final radarWidget = tester.widget<RadarChart>(radarFinder);
      expect(radarWidget.pointColors, hasLength(6));
      expect(radarWidget.pointColors!.toSet().length, 6);
      expect(radarWidget.minVisualFraction, greaterThan(0));
      expect(radarWidget.size, greaterThanOrEqualTo(220));

      // 2. All 6 percentage legend items render below the radar chart inside the radar card.
      const radarOrder = [
        'chest',
        'back',
        'shoulders & neck',
        'arms',
        'core',
        'lower body',
      ];
      final radarRect = tester.getRect(radarFinder);
      for (final slug in radarOrder) {
        final legendFinder = find.byKey(Key('muscle-focus-radar-legend-$slug'));
        expect(legendFinder, findsOneWidget);
        expect(
          tester.getRect(legendFinder).top,
          greaterThanOrEqualTo(radarRect.bottom),
        );
      }

      final rowsCardFinder = find.byKey(
        const Key('muscle-focus-detail-rows-card'),
      );
      expect(rowsCardFinder, findsNothing);
      expect(find.text('Weekly Sets Breakdown'), findsNothing);
      await tester.tap(find.text('Detailed'));
      await tester.pumpAndSettle();

      // Individual target rows appear only in Detailed mode.
      expect(rowsCardFinder, findsOneWidget);
      expect(
        tester.getRect(rowsCardFinder).top,
        greaterThan(tester.getRect(radarCardFinder).bottom),
      );

      final rowRects = <Rect>[];
      const rowOrder = ['back', 'chest', 'shoulders', 'arms', 'core', 'legs'];
      for (final slug in rowOrder) {
        final rowFinder = find.byKey(Key('muscle-focus-detail-row-$slug'));
        expect(rowFinder, findsOneWidget);
        rowRects.add(tester.getRect(rowFinder));
      }
      for (var i = 1; i < rowRects.length; i++) {
        expect(rowRects[i].top, greaterThanOrEqualTo(rowRects[i - 1].bottom));
      }

      await tester.ensureVisible(find.text('Simple'));
      await tester.tap(find.text('Simple'));
      await tester.pumpAndSettle();
      expect(rowsCardFinder, findsNothing);

      final backButton = find.byKey(const Key('muscle-focus-detail-back'));
      expect(tester.getSize(backButton).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(backButton).height, greaterThanOrEqualTo(48));
      await tester.tap(backButton);
      await tester.pumpAndSettle();
      expect(detailScreen, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'MuscleFocusDetailScreen handles single-muscle workout with target-scaled percentages, smooth curve, last-week ghost outline, and interactive tap-to-highlight callout',
    (tester) async {
      const singleMuscleMap = BodyMapData(
        hasWorkoutHistory: true,
        groups: [
          BodyMapGroup('Back', 0, 'rest'),
          BodyMapGroup('Chest', 6, 'building'),
          BodyMapGroup('Shoulders', 0, 'rest'),
          BodyMapGroup('Arms', 0, 'rest'),
          BodyMapGroup('Core', 0, 'rest'),
          BodyMapGroup('Legs', 0, 'rest'),
        ],
        previousWeekGroups: [
          BodyMapGroup('Back', 6, 'building'),
          BodyMapGroup('Chest', 8, 'building'),
          BodyMapGroup('Shoulders', 4, 'low'),
          BodyMapGroup('Arms', 6, 'building'),
          BodyMapGroup('Core', 4, 'low'),
          BodyMapGroup('Legs', 8, 'building'),
        ],
      );

      await _pumpHome(
        tester,
        now: DateTime(2026, 12, 6, 12, 0),
        bodyMap: singleMuscleMap,
        summary: _sampleHomeSummary,
      );

      final card = find.byKey(const Key('muscle-focus-card'));
      await tester.scrollUntilVisible(
        card,
        200,
        scrollable: find.byType(Scrollable),
      );
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      await tester.tap(card);
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<RadarChart>(
              find.byKey(const Key('muscle-focus-detail-radar')),
            )
            .data,
        hasLength(6),
      );
      await tester.tap(find.text('Detailed').first);
      await tester.pumpAndSettle();

      final chestLegend = find.byKey(
        const Key('muscle-focus-radar-legend-chest'),
      );
      expect(
        find.descendant(of: chestLegend, matching: find.text('50%')),
        findsOneWidget,
      );
      final backLegend = find.byKey(
        const Key('muscle-focus-radar-legend-back'),
      );
      expect(
        find.descendant(of: backLegend, matching: find.text('0%')),
        findsOneWidget,
      );
      final radar = tester.widget<RadarChart>(
        find.byKey(const Key('muscle-focus-detail-radar')),
      );
      expect(radar.minVisualFraction, greaterThan(0));
      expect(radar.smoothCurve, isTrue);
      expect(radar.ghostValues, hasLength(6));
      expect(radar.data.singleWhere((v) => v.label == 'CHEST').value, 50);
      expect(
        find.byKey(const Key('muscle-focus-ghost-legend')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('muscle-focus-selection-callout')),
        findsNothing,
      );

      // Tap Chest row -> highlights Chest spoke and shows callout + tip + last-week sets.
      final chestRow = find.byKey(const Key('muscle-focus-detail-row-chest'));
      await tester.ensureVisible(chestRow);
      await tester.pumpAndSettle();
      await tester.tap(chestRow);
      await tester.pumpAndSettle();

      final callout = find.byKey(const Key('muscle-focus-selection-callout'));
      expect(callout, findsOneWidget);
      expect(
        find.descendant(
          of: callout,
          matching: find.text('Chest · 6 / 12 sets · Building'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: callout,
          matching: find.text('6 more sets to reach Strong.'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: callout, matching: find.text('Last week: 8 sets')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<RadarChart>(
              find.byKey(const Key('muscle-focus-detail-radar')),
            )
            .selectedIndex,
        1,
      );

      // Tap Back legend item -> switches highlight to Back (index 0).
      await tester.ensureVisible(backLegend);
      await tester.pumpAndSettle();
      await tester.tap(backLegend);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<RadarChart>(
              find.byKey(const Key('muscle-focus-detail-radar')),
            )
            .selectedIndex,
        0,
      );

      // Tapping Back again toggles selection off.
      await tester.tap(backLegend);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('muscle-focus-selection-callout')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Home radar switches between six regions and all 15 targets', (
    tester,
  ) async {
    final groups = [
      for (final entry in exerciseTargetLabels.entries)
        BodyMapGroup(
          entry.value,
          entry.key == 'trapezius'
              ? 2
              : entry.key == 'back-wing'
              ? 3
              : 0,
          'low',
          targetId: entry.key,
        ),
    ];
    final previous = [
      for (final entry in exerciseTargetLabels.entries)
        BodyMapGroup(
          entry.value,
          entry.key == 'back-wing' ? 4 : 0,
          'low',
          targetId: entry.key,
        ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildGymTheme(Brightness.dark),
        home: MuscleFocusDetailScreen(
          data: BodyMapData(
            hasWorkoutHistory: true,
            groups: groups,
            previousWeekGroups: previous,
          ),
          unavailable: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    RadarChart radar() => tester.widget<RadarChart>(
      find.byKey(const Key('muscle-focus-detail-radar')),
    );
    expect(radar().data, hasLength(6));
    expect(radar().data.singleWhere((item) => item.label == 'BACK').sets, 5);
    expect(radar().ghostValues, hasLength(6));
    expect(
      find.byKey(const Key('muscle-focus-radar-legend-cardio')),
      findsNothing,
    );

    final detailed = find.byKey(const Key('muscle-radar-mode-detailed'));
    await tester.ensureVisible(detailed);
    await tester.pumpAndSettle();
    await tester.tap(detailed);
    await tester.pumpAndSettle();
    expect(radar().data, hasLength(15));
    expect(
      find.byKey(const Key('muscle-focus-radar-legend-cardio')),
      findsOneWidget,
    );
    expect(
      radar().data.singleWhere((item) => item.label == 'BACK / WING').value,
      25,
    );
  });

  test(
    'formatWeekRange formats same-month and cross-month Monday-Sunday ranges',
    () {
      expect(formatWeekRange(DateTime(2026, 11, 16)), 'Nov 16–22');
      expect(formatWeekRange(DateTime(2026, 11, 30)), 'Nov 30–Dec 6');
    },
  );

  testWidgets(
    'VolumeDetailScreen uses zero baseline, real week ranges, updates hero & stats on tap, opens workouts, and has explicit bodyweight toggle',
    (tester) async {
      final detailedSummary = HomeSummaryData(
        bodyMap: _sampleActiveMap,
        todaySession: null,
        weeklySummary: HomeWeeklySummary(
          sessions: 3,
          previousSessions: 2,
          totalSets: 30,
          previousTotalSets: 24,
          totalReps: 260,
          previousTotalReps: 220,
          volumeKg: 12400,
          previousVolumeKg: 11000,
          bodyweightReps: 45,
          previousBodyweightReps: 30,
          dailyActivity: _sampleHomeSummary.weeklySummary.dailyActivity,
          weeklyVolumeTrend: const [
            6000,
            7200,
            8100,
            9000,
            9500,
            10200,
            11000,
            12400,
          ],
          weeklyBodyweightTrend: const [10, 15, 20, 25, 30, 35, 30, 45],
          weeklyTrend: [
            HomeWeeklyTrendPoint(
              startDate: DateTime(2026, 10, 12),
              volumeKg: 6000,
              bodyweightReps: 10,
              sessions: 1,
              sets: 12,
            ),
            HomeWeeklyTrendPoint(
              startDate: DateTime(2026, 10, 19),
              volumeKg: 7200,
              bodyweightReps: 15,
              sessions: 2,
              sets: 16,
            ),
            HomeWeeklyTrendPoint(
              startDate: DateTime(2026, 10, 26),
              volumeKg: 8100,
              bodyweightReps: 20,
              sessions: 2,
              sets: 18,
            ),
            HomeWeeklyTrendPoint(
              startDate: DateTime(2026, 11, 2),
              volumeKg: 9000,
              bodyweightReps: 25,
              sessions: 2,
              sets: 20,
            ),
            HomeWeeklyTrendPoint(
              startDate: DateTime(2026, 11, 9),
              volumeKg: 9500,
              bodyweightReps: 30,
              sessions: 3,
              sets: 22,
            ),
            HomeWeeklyTrendPoint(
              startDate: DateTime(2026, 11, 16),
              volumeKg: 10200,
              bodyweightReps: 35,
              sessions: 3,
              sets: 25,
            ),
            HomeWeeklyTrendPoint(
              startDate: DateTime(2026, 11, 23),
              volumeKg: 11000,
              bodyweightReps: 30,
              sessions: 2,
              sets: 24,
            ),
            HomeWeeklyTrendPoint(
              startDate: DateTime(2026, 11, 30),
              volumeKg: 12400,
              bodyweightReps: 45,
              sessions: 3,
              sets: 30,
            ),
          ],
        ),
        consistency: _sampleHomeSummary.consistency,
        pendingInvitations: const [],
      );

      var openWorkoutsCalls = 0;
      await _pumpHome(
        tester,
        now: DateTime(2026, 12, 6, 12, 0),
        summary: detailedSummary,
        onOpenProgress: () => openWorkoutsCalls++,
      );

      final volumeCard = find.byKey(const Key('home-volume-card'));
      await tester.scrollUntilVisible(
        volumeCard,
        200,
        scrollable: find.byType(Scrollable),
      );
      await tester.ensureVisible(volumeCard);
      await tester.pumpAndSettle();

      // Home card labels Training volume in kilogram-repetitions.
      expect(
        find.descendant(of: volumeCard, matching: find.text('Training volume')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: volumeCard, matching: find.text('kg·reps')),
        findsOneWidget,
      );

      await tester.tap(volumeCard);
      await tester.pumpAndSettle();

      // Initial state: current week (Nov 30–Dec 6), zero baseline label, no W-7/Now labels.
      expect(find.byKey(const Key('volume-y-axis-zero')), findsOneWidget);
      expect(find.text('W-7'), findsNothing);
      expect(find.text('Now'), findsNothing);
      expect(
        tester
            .widget<Text>(find.byKey(const Key('volume-selected-week-range')))
            .data,
        'THIS WEEK · NOV 30–DEC 6',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('volume-hero-value'))).data,
        '12.4k',
      );

      // Tap far left of chart -> selects Oct 12–18 and updates LARGE hero number + breakdown.
      final chartFinder = find.byKey(const Key('volume-chart-gesture'));
      final chartRect = tester.getRect(chartFinder);
      await tester.tapAt(Offset(chartRect.left + 12, chartRect.center.dy));
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<Text>(find.byKey(const Key('volume-selected-week-range')))
            .data,
        'OCT 12–18',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('volume-hero-value'))).data,
        '6.0k',
      );
      final breakdown = find.byKey(const Key('volume-selected-week-breakdown'));
      expect(
        find.descendant(
          of: breakdown,
          matching: find.text('1 workout, 12 sets'),
        ),
        findsOneWidget,
      );

      // Explicit toggle to Bodyweight (reps) updates hero to selected week's bw reps (10).
      await tester.tap(find.byKey(const Key('volume-mode-bodyweight')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const Key('volume-hero-value'))).data,
        '10',
      );

      // Tapping View workouts closes detail screen and opens workout history.
      final openBtn = find.byKey(const Key('volume-detail-open-workouts'));
      await tester.ensureVisible(openBtn);
      await tester.pumpAndSettle();
      await tester.tap(openBtn);
      await tester.pumpAndSettle();
      expect(openWorkoutsCalls, 1);
      expect(find.byKey(const Key('volume-detail-screen')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'zero-resistance bodyweight-only summary explains metric instead of silently switching',
    (tester) async {
      final bwOnlySummary = HomeSummaryData(
        bodyMap: _sampleActiveMap,
        todaySession: null,
        weeklySummary: HomeWeeklySummary(
          sessions: 2,
          previousSessions: 1,
          totalSets: 10,
          previousTotalSets: 5,
          totalReps: 45,
          previousTotalReps: 25,
          volumeKg: 0,
          previousVolumeKg: 0,
          bodyweightReps: 45,
          previousBodyweightReps: 25,
          dailyActivity: _sampleHomeSummary.weeklySummary.dailyActivity,
          weeklyVolumeTrend: const [0, 0, 0, 0, 0, 0, 0, 0],
          weeklyBodyweightTrend: const [0, 0, 0, 10, 15, 20, 25, 45],
        ),
        consistency: _sampleHomeSummary.consistency,
        pendingInvitations: const [],
      );

      await _pumpHome(
        tester,
        now: DateTime(2026, 12, 6, 12, 0),
        summary: bwOnlySummary,
      );

      final volumeCard = find.byKey(const Key('home-volume-card'));
      await tester.scrollUntilVisible(
        volumeCard,
        200,
        scrollable: find.byType(Scrollable),
      );
      await tester.ensureVisible(volumeCard);
      await tester.pumpAndSettle();

      // Still labeled Training volume (not silently switched to Bodyweight), with explicit note.
      expect(
        find.descendant(of: volumeCard, matching: find.text('Training volume')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: volumeCard,
          matching: find.text('No weighted sets · 45 bw reps'),
        ),
        findsOneWidget,
      );

      await tester.tap(volumeCard);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('volume-bodyweight-notice')), findsOneWidget);

      // Explicitly switching to Bodyweight (reps) reveals 45 bw reps and clears notice.
      await tester.tap(find.byKey(const Key('volume-mode-bodyweight')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('volume-bodyweight-notice')), findsNothing);
      expect(
        tester.widget<Text>(find.byKey(const Key('volume-hero-value'))).data,
        '45',
      );
      expect(tester.takeException(), isNull);
    },
  );
}

Future<void> _pumpHome(
  WidgetTester tester, {
  Brightness brightness = Brightness.dark,
  VoidCallback? onOpenMuscleMap,
  VoidCallback? onOpenProgress,
  Size size = const Size(390, 844),
  double topInset = 0,
  BodyMapData? bodyMap = _sampleActiveMap,
  bool bodyMapUnavailable = false,
  HomeSummaryData? summary,
  bool summaryUnavailable = false,
  int pendingSyncCount = 0,
  int? streak = 3,
  DateTime? now,
  DateTime? accountCreatedAtUtc,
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
              onOpenProgress: onOpenProgress,
              displayName: 'Ahmet',
              motivation: "Ready for today's planned workout?",
              streak: streak,
              bodyMapUnavailable: bodyMapUnavailable,
              bodyMap: bodyMap,
              summary: summary,
              summaryUnavailable: summaryUnavailable,
              pendingSyncCount: pendingSyncCount,
              now: now,
              accountCreatedAtUtc: accountCreatedAtUtc,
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
