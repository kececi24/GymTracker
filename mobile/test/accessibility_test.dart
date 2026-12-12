import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:gymtracker/core/storage/local_workout_repository.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/goals_preferences/goals_preferences_models.dart';
import 'package:gymtracker/features/goals_preferences/goals_preferences_repository.dart';
import 'package:gymtracker/features/goals_preferences/goals_preferences_screen.dart';
import 'package:gymtracker/features/history/progress_repository.dart';

import 'support/test_harness.dart';

const _phone = Size(390, 844);

double _ratio(Color foreground, Color background) {
  final a = foreground.computeLuminance();
  final b = background.computeLuminance();
  final lighter = a > b ? a : b;
  final darker = a > b ? b : a;
  return (lighter + 0.05) / (darker + 0.05);
}

void _expectContrast(Color foreground, Color background, String label) {
  final ratio = _ratio(foreground, background);
  expect(
    ratio,
    greaterThanOrEqualTo(4.5),
    reason: '$label contrast is ${ratio.toStringAsFixed(2)}:1',
  );
}

Color _radarLabelOn(GymColors colors, Color background) =>
    Color.alphaBlend(colors.radarLabel, background);

Future<void> _usePhone(WidgetTester tester, {double textScale = 2}) async {
  tester.view.physicalSize = _phone;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Future<void> _signIn(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const ValueKey('entry-sign-in')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('entry-sign-in')));
  await tester.pumpAndSettle();

  await tester.enterText(
    find.byKey(const ValueKey('auth-email')),
    'ahmet@example.com',
  );
  await tester.enterText(
    find.byKey(const ValueKey('auth-password')),
    'secret123',
  );
  await tester.ensureVisible(find.byKey(const ValueKey('auth-submit')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('auth-submit')));
  await tester.pumpAndSettle();
}

ProgressData _richProgress() => ProgressData(
  weeks: [
    for (var index = 0; index < 8; index++)
      ProgressWeek(
        index % 3,
        1800 + index * 240.0,
        startDate: DateTime.utc(2026, 10, 19).add(Duration(days: 7 * index)),
      ),
  ],
  muscles: const [
    MuscleCount('Back', 12),
    MuscleCount('Chest', 9),
    MuscleCount('Shoulders', 6),
    MuscleCount('Arms', 8),
    MuscleCount('Core', 4),
    MuscleCount('Legs', 10),
  ],
  metrics: [
    ExerciseMetric(
      'Barbell Bench Press',
      [for (var index = 0; index < 8; index++) 65 + index * 2.5],
      exerciseId: 'barbell-bench-press',
      weeklyBestRepetitions: [
        for (var index = 0; index < 8; index++) 8 + index,
      ],
      bestLoadKg: 82.5,
      bestRepetitions: 15,
    ),
    ExerciseMetric(
      'Barbell Back Squat',
      [for (var index = 0; index < 8; index++) 80 + index * 5.0],
      exerciseId: 'barbell-back-squat',
      weeklyBestRepetitions: [
        for (var index = 0; index < 8; index++) 6 + index,
      ],
      bestLoadKg: 115,
      bestRepetitions: 13,
    ),
  ],
  history: [
    for (var index = 0; index < 3; index++)
      WorkoutHistory(
        DateTime.utc(2026, 12, 9).subtract(Duration(days: index * 3)),
        const [
          WorkoutHistorySet('barbell-bench-press', 10, 80),
          WorkoutHistorySet('barbell-back-squat', 8, 110),
        ],
      ),
  ],
  currentWeightKg: 78.4,
);

BodyMapData _richBodyMap() => BodyMapData(
  hasWorkoutHistory: true,
  groups: const [
    BodyMapGroup('Back', 12, 'strong'),
    BodyMapGroup('Chest', 9, 'active'),
    BodyMapGroup('Shoulders', 6, 'active'),
    BodyMapGroup('Arms', 8, 'active'),
    BodyMapGroup('Core', 4, 'starting'),
    BodyMapGroup('Legs', 10, 'strong'),
  ],
);

HomeSummaryData _richSummary(BodyMapData bodyMap) => HomeSummaryData(
  bodyMap: bodyMap,
  todaySession: const HomeTodaySession(
    source: 'scheduled',
    sessionId: 'session-1',
    programId: 'program-1',
    programVersionId: 'version-1',
    programName: 'Total Strength',
    localStart: '18:30',
    exercises: [
      HomePlannedExercise(
        exerciseId: 'barbell-bench-press',
        exerciseName: 'Barbell Bench Press',
        targetSets: 4,
        targetReps: 8,
        targetLoadKg: 80,
      ),
      HomePlannedExercise(
        exerciseId: 'barbell-back-squat',
        exerciseName: 'Barbell Back Squat',
        targetSets: 4,
        targetReps: 6,
        targetLoadKg: 110,
      ),
    ],
  ),
  weeklySummary: HomeWeeklySummary(
    sessions: 4,
    previousSessions: 3,
    totalSets: 54,
    previousTotalSets: 44,
    totalReps: 512,
    previousTotalReps: 430,
    volumeKg: 14820,
    previousVolumeKg: 12980,
    bodyweightReps: 86,
    previousBodyweightReps: 64,
    dailyActivity: const [
      HomeDailyActivity(
        label: 'M',
        sets: 12,
        reps: 120,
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
        sets: 16,
        reps: 150,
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
        sets: 14,
        reps: 132,
        sessions: 1,
        isToday: false,
      ),
      HomeDailyActivity(
        label: 'S',
        sets: 12,
        reps: 110,
        sessions: 1,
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
    weeklyVolumeTrend: const [4200, 6100, 5400, 7600, 8900, 7400, 9800, 14820],
    weeklyBodyweightTrend: const [20, 28, 24, 36, 42, 38, 52, 86],
  ),
  consistency: HomeConsistency(
    currentStreakDays: 5,
    bestStreakDays: 12,
    sessionsLast30Days: 14,
    sessionsThisWeek: 4,
    sessionsLastWeek: 3,
    last30Days: [for (var index = 0; index < 30; index++) index % 3 != 1],
  ),
  pendingInvitations: [
    HomePendingInvitation(
      invitationId: 'invite-1',
      sessionId: 'session-2',
      ownerUid: 'friend-1',
      ownerDisplayName: 'Deniz Yılmaz',
      startAtUtc: DateTime.utc(2026, 12, 12, 17),
      displayTimezone: 'Europe/Istanbul',
      programName: 'Upper Body Power',
    ),
  ],
);

class _RichWorkoutRepository extends FakeWorkoutRepository {
  _RichWorkoutRepository(super.local);

  @override
  Future<List<Map<String, dynamic>>> templates() async => [
    {
      'id': 'strength',
      'name': 'Total Strength',
      'description': 'Heavy compound session',
      'recommendedExperienceLevel': 'Intermediate',
      'exercises': [
        {
          'exerciseId': 'barbell-bench-press',
          'exerciseName': 'Barbell Bench Press',
          'targetSets': 4,
          'targetReps': 8,
          'targetLoadKg': 80,
        },
        {
          'exerciseId': 'barbell-back-squat',
          'exerciseName': 'Barbell Back Squat',
          'targetSets': 4,
          'targetReps': 6,
          'targetLoadKg': 110,
        },
      ],
    },
  ];

  @override
  Future<List<Map<String, dynamic>>> workouts() async => [
    {
      'id': 'workout-1',
      'performedAtUtc': '2026-12-09T18:30:00Z',
      'totalVolumeKg': 14820,
      'sets': [
        {
          'exerciseId': 'barbell-bench-press',
          'exerciseName': 'Barbell Bench Press',
          'repetitions': 8,
          'loadKg': 80,
        },
      ],
    },
  ];
}

class _GoalsRepository extends GoalsPreferencesRepository {
  _GoalsRepository() : super(Dio());

  @override
  Future<UserPreferences> loadPreferences() async => const UserPreferences(
    experienceLevel: 'Intermediate',
    availableEquipment: 'Full Gym',
    preferredTrainingStyles: 'Strength training',
    themePreference: 'dark',
    displayTimezone: 'Europe/Istanbul',
    workoutRemindersEnabled: true,
    defaultReminderLeadMinutes: 30,
    allowTracking: false,
    allowFriendRequests: true,
    allowWorkoutSharing: false,
  );

  @override
  Future<List<UserGoal>> listGoals() async => const [
    UserGoal(
      id: 'goal-1',
      goalType: GoalType.strength,
      title: 'Bench press 100 kg for five reps',
      targetMetric: '100 kg',
      targetDate: '2027-03-01',
      isPrimary: true,
    ),
    UserGoal(
      id: 'goal-2',
      goalType: GoalType.hypertrophy,
      title: 'Reach 74 kg bodyweight',
      targetMetric: '74 kg',
    ),
  ];
}

void main() {
  group('WCAG AA contrast', () {
    for (final brightness in Brightness.values) {
      test('$brightness palette meets 4.5:1 for normal text', () {
        final theme = buildGymTheme(brightness);
        final colors = theme.extension<GymColors>()!;
        final label = brightness.name;

        for (final background in [
          colors.page,
          colors.background,
          colors.card,
        ]) {
          _expectContrast(colors.text, background, '$label text');
          _expectContrast(colors.muted, background, '$label muted');
          _expectContrast(colors.accent, background, '$label accent');
          _expectContrast(colors.electric, background, '$label electric');
          _expectContrast(colors.purple, background, '$label purple');
          _expectContrast(colors.green, background, '$label green');
          _expectContrast(colors.amber, background, '$label amber');
          _expectContrast(colors.peach, background, '$label peach');
        }

        _expectContrast(colors.onAccent, colors.accent, '$label onAccent');
        _expectContrast(
          theme.colorScheme.onPrimary,
          theme.colorScheme.primary,
          '$label onPrimary',
        );
        _expectContrast(
          _radarLabelOn(colors, colors.card),
          colors.card,
          '$label radar label',
        );
      });
    }
  });

  group('200% text scaling', () {
    testWidgets('primary flows render without overflow', (tester) async {
      await _usePhone(tester);
      final bodyMap = _richBodyMap();
      final progress = _richProgress();
      await tester.pumpWidget(
        buildTestApp(
          progressRepository: FakeProgressRepository(
            bodyMap: bodyMap,
            progress: progress,
            summary: _richSummary(bodyMap),
          ),
          workoutRepositoryBuilder: (ref) =>
              _RichWorkoutRepository(ref.watch(localWorkoutRepositoryProvider)),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'entry screen');
      expect(find.byKey(const ValueKey('entry-screen')), findsOneWidget);

      await _signIn(tester);
      expect(tester.takeException(), isNull, reason: 'home screen');

      for (final tab in ['Progress', 'Workout', 'Plan', 'Profile', 'Home']) {
        await tester.tap(find.byKey(Key('dashboard-nav-$tab')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$tab screen');
      }

      await tester.tap(find.byKey(const Key('dashboard-nav-Workout')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('workout-library-launcher')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'workout library');

      await tester.ensureVisible(
        find.byKey(const Key('explore-Total Strength')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('explore-Total Strength')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'workout details');

      await tester.ensureVisible(find.text('USE THIS WORKOUT'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('USE THIS WORKOUT'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'loaded workout');
      expect(find.byKey(const Key('workout-name')), findsOneWidget);
    });

    testWidgets('goals and preferences render without overflow', (
      tester,
    ) async {
      await _usePhone(tester);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            goalsPreferencesRepositoryProvider.overrideWithValue(
              _GoalsRepository(),
            ),
          ],
          child: MaterialApp(
            theme: buildGymTheme(Brightness.dark),
            home: const GoalsPreferencesScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Bench press 100 kg for five reps'), findsOneWidget);
    });
  });

  group('labels and touch targets', () {
    testWidgets('bottom navigation exposes labels and 48 dp targets', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _usePhone(tester, textScale: 1);
      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();
      await _signIn(tester);

      for (final label in ['Home', 'Progress', 'Workout', 'Plan', 'Profile']) {
        final finder = find.byKey(Key('dashboard-nav-$label'));
        expect(find.bySemanticsLabel(label), findsWidgets);
        final size = tester.getSize(finder);
        expect(
          size.width,
          greaterThanOrEqualTo(48),
          reason: '$label width ${size.width}',
        );
        expect(
          size.height,
          greaterThanOrEqualTo(48),
          reason: '$label height ${size.height}',
        );
      }
      handle.dispose();
    });

    testWidgets('plan calendar controls are at least 48 dp', (tester) async {
      await _usePhone(tester, textScale: 1);
      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();
      await _signIn(tester);

      await tester.tap(find.byKey(const Key('dashboard-nav-Plan')));
      await tester.pumpAndSettle();

      for (final key in ['plan-open-calendar']) {
        final size = tester.getSize(find.byKey(Key(key)));
        expect(size.width, greaterThanOrEqualTo(48), reason: '$key width');
        expect(size.height, greaterThanOrEqualTo(48), reason: '$key height');
      }

      await tester.tap(find.byKey(const Key('plan-open-calendar')));
      await tester.pumpAndSettle();

      for (final key in [
        'calendar-previous-month',
        'calendar-next-month',
        'calendar-today',
      ]) {
        await tester.ensureVisible(find.byKey(Key(key)));
        await tester.pumpAndSettle();
        final size = tester.getSize(find.byKey(Key(key)));
        expect(size.width, greaterThanOrEqualTo(48), reason: '$key width');
        expect(size.height, greaterThanOrEqualTo(48), reason: '$key height');
      }
    });

    testWidgets('workout and library controls are at least 48 dp', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _usePhone(tester, textScale: 1);
      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();
      await _signIn(tester);

      await tester.tap(find.byKey(const Key('dashboard-nav-Workout')));
      await tester.pumpAndSettle();

      final launcher = tester.getSize(
        find.byKey(const Key('workout-library-launcher')),
      );
      expect(launcher.height, greaterThanOrEqualTo(48));

      await tester.tap(find.byKey(const Key('workout-library-launcher')));
      await tester.pumpAndSettle();
      final filter = tester.getSize(
        find.byKey(const Key('library-filter-All')),
      );
      expect(filter.height, greaterThanOrEqualTo(48), reason: 'library filter');
      await tester.tap(find.byKey(const Key('library-back')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('workout-library-launcher')));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('Back to workouts'), findsOneWidget);
      final back = tester.getSize(find.byKey(const Key('library-back')));
      expect(back.width, greaterThanOrEqualTo(48));
      expect(back.height, greaterThanOrEqualTo(48));

      final explore = tester.getSize(
        find.byKey(const Key('explore-Total Strength')),
      );
      expect(explore.width, greaterThanOrEqualTo(48));
      expect(explore.height, greaterThanOrEqualTo(48));
      handle.dispose();
    });

    testWidgets('progress view switch is at least 48 dp', (tester) async {
      await _usePhone(tester, textScale: 1);
      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();
      await _signIn(tester);

      await tester.tap(find.byKey(const Key('dashboard-nav-Progress')));
      await tester.pumpAndSettle();

      final switchButton = tester.getSize(
        find
            .ancestor(
              of: find.text('TRANSFORMATION'),
              matching: find.byType(InkWell),
            )
            .first,
      );
      expect(switchButton.height, greaterThanOrEqualTo(48));
    });

    testWidgets('primary auth actions target 48 dp', (tester) async {
      await _usePhone(tester, textScale: 1);
      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();

      for (final key in ['entry-create-account', 'entry-sign-in']) {
        await tester.ensureVisible(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
        final size = tester.getSize(find.byKey(ValueKey(key)));
        expect(size.height, greaterThanOrEqualTo(48), reason: key);
      }
    });
  });
}
