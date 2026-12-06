import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/core/widgets/muscle_map.dart';
import 'package:gymtracker/features/auth/auth_repository.dart';
import 'package:gymtracker/features/dashboard/presentation/home_tab.dart';
import 'package:gymtracker/features/dashboard/presentation/muscle_map_screen.dart';
import 'package:gymtracker/features/dashboard/presentation/widgets/body_map_visual.dart';
import 'package:gymtracker/features/history/progress_repository.dart';
import 'package:gymtracker/features/home/home_page.dart';
import 'package:gymtracker/features/plan/plan_repository.dart';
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

  testWidgets('home uses account context, local date, and labels sample cards', (tester) async {
    await _pumpHome(
      tester,
      now: DateTime(2026, 12, 6, 12, 0),
    );

    expect(find.text('GYMTRACKER'), findsOneWidget);
    expect(find.text('AHMET'), findsOneWidget);
    // expect(find.text("Ready for today's planned workout?"), findsOneWidget);
    expect(find.text('DAY 3 · Sun Dec 6'), findsOneWidget);
    expect(find.byType(MuscleMap), findsOneWidget);
    expect(find.byKey(const Key('morph-toggle')), findsNothing);
    expect(find.text('kcal'), findsNothing);
    expect(find.text('active'), findsNothing);
    expect(find.text('avg bpm'), findsNothing);
    expect(find.text('SAMPLE PREVIEW'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Sample preview · day streak'),
      300,
      scrollable: find.byType(Scrollable),
    );
    expect(find.text('Sample preview · day streak'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('home shows neutral MuscleMap with unavailable message on API failure', (tester) async {
    await _pumpHome(
      tester,
      bodyMap: null,
      bodyMapUnavailable: true,
      streak: null,
      now: DateTime(2026, 12, 6, 12, 0),
    );

    expect(find.text('TODAY · Sun Dec 6'), findsOneWidget);
    expect(find.text('Muscle map unavailable'), findsOneWidget);
    expect(find.text('Could not load muscle focus.'), findsOneWidget);
    final map = tester.widget<MuscleMap>(find.byType(MuscleMap));
    expect(map.colorsBySlug, isEmpty);
    expect(map.setsBySlug, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('map entry points retain navigation callbacks', (tester) async {
    var opens = 0;
    await _pumpHome(tester, onOpenMuscleMap: () => opens++);
    await tester.tap(find.byKey(const Key('muscle-map-preview')));
    await tester.pump();
    expect(opens, 1);

    final card = find.byKey(const Key('muscle-focus-card'));
    await tester.scrollUntilVisible(card, 180, scrollable: find.byType(Scrollable));
    await tester.tap(card);
    await tester.pump();
    expect(opens, 2);
  });

  for (final brightness in Brightness.values) {
    testWidgets('home has no overflow at 320x568 with SafeArea inset in ${brightness.name} mode', (tester) async {
      await _pumpHome(
        tester,
        brightness: brightness,
        size: const Size(320, 568),
        topInset: 48,
      );
      expect(tester.takeException(), isNull);
      await tester.drag(find.byKey(const Key('home-screen')), const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('expanded muscle map has no overflow at 320x568 in ${brightness.name} mode', (tester) async {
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
    });
  }

  testWidgets('expanded muscle map defaults to front male and toggles back/female', (tester) async {
    await _pumpExpandedMap(tester, data: _sampleActiveMap);

    MuscleMap currentMap() => tester.widget<MuscleMap>(find.byType(MuscleMap));
    expect(currentMap().side, BodySide.front);
    expect(currentMap().gender, BodyGender.male);

    await tester.tap(find.byKey(const Key('muscle-map-control-back')));
    await tester.pumpAndSettle();
    expect(currentMap().side, BodySide.back);

    await tester.tap(find.byKey(const Key('muscle-map-control-female')));
    await tester.pumpAndSettle();
    expect(currentMap().gender, BodyGender.female);
  });

  testWidgets('expanded muscle map shows neutral map with retry when unavailable and recovers on retry', (tester) async {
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
  });

  testWidgets('HomePage navigates to expanded map, refreshes updates, and clears on account switch', (tester) async {
    final today = DateTime.now();
    final localTodayIso =
        '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}T18:00:00';
    final authRepo = _SwitchableAuthRepository(
      const AuthUser(uid: 'user-a', email: 'a@example.com', displayName: 'Efe'),
    );
    addTearDown(authRepo.dispose);

    final progressRepo = FakeProgressRepository(bodyMap: _sampleStartingMap);
    final profileRepo = FakeProfileRepository(profile: {'displayName': 'Efe Aytemur'});
    final planRepo = FakePlanRepository(
      scheduledSessions: [
        {'localStart': localTodayIso, 'cancelledAtUtc': null, 'completedWorkoutId': null},
      ],
    );
    final homeKey = GlobalKey<HomePageState>();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(authRepo),
          progressRepositoryProvider.overrideWithValue(progressRepo),
          profileRepositoryProvider.overrideWithValue(profileRepo),
          planRepositoryProvider.overrideWithValue(planRepo),
          workoutRepositoryProvider.overrideWithValue(FakeWorkoutRepository()),
        ],
        child: MaterialApp(
          theme: buildGymTheme(Brightness.light),
          darkTheme: buildGymTheme(Brightness.dark),
          themeMode: ThemeMode.dark,
          home: HomePage(key: homeKey),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('EFE'), findsOneWidget);
    // expect(find.text("Ready for today's planned workout?"), findsOneWidget);

    // Open expanded muscle map route from HomePage and verify no Material/Scaffold crash.
    await tester.tap(find.byKey(const Key('muscle-map-preview')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('muscle-map-screen')), findsOneWidget);
    expect(find.byType(MuscleMap), findsOneWidget);

    await tester.tap(find.byKey(const Key('muscle-map-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home-screen')), findsOneWidget);

    // Simulate completed planned session & edited workout set counts after refresh.
    planRepo.scheduledSessions = [
      {'localStart': localTodayIso, 'cancelledAtUtc': null, 'completedWorkoutId': 'w-1'},
    ];
    progressRepo.bodyMap = _sampleActiveMap;
    await homeKey.currentState!.refresh();
    await tester.pumpAndSettle();

    // expect(find.text("Today's planned workout is complete. Great work."), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('12 sets'),
      250,
      scrollable: find.byType(Scrollable),
    );
    expect(find.text('12 sets'), findsOneWidget);

    // Switching signed-in account clears prior user's profile and loads the new account.
    profileRepo.profile = {'displayName': 'Deniz'};
    planRepo.scheduledSessions = const [];
    progressRepo.bodyMap = _sampleRestingMap;
    authRepo.emitUser(
      const AuthUser(uid: 'user-b', email: 'b@example.com', displayName: 'Deniz'),
    );
    await tester.pumpAndSettle();

    expect(find.text('DENIZ'), findsOneWidget);
    expect(find.text('EFE'), findsNothing);
    expect(find.text('12 sets'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pumpHome(
  WidgetTester tester, {
  Brightness brightness = Brightness.dark,
  VoidCallback? onOpenMuscleMap,
  Size size = const Size(390, 844),
  double topInset = 0,
  BodyMapData? bodyMap = _sampleActiveMap,
  bool bodyMapUnavailable = false,
  int? streak = 3,
  DateTime? now,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    theme: buildGymTheme(Brightness.light),
    darkTheme: buildGymTheme(Brightness.dark),
    themeMode: brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          padding: EdgeInsets.only(top: topInset),
        ),
        child: Scaffold(
          body: HomeTab(
            completedWorkoutIndexes: const {0, 1},
            onToggleWorkout: (_) {},
            onOpenMuscleMap: onOpenMuscleMap ?? () {},
            displayName: 'Ahmet',
            motivation: "Ready for today's planned workout?",
            streak: streak,
            bodyMapUnavailable: bodyMapUnavailable,
            bodyMap: bodyMap,
            now: now,
          ),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> _pumpExpandedMap(
  WidgetTester tester, {
  Brightness brightness = Brightness.dark,
  Size size = const Size(390, 844),
  BodyMapData? data,
  bool unavailable = false,
  ProgressRepository? progressRepository,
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
        themeMode: brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
        home: MuscleMapScreen(
          data: data,
          unavailable: unavailable,
          onBack: () {},
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
