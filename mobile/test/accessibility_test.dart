import 'support/home_fixtures.dart' show revealHomeMap, returnHomeToTop;

import 'dart:ui' show Tristate;

import 'package:dio/dio.dart';
import 'package:gymtracker/features/plan/domain/plan_models.dart';
import 'package:gymtracker/features/workouts/domain/training_programs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:gymtracker/core/storage/local_workout_repository.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/auth/auth_providers.dart';
import 'package:gymtracker/features/auth/presentation/screens/email_verification_screen.dart';
import 'package:gymtracker/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:gymtracker/features/auth/data/password_reset_cooldown_store.dart';
import 'package:gymtracker/shared/widgets/gym_primary_button.dart';
import 'package:gymtracker/features/home/presentation/home_tab.dart';
import 'package:gymtracker/shared/training/muscle_map_screen.dart';
import 'package:gymtracker/features/profile/domain/goals_preferences_models.dart';
import 'package:gymtracker/features/profile/data/goals_preferences_repository.dart';
import 'package:gymtracker/features/progress/data/progress_repository.dart';
import 'package:gymtracker/features/progress/domain/home_summary_models.dart';
import 'package:gymtracker/features/progress/domain/progress_models.dart';
import 'package:gymtracker/features/onboarding/data/onboarding_draft_store.dart';
import 'package:gymtracker/features/onboarding/presentation/onboarding_screen.dart';
import 'package:gymtracker/features/onboarding/presentation/widgets/gym_story_editor.dart';
import 'package:gymtracker/features/onboarding/presentation/widgets/onboarding_widgets.dart';
import 'package:gymtracker/features/profile/presentation/screens/profile_screen.dart';
import 'package:gymtracker/features/profile/data/profile_repository.dart';
import 'package:gymtracker/features/workouts/data/workout_repository.dart';

import 'support/progress_studio_navigation.dart';
import 'support/test_harness.dart';

const _phone = Size(390, 844);
const _compactPhone = Size(320, 640);
const _keyboardPhone = Size(390, 480);

double _ratio(Color foreground, Color background) {
  final a = foreground.computeLuminance();
  final b = background.computeLuminance();
  final lighter = a > b ? a : b;
  final darker = a > b ? b : a;
  return (lighter + 0.05) / (darker + 0.05);
}

void _expectContrast(
  Color foreground,
  Color background,
  String label, {
  double minimum = 4.5,
}) {
  final ratio = _ratio(foreground, background);
  expect(
    ratio,
    greaterThanOrEqualTo(minimum),
    reason:
        '$label contrast is ${ratio.toStringAsFixed(2)}:1 (min ${minimum.toStringAsFixed(1)}:1)',
  );
}

Color _radarLabelOn(GymColors colors, Color background) =>
    Color.alphaBlend(colors.radarLabel, background);

Future<void> _useViewport(
  WidgetTester tester, {
  Size size = _phone,
  double textScale = 2.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

void _expectMinTouchTarget(
  WidgetTester tester,
  Finder finder,
  String label, {
  double minWidth = 48,
  double minHeight = 48,
}) {
  expect(finder, findsOneWidget, reason: '$label should be present');
  final size = tester.getSize(finder);
  expect(
    size.width,
    greaterThanOrEqualTo(minWidth),
    reason: '$label width ${size.width} < $minWidth',
  );
  expect(
    size.height,
    greaterThanOrEqualTo(minHeight),
    reason: '$label height ${size.height} < $minHeight',
  );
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
        (index % 3) + 2,
        1800 + index * 1240.0,
        startDate: DateTime.utc(2026, 10, 19).add(Duration(days: 7 * index)),
      ),
  ],
  muscles: const [
    MuscleCount('Back', 26),
    MuscleCount('Chest', 24),
    MuscleCount('Shoulders', 18),
    MuscleCount('Arms', 22),
    MuscleCount('Core', 14),
    MuscleCount('Legs', 24),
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

BodyMapData _richBodyMap() => const BodyMapData(
  hasWorkoutHistory: true,
  groups: [
    BodyMapGroup('Back', 26, 'strong'),
    BodyMapGroup('Chest', 24, 'strong'),
    BodyMapGroup('Shoulders', 18, 'building'),
    BodyMapGroup('Arms', 22, 'strong'),
    BodyMapGroup('Core', 14, 'building'),
    BodyMapGroup('Legs', 24, 'strong'),
  ],
);

HomeSummaryData _richSummary(
  BodyMapData bodyMap, {
  String sessionSource = 'scheduled',
  bool includeTodaySession = true,
}) => HomeSummaryData(
  bodyMap: bodyMap,
  todaySession: includeTodaySession
      ? HomeTodaySession(
          source: sessionSource,
          sessionId: 'session-1',
          programId: 'program-1',
          programVersionId: 'version-1',
          programName: 'Total Strength',
          localStart: '18:30',
          exercises: const [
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
        )
      : null,
  weeklySummary: const HomeWeeklySummary(
    sessions: 6,
    previousSessions: 5,
    totalSets: 128,
    previousTotalSets: 102,
    totalReps: 1450,
    previousTotalReps: 1180,
    volumeKg: 24820,
    previousVolumeKg: 19980,
    bodyweightReps: 186,
    previousBodyweightReps: 144,
    dailyActivity: [
      HomeDailyActivity(
        label: 'M',
        sets: 24,
        reps: 280,
        sessions: 1,
        isToday: false,
      ),
      HomeDailyActivity(
        label: 'T',
        sets: 20,
        reps: 210,
        sessions: 1,
        isToday: false,
      ),
      HomeDailyActivity(
        label: 'W',
        sets: 26,
        reps: 310,
        sessions: 1,
        isToday: false,
      ),
      HomeDailyActivity(
        label: 'T',
        sets: 18,
        reps: 190,
        sessions: 1,
        isToday: false,
      ),
      HomeDailyActivity(
        label: 'F',
        sets: 22,
        reps: 240,
        sessions: 1,
        isToday: false,
      ),
      HomeDailyActivity(
        label: 'S',
        sets: 18,
        reps: 220,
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
    weeklyVolumeTrend: [8200, 11100, 13400, 15600, 17900, 18400, 19980, 24820],
    weeklyBodyweightTrend: [60, 88, 94, 116, 132, 138, 144, 186],
  ),
  consistency: HomeConsistency(
    currentStreakDays: 12,
    bestStreakDays: 24,
    sessionsLast30Days: 22,
    sessionsThisWeek: 6,
    sessionsLastWeek: 5,
    last30Days: [for (var index = 0; index < 30; index++) index % 3 != 1],
  ),
  pendingInvitations: [
    HomePendingInvitation(
      invitationId: 'invite-1',
      sessionId: 'session-2',
      ownerUid: 'friend-1',
      ownerDisplayName: 'Deniz Yilmaz',
      startAtUtc: DateTime.utc(2026, 12, 12, 17),
      displayTimezone: 'Europe/Istanbul',
      programName: 'Upper Body Power',
    ),
  ],
);

FakePlanRepository _richPlanRepository() {
  final today = DateTime.now();
  return FakePlanRepository(
    scheduledSessions: [
      ScheduledSession(
        id: 'scheduled-1',
        programVersionId: 'version-1',
        localStart: DateTime(today.year, today.month, today.day, 18, 30),
        reminderLeadMinutes: 30,
      ),
    ],
    versions: const {
      'version-1': TrainingProgram(
        id: 'program-1',
        versionId: 'version-1',
        name: 'Total Strength',
        category: 'Intermediate',
        description: 'Heavy compound session',
        moves: ['Barbell Bench Press', 'Barbell Back Squat'],
        exerciseIds: ['barbell-bench-press', 'barbell-back-squat'],
        targetSets: [4, 4],
        targetReps: [8, 6],
        targetLoads: [80, 110],
        accent: Color(0xFFFF3D00),
      ),
    },
  );
}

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
      'totalVolumeKg': 24820,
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
  group('Brand color freeze & WCAG AA contrast', () {
    test('brand tokens remain frozen to main palette values', () {
      expect(GymColors.dark.accent, const Color(0xFFFF3D00));
      expect(GymColors.dark.muted, const Color(0xFF9292AE));
      expect(GymColors.light.accent, const Color(0xFFCC2E00));
      expect(GymColors.light.muted, const Color(0xFF58586E));
    });

    test(
      'all live palettes retain readable action text and selected controls',
      () {
        for (final palette in GymViaPalette.values) {
          for (final brightness in Brightness.values) {
            final theme = buildGymTheme(brightness, palette: palette);
            final colors = theme.extension<GymColors>()!;
            for (final backdrop in [
              colors.background,
              colors.card,
              Color.alphaBlend(colors.accentSoft, colors.card),
            ]) {
              _expectContrast(
                colors.accent,
                backdrop,
                '${palette.label} $brightness accent',
              );
            }
            _expectContrast(
              theme.colorScheme.onPrimary,
              colors.accent,
              '${palette.label} $brightness button label',
            );
          }
        }
      },
    );

    test('dark palette meets WCAG AA contrast targets', () {
      final theme = buildGymTheme(Brightness.dark);
      final colors = theme.extension<GymColors>()!;

      for (final background in [colors.page, colors.background, colors.card]) {
        _expectContrast(colors.text, background, 'dark text on $background');
        _expectContrast(colors.muted, background, 'dark muted on $background');
        _expectContrast(
          colors.accent,
          background,
          'dark accent on $background',
        );
        _expectContrast(
          colors.electric,
          background,
          'dark electric on $background',
        );
        _expectContrast(
          colors.purple,
          background,
          'dark purple on $background',
        );
        _expectContrast(colors.green, background, 'dark green on $background');
        _expectContrast(colors.amber, background, 'dark amber on $background');
        _expectContrast(colors.peach, background, 'dark peach on $background');
        _expectContrast(
          colors.yellow,
          background,
          'dark yellow on $background',
        );
        _expectContrast(colors.red, background, 'dark red on $background');
      }

      _expectContrast(
        _radarLabelOn(colors, colors.card),
        colors.card,
        'dark radar label on card',
      );

      // White text on frozen #FF3D00 accent CTA is 3.55:1 (>= 3.0:1 FR-25 acceptance).
      _expectContrast(
        Colors.white,
        colors.accent,
        'dark white on #FF3D00',
        minimum: 3.0,
      );
    });

    test('light palette meets WCAG AA contrast targets', () {
      final theme = buildGymTheme(Brightness.light);
      final colors = theme.extension<GymColors>()!;

      for (final background in [colors.background, colors.card]) {
        _expectContrast(colors.text, background, 'light text on $background');
        _expectContrast(colors.muted, background, 'light muted on $background');
        _expectContrast(
          colors.accent,
          background,
          'light accent on $background',
        );
        _expectContrast(
          colors.electric,
          background,
          'light electric on $background',
        );
        _expectContrast(
          colors.purple,
          background,
          'light purple on $background',
        );
        _expectContrast(colors.green, background, 'light green on $background');
        _expectContrast(colors.amber, background, 'light amber on $background');
        _expectContrast(colors.peach, background, 'light peach on $background');
        _expectContrast(
          colors.yellow,
          background,
          'light yellow on $background',
        );
        _expectContrast(colors.red, background, 'light red on $background');
      }

      _expectContrast(colors.text, colors.page, 'light text on page');
      _expectContrast(colors.muted, colors.page, 'light muted on page');
      _expectContrast(
        Colors.white,
        colors.accent,
        'light white on #CC2E00',
        minimum: 4.5,
      );
      _expectContrast(
        _radarLabelOn(colors, colors.card),
        colors.card,
        'light radar label on card',
      );

      for (final (name, token) in [
        ('accent', colors.accent),
        ('electric', colors.electric),
        ('purple', colors.purple),
        ('green', colors.green),
        ('amber', colors.amber),
        ('peach', colors.peach),
      ]) {
        _expectContrast(
          token,
          colors.page,
          'light $name on outer page edge',
          minimum: 3.0,
        );
      }
    });
  });

  group('200% text scaling and responsive edge cases', () {
    testWidgets(
      'primary flows with extreme weekly counts render without overflow at 200%',
      (tester) async {
        await _useViewport(tester, size: _phone, textScale: 2.0);
        final bodyMap = _richBodyMap();
        final progress = _richProgress();
        await tester.pumpWidget(
          buildTestApp(
            progressRepository: FakeProgressRepository(
              bodyMap: bodyMap,
              progress: progress,
              summary: _richSummary(bodyMap),
            ),
            planRepository: _richPlanRepository(),
            goalsPreferencesRepository: _GoalsRepository(),
            workoutRepositoryFactory: _RichWorkoutRepository.new,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'entry screen');
        expect(find.byKey(const ValueKey('entry-screen')), findsOneWidget);

        await _signIn(tester);
        expect(tester.takeException(), isNull, reason: 'home screen');

        // Scroll Home to exercise smart banners, 3-digit sets/reps bento cards, and consistency.
        await tester.scrollUntilVisible(
          find.byKey(const Key('home-consistency-card')),
          240,
          scrollable: find.descendant(
            of: find.byKey(const Key('home-screen')),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'home scrolled');

        // Progress + Progress Detail
        await tester.tap(find.byKey(const Key('dashboard-nav-Progress')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'progress screen');

        await openProgressHistory(tester);
        final progressScrollable = find.descendant(
          of: find.byKey(const Key('progress-screen')),
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          find.text('Barbell Bench Press'),
          240,
          scrollable: progressScrollable,
        );
        await tester.pumpAndSettle();
        // More than one PR card can be prebuilt above the viewport. Open
        // the actual exercise we scrolled to, not the first cached load tile.
        final exerciseName = find.text('Barbell Bench Press');
        await Scrollable.ensureVisible(
          tester.element(exerciseName),
          alignment: .5,
        );
        await tester.pumpAndSettle();
        await tester.tap(exerciseName.hitTestable());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'progress detail');
        expect(
          find.byKey(const Key('progress-exercise-record-sheet')),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const Key('progress-exercise-record-close')),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'progress back');

        // Workout -> Library -> Details -> Loaded Workout
        await tester.tap(find.byKey(const Key('dashboard-nav-Workout')));
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'workout screen');

        await tester.ensureVisible(
          find.byKey(const Key('workout-hub-library')),
        );
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.byKey(const Key('workout-hub-library')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'workout library');

        await tester.tap(find.byKey(const Key('workout-library-templates')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('explore-Total Strength')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('explore-Total Strength')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'workout details');

        await tester.tap(find.text('Start Workout'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'loaded workout');
        expect(find.byKey(const Key('workout-name')), findsOneWidget);

        // Plan -> Plan Calendar
        await tester.tap(find.byKey(const Key('dashboard-nav-Plan')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'plan screen');

        await tester.tap(find.byKey(const Key('plan-open-calendar')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'plan calendar');

        // Profile -> Goals & Preferences
        await tester.tap(find.byKey(const Key('dashboard-nav-Profile')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'profile screen');

        final profileScrollable = find.descendant(
          of: find.byKey(const Key('profile-screen')),
          matching: find.byType(Scrollable),
        );
        final goalsCard = find.byKey(
          const ValueKey('profile-manage-goals-prefs'),
        );
        await tester.scrollUntilVisible(
          goalsCard,
          240,
          scrollable: profileScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(goalsCard);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'goals and preferences');
        expect(find.text('EXPERIENCE LEVEL'), findsOneWidget);
        await tester.tap(find.byKey(const Key('goals-preferences-mode-goals')));
        await tester.pumpAndSettle();
        expect(find.text('Bench press 100 kg for five reps'), findsOneWidget);
      },
    );

    testWidgets(
      'Home TodayWorkoutCard recent_program and fallback variants render without overflow at 200%',
      (tester) async {
        await _useViewport(tester, size: _phone, textScale: 2.0);
        final bodyMap = _richBodyMap();
        final progress = _richProgress();

        await tester.pumpWidget(
          buildTestApp(
            progressRepository: FakeProgressRepository(
              bodyMap: bodyMap,
              progress: progress,
              summary: _richSummary(bodyMap, sessionSource: 'recent_program'),
            ),
            workoutRepositoryFactory: _RichWorkoutRepository.new,
          ),
        );
        await tester.pumpAndSettle();
        await _signIn(tester);
        expect(
          tester.takeException(),
          isNull,
          reason: 'home recent_program card at 200%',
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await tester.pumpWidget(
          buildTestApp(
            progressRepository: FakeProgressRepository(
              bodyMap: bodyMap,
              progress: progress,
              summary: _richSummary(bodyMap, includeTodaySession: false),
            ),
            workoutRepositoryFactory: _RichWorkoutRepository.new,
          ),
        );
        await tester.pumpAndSettle();
        await _signIn(tester);
        expect(
          tester.takeException(),
          isNull,
          reason: 'home fallback workout card at 200%',
        );
      },
    );

    testWidgets(
      'auth edge cases (forgot password, email sent resent banner, email verification) render without overflow at 200%',
      (tester) async {
        await _useViewport(tester, size: _phone, textScale: 2.0);
        final authRepo = FakeAuthRepository(
          requireEmailVerification: true,
          passwordResetCooldown: Duration.zero,
        );

        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('forgot-password-scope'),
            overrides: [
              authRepositoryProvider.overrideWithValue(authRepo),
              passwordResetCooldownStoreProvider.overrideWithValue(
                PasswordResetCooldownStore.inMemory(),
              ),
            ],
            child: MaterialApp(
              theme: buildGymTheme(Brightness.dark),
              home: const ForgotPasswordScreen(
                initialEmail: 'ahmet@example.com',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'forgot password');
        expect(
          find.byKey(const ValueKey('forgot-password-screen')),
          findsOneWidget,
        );

        // Submit to navigate to EmailSentScreen and trigger resent banner.
        final submit = find.byKey(const ValueKey('forgot-password-submit'));
        await tester.ensureVisible(submit);
        await tester.pumpAndSettle();
        await tester.tap(submit);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('email-sent-screen')), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'email sent initial');

        final resend = find.byKey(const ValueKey('email-sent-resend'));
        await tester.ensureVisible(resend);
        await tester.pumpAndSettle();
        await tester.tap(resend);
        await tester.pumpAndSettle();
        expect(find.text('Reset link sent again'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'email sent resent');

        // Render EmailVerificationScreen at 200% and exercise status banner too.
        await authRepo.signInWithEmail(
          email: 'ahmet@example.com',
          password: 'Password123!',
        );
        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('email-verification-scope'),
            overrides: [authRepositoryProvider.overrideWithValue(authRepo)],
            child: MaterialApp(
              theme: buildGymTheme(Brightness.dark),
              home: const EmailVerificationScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('email-verification-screen')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull, reason: 'email verification');

        final checkButton = find.byKey(const ValueKey('verify-check-button'));
        await tester.ensureVisible(checkButton);
        await tester.pumpAndSettle();
        await tester.tap(checkButton);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('verify-status-message')),
          findsOneWidget,
        );
        expect(
          tester.takeException(),
          isNull,
          reason: 'email verification status',
        );
      },
    );

    testWidgets(
      'redesigned onboarding flow (welcome, age/sex, goal, imperial height/weight, setup, styles, coach story) renders without overflow at 200%',
      (tester) async {
        await _useViewport(tester, size: _phone, textScale: 2.0);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              profileRepositoryProvider.overrideWithValue(
                FakeProfileRepository(),
              ),
              goalsPreferencesRepositoryProvider.overrideWithValue(
                FakeHarnessGoalsPreferencesRepository(),
              ),
              onboardingDraftStoreProvider.overrideWithValue(
                OnboardingDraftStore(
                  readRaw: (_) async => null,
                  writeRaw: (_, _) async {},
                  deleteRaw: (_) async {},
                ),
              ),
            ],
            child: MaterialApp(
              theme: buildGymTheme(Brightness.dark),
              home: OnboardingScreen(
                initialProfile: const {
                  'displayName': 'Ahmet Demir',
                  'displayTimezone': 'Europe/Istanbul',
                },
                fallbackDisplayName: 'Ahmet Demir',
                currentTheme: ThemeMode.dark,
                onThemePreview: (_) {},
                onSkip: () {},
                onComplete: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'onboarding welcome');

        // Step 0: Welcome
        final startBtn = find.byKey(const ValueKey('onboarding-welcome-start'));
        await tester.ensureVisible(startBtn);
        await tester.pumpAndSettle();
        await tester.tap(startBtn);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'onboarding age & sex');

        // Step 1: Age & Sex
        final sexMale = find.byKey(const ValueKey('onboarding-sex-male'));
        await tester.ensureVisible(sexMale);
        await tester.pumpAndSettle();
        await tester.tap(sexMale);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'onboarding goal step');

        // Step 2: Goal
        final goalChoice = find.byKey(
          const ValueKey('onboarding-goal-strength'),
        );
        await tester.ensureVisible(goalChoice);
        await tester.pumpAndSettle();
        await tester.tap(goalChoice);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'onboarding height');

        // Step 3: Height (switch to imperial ft · in)
        final ftToggle = find.text('ft · in');
        await tester.ensureVisible(ftToggle);
        await tester.pumpAndSettle();
        await tester.tap(ftToggle);
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'onboarding imperial height ruler',
        );
        await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'onboarding weight');

        // Step 4: Weight (switch to lb)
        final lbToggle = find.text('lb');
        await tester.ensureVisible(lbToggle);
        await tester.pumpAndSettle();
        await tester.tap(lbToggle);
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'onboarding imperial weight ruler',
        );
        await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
        await tester.pumpAndSettle();

        // Step 5: Combined Setup (Experience level + Equipment)
        final level = find.byKey(
          const ValueKey('onboarding-level-intermediate'),
        );
        await tester.ensureVisible(level);
        await tester.pumpAndSettle();
        await tester.tap(level);
        await tester.pumpAndSettle();
        final equip = find.byKey(const ValueKey('onboarding-equip-full-gym'));
        await tester.ensureVisible(equip);
        await tester.pumpAndSettle();
        await tester.tap(equip);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'onboarding setup step');
        await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
        await tester.pumpAndSettle();

        // Step 6: Training styles (skip)
        expect(
          tester.takeException(),
          isNull,
          reason: 'onboarding training styles step',
        );
        await tester.tap(find.byKey(const ValueKey('onboarding-skip-step')));
        await tester.pumpAndSettle();

        // Step 7: Inline Coach Story
        expect(
          find.byKey(const ValueKey('onboarding-gym-story')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('onboarding-finish')), findsOneWidget);
        expect(
          tester.takeException(),
          isNull,
          reason: 'onboarding inline gym story at 200%',
        );

        // GymStoryEditor in a short 390x480 keyboard-open viewport at 200%.
        tester.view.physicalSize = _keyboardPhone;
        await tester.pumpWidget(
          MaterialApp(
            theme: buildGymTheme(Brightness.dark),
            home: const GymStoryEditor(
              initialText: 'I train four days per week and focus on strength.',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('onboarding-gym-story')),
          findsOneWidget,
        );
        expect(
          tester.takeException(),
          isNull,
          reason: 'GymStoryEditor at 390x480 and 200%',
        );
      },
    );

    testWidgets(
      'profile page with long name, add-photo prompt, and delete account sheet render without overflow at 200%',
      (tester) async {
        await _useViewport(tester, size: _phone, textScale: 2.0);
        final authRepo = FakeAuthRepository();
        await authRepo.signInWithEmail(
          email: 'alexander.montgomery@example.com',
          password: 'Password123!',
        );

        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('profile-long-name-scope'),
            overrides: [
              authRepositoryProvider.overrideWithValue(authRepo),
              profileRepositoryProvider.overrideWithValue(
                FakeProfileRepository(
                  profile: const {
                    'displayName':
                        'Alexander Bartholomew Montgomery-Wellington III',
                    'experienceLevel': 'Intermediate',
                    'primaryGoal': 'Build strength and consistency year-round',
                    'availableEquipment': 'Full Gym, Kettlebells, Pull-Up Bar',
                    'preferredTrainingStyles':
                        'Strength training, Hypertrophy, Conditioning',
                    'workoutRemindersEnabled': true,
                    'defaultReminderLeadMinutes': 30,
                    'displayTimezone': 'Europe/Istanbul',
                    'createdAtUtc': '2025-01-15T10:00:00Z',
                  },
                ),
              ),
              progressRepositoryProvider.overrideWithValue(
                FakeProgressRepository(progress: _richProgress()),
              ),
              goalsPreferencesRepositoryProvider.overrideWithValue(
                FakeHarnessGoalsPreferencesRepository(),
              ),
              inMemoryWorkoutDatabaseOverride(),
              workoutRepositoryProvider.overrideWith(
                (ref) => _RichWorkoutRepository(
                  ref.watch(localWorkoutRepositoryProvider),
                ),
              ),
            ],
            child: MaterialApp(
              theme: buildGymTheme(Brightness.dark),
              home: Scaffold(
                body: ProfileScreen(
                  themeMode: ThemeMode.dark,
                  onThemeChanged: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final profileScrollable = find.descendant(
          of: find.byKey(const Key('profile-screen')),
          matching: find.byType(Scrollable),
        );
        final photoPrompt = find.byKey(const Key('profile-add-photo-prompt'));
        await tester.scrollUntilVisible(
          photoPrompt,
          200,
          scrollable: profileScrollable,
        );
        await tester.pumpAndSettle();
        expect(photoPrompt, findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'profile long name');
        final deleteCard = find.byKey(const ValueKey('profile-delete-account'));
        await tester.scrollUntilVisible(
          deleteCard,
          240,
          scrollable: profileScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(deleteCard);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('delete-account-sheet-title')),
          findsOneWidget,
        );
        expect(
          tester.takeException(),
          isNull,
          reason: 'delete account sheet at 200%',
        );
      },
    );

    testWidgets(
      'compact 320x640 viewport preserves 48 dp touch targets on ForgotPasswordScreen and onboarding buttons without overflow',
      (tester) async {
        await _useViewport(tester, size: _compactPhone, textScale: 1.0);

        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('entry-forgot-password-scope'),
            overrides: [
              authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
              passwordResetCooldownStoreProvider.overrideWithValue(
                PasswordResetCooldownStore.inMemory(),
              ),
            ],
            child: MaterialApp(
              theme: buildGymTheme(Brightness.dark),
              home: const ForgotPasswordScreen(
                initialEmail: 'ahmet@example.com',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'compact forgot screen');

        _expectMinTouchTarget(
          tester,
          find.byKey(const ValueKey('forgot-password-back-icon')),
          'compact forgot password back button',
        );
        _expectMinTouchTarget(
          tester,
          find.byKey(const ValueKey('forgot-password-submit')),
          'compact GymPrimaryButton',
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: buildGymTheme(Brightness.dark),
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OnboardingOutlineButton(
                      buttonKey: const ValueKey('compact-outline-btn'),
                      label: 'SKIP FOR NOW',
                      scale: 0.75,
                      onPressed: () {},
                    ),
                    const SizedBox(height: 12),
                    GymPrimaryButton(
                      buttonKey: const ValueKey('compact-primary-btn'),
                      label: 'CONTINUE',
                      scale: 0.75,
                      onPressed: () {},
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'compact CTA buttons');

        _expectMinTouchTarget(
          tester,
          find.byKey(const ValueKey('compact-outline-btn')),
          'compact OnboardingOutlineButton',
        );
        _expectMinTouchTarget(
          tester,
          find.byKey(const ValueKey('compact-primary-btn')),
          'compact GymPrimaryButton (s=0.75)',
        );
      },
    );
  });

  group('Semantics labels & >= 48x48 dp touch targets', () {
    testWidgets('bottom navigation exposes labels and >= 48x48 dp targets', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _useViewport(tester, size: _phone, textScale: 1.0);
      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();
      await _signIn(tester);

      for (final label in ['Home', 'Progress', 'Workout', 'Plan', 'Profile']) {
        final finder = find.byKey(Key('dashboard-nav-$label'));
        expect(find.bySemanticsLabel(label), findsWidgets);
        _expectMinTouchTarget(tester, finder, 'bottom nav $label');
      }
      handle.dispose();
    });

    testWidgets(
      'entry and forgot password primary controls meet >= 48 dp targets',
      (tester) async {
        await _useViewport(tester, size: _phone, textScale: 1.0);
        await tester.pumpWidget(buildTestApp());
        await tester.pumpAndSettle();

        for (final key in ['entry-create-account', 'entry-sign-in']) {
          final finder = find.byKey(ValueKey(key));
          await tester.ensureVisible(finder);
          await tester.pumpAndSettle();
          _expectMinTouchTarget(tester, finder, key);
        }

        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('entry-forgot-password-scope'),
            overrides: [
              authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
              passwordResetCooldownStoreProvider.overrideWithValue(
                PasswordResetCooldownStore.inMemory(),
              ),
            ],
            child: MaterialApp(
              theme: buildGymTheme(Brightness.dark),
              home: const ForgotPasswordScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        _expectMinTouchTarget(
          tester,
          find.byKey(const ValueKey('forgot-password-back-icon')),
          'forgot-password-back-icon',
        );
      },
    );

    testWidgets(
      'Home controls and MuscleMapScreen expose semantics and >= 48 dp targets',
      (tester) async {
        final handle = tester.ensureSemantics();
        await _useViewport(tester, size: _phone, textScale: 1.0);
        final bodyMap = _richBodyMap();
        final summary = _richSummary(bodyMap, sessionSource: 'recent_program');

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: buildGymTheme(Brightness.dark),
              home: Scaffold(
                body: HomeTab(
                  onOpenMuscleMap: () {},
                  displayName: 'Ahmet',
                  motivation: 'Keep pushing',
                  bodyMap: bodyMap,
                  bodyMapUnavailable: false,
                  streak: 5,
                  summary: summary,
                  pendingSyncCount: 2,
                  onSyncNow: () {},
                  onRespondInvitation: (_, _) {},
                  onStartScheduled: (_) {},
                  onStartProgram: (_) {},
                  onOpenWorkouts: () {},
                  onOpenPlan: () {},
                  onOpenProgress: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await revealHomeMap(tester);
        // Full weekly map semantics + touch targets
        expect(
          find.bySemanticsLabel('Open expanded weekly muscle map'),
          findsWidgets,
        );
        final muscleMapButton = find
            .ancestor(
              of: find.text('MUSCLE MAP'),
              matching: find.byType(InkWell),
            )
            .first;
        _expectMinTouchTarget(tester, muscleMapButton, 'MUSCLE MAP button');
        await returnHomeToTop(tester);

        final scrollable = find.byType(Scrollable).first;
        for (final (keyName, finder) in [
          ('home-sync-now', find.byKey(const Key('home-sync-now'))),
          (
            'home-invite-accept-invite-1',
            find.byKey(const Key('home-invite-accept-invite-1')),
          ),
          (
            'home-invite-decline-invite-1',
            find.byKey(const Key('home-invite-decline-invite-1')),
          ),
          ('home-start-workout', find.byKey(const Key('home-start-workout'))),
          (
            'home-schedule-session',
            find.byKey(const Key('home-schedule-session')),
          ),
        ]) {
          await tester.scrollUntilVisible(finder, 200, scrollable: scrollable);
          await tester.pumpAndSettle();
          _expectMinTouchTarget(tester, finder, keyName);
        }

        // Expanded MuscleMapScreen semantics summary
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: buildGymTheme(Brightness.dark),
              home: MuscleMapScreen(onBack: () {}, data: bodyMap),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.bySemanticsLabel(
            RegExp(r'Front male weekly muscle map\. Back: 26 sets'),
          ),
          findsOneWidget,
        );
        _expectMinTouchTarget(
          tester,
          find.byKey(const Key('muscle-map-back')),
          'muscle-map-back',
        );
        handle.dispose();
      },
    );

    testWidgets('Plan and calendar controls are at least 48x48 dp', (
      tester,
    ) async {
      await _useViewport(tester, size: _phone, textScale: 1.0);
      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();
      await _signIn(tester);

      await tester.tap(find.byKey(const Key('dashboard-nav-Plan')));
      await tester.pumpAndSettle();

      _expectMinTouchTarget(
        tester,
        find.byKey(const Key('plan-open-calendar')),
        'plan-open-calendar',
      );

      final today = DateTime.now();
      final monday = today.subtract(Duration(days: today.weekday - 1));
      final mondayKey = Key(
        'plan-day-${monday.year}-${monday.month}-${monday.day}',
      );
      _expectMinTouchTarget(
        tester,
        find.byKey(mondayKey),
        'Plan weekly strip day tile',
      );

      final seeAll = find
          .ancestor(of: find.text('See All'), matching: find.byType(InkWell))
          .first;
      await tester.ensureVisible(seeAll);
      await tester.pumpAndSettle();
      _expectMinTouchTarget(tester, seeAll, 'Plan See All');

      await tester.tap(find.byKey(const Key('plan-open-calendar')));
      await tester.pumpAndSettle();

      for (final key in [
        'calendar-previous-month',
        'calendar-next-month',
        'calendar-today',
      ]) {
        final finder = find.byKey(Key(key));
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        _expectMinTouchTarget(tester, finder, key);
      }
    });

    testWidgets(
      'Workout, Library, and active workout controls expose semantics and >= 48 dp targets',
      (tester) async {
        final handle = tester.ensureSemantics();
        await _useViewport(tester, size: _phone, textScale: 1.0);
        await tester.pumpWidget(
          buildTestApp(workoutRepositoryFactory: _RichWorkoutRepository.new),
        );
        await tester.pumpAndSettle();
        await _signIn(tester);

        await tester.tap(find.byKey(const Key('dashboard-nav-Workout')));
        await tester.pump();

        for (final key in [
          'workout-hub-log',
          'workout-hub-create',
          'workout-hub-library',
          'workout-hub-coach',
        ]) {
          _expectMinTouchTarget(tester, find.byKey(Key(key)), key);
        }

        await tester.tap(find.byKey(const Key('workout-hub-library')));
        await tester.pumpAndSettle();

        _expectMinTouchTarget(
          tester,
          find.byKey(const Key('workout-library-my-programs')),
          'workout-library-my-programs',
        );
        expect(find.bySemanticsLabel('Back to workouts'), findsOneWidget);
        _expectMinTouchTarget(
          tester,
          find.byKey(const Key('library-back')),
          'library-back',
        );
        await tester.tap(find.byKey(const Key('workout-library-templates')));
        await tester.pumpAndSettle();
        _expectMinTouchTarget(
          tester,
          find.byKey(const Key('explore-Total Strength')),
          'explore-Total Strength',
        );

        // Load a workout to verify timer-toggle & finish-workout targets.
        await tester.tap(find.byKey(const Key('start-program-Total Strength')));
        await tester.pumpAndSettle();

        _expectMinTouchTarget(
          tester,
          find.byKey(const Key('timer-toggle')),
          'timer-toggle',
        );
        _expectMinTouchTarget(
          tester,
          find.byKey(const Key('finish-workout')),
          'finish-workout',
        );
        handle.dispose();
      },
    );

    testWidgets(
      'Progress switch, period chips, and detail back button meet >= 48 dp targets',
      (tester) async {
        await _useViewport(tester, size: _phone, textScale: 1.0);
        await tester.pumpWidget(
          buildTestApp(
            progressRepository: FakeProgressRepository(
              progress: _richProgress(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await _signIn(tester);

        await tester.tap(find.byKey(const Key('dashboard-nav-Progress')));
        await tester.pumpAndSettle();

        for (final label in ['Progress', 'Transform']) {
          final switchFinder = find
              .ancestor(of: find.text(label), matching: find.byType(InkWell))
              .first;
          _expectMinTouchTarget(tester, switchFinder, '$label switch');
        }

        for (final weeks in [4, 8, 12]) {
          _expectMinTouchTarget(
            tester,
            find.byKey(Key('progress-period-$weeks')),
            'progress-period-$weeks',
          );
        }

        await openProgressHistory(tester);
        final progressScrollable = find.descendant(
          of: find.byKey(const Key('progress-screen')),
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          find.text('Barbell Bench Press'),
          240,
          scrollable: progressScrollable,
        );
        await tester.pumpAndSettle();
        // More than one PR card can be prebuilt above the viewport. Open
        // the actual exercise we scrolled to, not the first cached load tile.
        final exerciseName = find.text('Barbell Bench Press');
        await Scrollable.ensureVisible(
          tester.element(exerciseName),
          alignment: .5,
        );
        await tester.pumpAndSettle();
        await tester.tap(exerciseName.hitTestable());
        await tester.pumpAndSettle();

        _expectMinTouchTarget(
          tester,
          find.byKey(const Key('progress-exercise-record-close')),
          'progress-exercise-record-close',
        );
      },
    );

    testWidgets(
      'Profile theme buttons, add-photo CTA, and delete-account password toggle meet semantics and >= 48 dp targets',
      (tester) async {
        final handle = tester.ensureSemantics();
        await _useViewport(tester, size: _phone, textScale: 1.0);
        await tester.pumpWidget(buildTestApp());
        await tester.pumpAndSettle();
        await _signIn(tester);

        await tester.tap(find.byKey(const Key('dashboard-nav-Profile')));
        await tester.pumpAndSettle();

        _expectMinTouchTarget(
          tester,
          find.byKey(const Key('profile-add-photo-action')),
          'profile-add-photo-action',
        );

        final profileScrollable = find.descendant(
          of: find.byKey(const Key('profile-screen')),
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          find.text('Dark'),
          200,
          scrollable: profileScrollable,
        );
        await tester.pumpAndSettle();

        expect(find.bySemanticsLabel('Dark theme'), findsOneWidget);
        for (final label in ['Dark', 'Light', 'System']) {
          final button = find
              .ancestor(of: find.text(label), matching: find.byType(InkWell))
              .first;
          _expectMinTouchTarget(tester, button, 'theme button $label');
        }

        final deleteCard = find.byKey(const ValueKey('profile-delete-account'));
        await tester.scrollUntilVisible(
          deleteCard,
          240,
          scrollable: profileScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(deleteCard);
        await tester.pumpAndSettle();

        final showPassword = find.byTooltip('Show password');
        expect(showPassword, findsOneWidget);
        await tester.tap(showPassword);
        await tester.pumpAndSettle();
        expect(find.byTooltip('Hide password'), findsOneWidget);
        handle.dispose();
      },
    );

    testWidgets(
      'Onboarding widgets expose semantics, tooltips, and >= 48 dp touch targets',
      (tester) async {
        final handle = tester.ensureSemantics();
        await _useViewport(tester, size: _phone, textScale: 1.0);
        var selectedUnit = 'cm';

        await tester.pumpWidget(
          MaterialApp(
            theme: buildGymTheme(Brightness.dark),
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    InlineUnitToggle(
                      values: const ['cm', 'ft'],
                      selected: selectedUnit,
                      onSelected: (value) => selectedUnit = value,
                    ),
                    const SizedBox(height: 12),
                    SummaryPanel(
                      title: 'Equipment',
                      value: '1 selected',
                      onEdit: () {},
                      child: const Text('Full Gym'),
                    ),
                    const SizedBox(height: 12),
                    StepperValue(
                      value: '175',
                      unit: 'cm',
                      onMinus: () {},
                      onPlus: () {},
                    ),
                    const SizedBox(height: 12),
                    SelectablePanel(
                      key: const ValueKey('test-selectable-panel'),
                      selected: true,
                      onTap: () {},
                      child: const Text('Strength'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // InlineUnitToggle targets
        for (final unit in ['CM', 'FT']) {
          final option = find
              .ancestor(of: find.text(unit), matching: find.byType(InkWell))
              .first;
          _expectMinTouchTarget(tester, option, 'InlineUnitToggle $unit');
        }

        // SummaryPanel Edit button
        final editButton = find
            .ancestor(of: find.text('Edit'), matching: find.byType(TextButton))
            .first;
        _expectMinTouchTarget(tester, editButton, 'SummaryPanel Edit button');

        // StepperValue decrease / increase tooltips + targets
        final decrease = find.byTooltip('Decrease cm');
        final increase = find.byTooltip('Increase cm');
        _expectMinTouchTarget(tester, decrease, 'StepperValue decrease');
        _expectMinTouchTarget(tester, increase, 'StepperValue increase');

        // SelectablePanel selected semantics + >= 48 dp target
        final panelFinder = find.byKey(const ValueKey('test-selectable-panel'));
        _expectMinTouchTarget(tester, panelFinder, 'SelectablePanel');
        final panelSemantics = tester.getSemantics(panelFinder);
        expect(
          panelSemantics.flagsCollection.isSelected,
          Tristate.isTrue,
          reason: 'SelectablePanel should expose selected semantics',
        );
        expect(
          panelSemantics.flagsCollection.isButton,
          isTrue,
          reason: 'SelectablePanel should expose button semantics',
        );
        handle.dispose();
      },
    );
  });
}
