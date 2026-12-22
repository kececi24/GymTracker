import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/storage/local_workout_repository.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/auth/auth_providers.dart';
import 'package:gymtracker/features/auth/domain/auth_models.dart';
import 'package:gymtracker/features/home/presentation/widgets/achievement_badges_card.dart';
import 'package:gymtracker/features/profile/data/profile_repository.dart';
import 'package:gymtracker/features/profile/presentation/screens/profile_screen.dart';
import 'package:gymtracker/features/progress/data/home_summary_json.dart';
import 'package:gymtracker/features/progress/data/progress_json.dart';
import 'package:gymtracker/features/progress/data/progress_repository.dart';
import 'package:gymtracker/features/progress/domain/home_summary_models.dart';
import 'package:gymtracker/features/progress/domain/progress_models.dart';
import 'package:gymtracker/features/workouts/data/workout_repository.dart';

import 'support/home_fixtures.dart';
import 'support/test_harness.dart';

double _contrastRatio(Color foreground, Color background) {
  final a = foreground.computeLuminance();
  final b = background.computeLuminance();
  final lighter = a > b ? a : b;
  final darker = a > b ? b : a;
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  const emptyBadges = [
    AchievementBadge(
      id: 'first-workout',
      title: 'First Step',
      description: 'Log your first completed workout.',
      ruleSummary: '1 completed workout',
      earned: false,
      currentValue: 0,
      targetValue: 1,
    ),
    AchievementBadge(
      id: 'three-day-streak',
      title: '3-Day Streak',
      description: 'Train on 3 consecutive local calendar days.',
      ruleSummary: '3 consecutive training days',
      earned: false,
      currentValue: 0,
      targetValue: 3,
    ),
    AchievementBadge(
      id: 'ten-set-session',
      title: '10-Set Session',
      description: 'Complete at least 10 sets in a single workout.',
      ruleSummary: '10 sets in 1 workout',
      earned: false,
      currentValue: 0,
      targetValue: 10,
    ),
  ];

  HomeSummaryData summaryWithBadges(
    List<AchievementBadge> badges, {
    String quote = 'Consistency builds what intensity starts.',
  }) => HomeSummaryData(
    bodyMap: sampleHomeSummary.bodyMap,
    todaySession: sampleHomeSummary.todaySession,
    weeklySummary: sampleHomeSummary.weeklySummary,
    consistency: sampleHomeSummary.consistency,
    pendingInvitations: const [],
    dailyMotivation: quote,
    badges: badges,
  );

  test('parseHomeSummaryData and parseProgressData decode deterministic badges while preserving dailyMotivation', () {
    final badgeJson = [
      {
        'id': 'first-workout',
        'title': 'First Step',
        'description': 'Log your first completed workout.',
        'ruleSummary': '1 completed workout',
        'earned': true,
        'currentValue': 3,
        'targetValue': 1,
        'earnedAtUtc': '2026-12-18T12:00:00Z',
      },
      {
        'id': 'three-day-streak',
        'title': '3-Day Streak',
        'description': 'Train on 3 consecutive local calendar days.',
        'ruleSummary': '3 consecutive training days',
        'earned': false,
        'currentValue': 2,
        'targetValue': 3,
        'earnedAtUtc': null,
      },
      {
        'id': 'ten-set-session',
        'title': '10-Set Session',
        'description': 'Complete at least 10 sets in a single workout.',
        'ruleSummary': '10 sets in 1 workout',
        'earned': true,
        'currentValue': 10,
        'targetValue': 10,
        'earnedAtUtc': '2026-12-20T12:00:00Z',
      },
    ];

    final home = parseHomeSummaryData({
      'bodyMap': {
        'hasWorkoutHistory': true,
        'groups': [
          {
            'targetId': 'chest',
            'label': 'Chest',
            'sets': 6,
            'status': 'building',
          },
        ],
      },
      'todaySession': null,
      'weeklySummary': {
        'sessions': 2,
        'previousSessions': 1,
        'totalSets': 12,
        'previousTotalSets': 6,
        'totalReps': 96,
        'previousTotalReps': 48,
        'volumeKg': 4800,
        'previousVolumeKg': 2400,
        'bodyweightReps': 0,
        'previousBodyweightReps': 0,
        'dailyActivity': [
          {'label': 'M', 'sets': 6, 'reps': 48, 'sessions': 1, 'isToday': true},
        ],
        'weeklyVolumeTrend': [0, 0, 0, 0, 0, 0, 2400, 4800],
        'weeklyBodyweightTrend': [0, 0, 0, 0, 0, 0, 0, 0],
      },
      'consistency': {
        'currentStreakDays': 2,
        'bestStreakDays': 2,
        'sessionsLast30Days': 3,
        'sessionsThisWeek': 2,
        'sessionsLastWeek': 1,
        'last30Days': List<bool>.filled(30, false),
      },
      'pendingInvitations': const [],
      'dailyMotivation': 'Every session is a chance to grow.',
      'badges': badgeJson,
    });

    expect(home.dailyMotivation, 'Every session is a chance to grow.');
    expect(home.badges, hasLength(3));
    expect(home.badges[0].earned, isTrue);
    expect(home.badges[0].progress, 1.0);
    expect(home.badges[0].earnedAtUtc, DateTime.utc(2026, 12, 18, 12, 0));
    expect(home.badges[1].earned, isFalse);
    expect(home.badges[1].currentValue, 2);
    expect(home.badges[1].targetValue, 3);
    expect(home.badges[1].earnedAtUtc, isNull);
    expect(home.badges[2].earned, isTrue);

    final progress = parseProgressData({
      'weeks': const [],
      'muscles': const [],
      'metrics': const [],
      'history': const [],
      'badges': badgeJson,
    });
    expect(progress.badges, hasLength(3));
    expect(progress.badges.where((b) => b.earned), hasLength(2));
  });

  testWidgets(
    'Home shows empty unearned badges while preserving the daily quote, then updates when badges are earned or revoked',
    (tester) async {
      // 1. Empty history -> 0/3 earned while Daily Motivation quote stays visible.
      await pumpHome(tester, summary: summaryWithBadges(emptyBadges));
      await tester.scrollUntilVisible(
        find.byKey(const Key('home-achievement-badges-card')),
        200,
        scrollable: find.byType(Scrollable),
      );
      expect(
        find.byKey(const Key('home-daily-motivation-card')),
        findsOneWidget,
      );
      expect(
        find.text('Consistency builds what intensity starts.'),
        findsOneWidget,
      );
      expect(find.text('0/3 EARNED'), findsOneWidget);
      expect(find.text('EARNED'), findsNothing);
      expect(find.text('0/1'), findsOneWidget);
      expect(find.text('0/3'), findsOneWidget);
      expect(find.text('0/10'), findsOneWidget);

      // 2. Earned state -> 3/3 earned.
      final allEarned = [
        AchievementBadge(
          id: 'first-workout',
          title: 'First Step',
          description: 'Log your first completed workout.',
          ruleSummary: '1 completed workout',
          earned: true,
          currentValue: 3,
          targetValue: 1,
          earnedAtUtc: DateTime.utc(2026, 12, 18),
        ),
        AchievementBadge(
          id: 'three-day-streak',
          title: '3-Day Streak',
          description: 'Train on 3 consecutive local calendar days.',
          ruleSummary: '3 consecutive training days',
          earned: true,
          currentValue: 3,
          targetValue: 3,
          earnedAtUtc: DateTime.utc(2026, 12, 20),
        ),
        AchievementBadge(
          id: 'ten-set-session',
          title: '10-Set Session',
          description: 'Complete at least 10 sets in a single workout.',
          ruleSummary: '10 sets in 1 workout',
          earned: true,
          currentValue: 10,
          targetValue: 10,
          earnedAtUtc: DateTime.utc(2026, 12, 20),
        ),
      ];
      await pumpHome(tester, summary: summaryWithBadges(allEarned));
      await tester.scrollUntilVisible(
        find.byKey(const Key('home-achievement-badges-card')),
        200,
        scrollable: find.byType(Scrollable),
      );
      expect(find.text('3/3 EARNED'), findsOneWidget);
      expect(find.text('EARNED'), findsNWidgets(3));

      // 3. Recomputed after workout edit/delete -> ten-set-session revoked to 9/10.
      final afterRevocation = [
        allEarned[0],
        allEarned[1],
        const AchievementBadge(
          id: 'ten-set-session',
          title: '10-Set Session',
          description: 'Complete at least 10 sets in a single workout.',
          ruleSummary: '10 sets in 1 workout',
          earned: false,
          currentValue: 9,
          targetValue: 10,
        ),
      ];
      await pumpHome(tester, summary: summaryWithBadges(afterRevocation));
      await tester.scrollUntilVisible(
        find.byKey(const Key('home-achievement-badges-card')),
        200,
        scrollable: find.byType(Scrollable),
      );
      expect(find.text('2/3 EARNED'), findsOneWidget);
      expect(find.text('EARNED'), findsNWidgets(2));
      expect(find.text('9/10'), findsOneWidget);
      expect(
        find.text('Consistency builds what intensity starts.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Home shows unavailable fallback when summary cannot load', (
    tester,
  ) async {
    await pumpHome(tester, summary: null, summaryUnavailable: true);
    await tester.scrollUntilVisible(
      find.byKey(const Key('home-achievement-badges-card')),
      200,
      scrollable: find.byType(Scrollable),
    );
    expect(
      find.text('Achievement badges are unavailable right now.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  for (final brightness in [Brightness.light, Brightness.dark]) {
    testWidgets(
      'AchievementBadgesCard renders cleanly in ${brightness.name} theme at 2.0x text scale on compact viewport',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 640);
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        await tester.pumpWidget(
          MaterialApp(
            theme: buildGymTheme(brightness),
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: AchievementBadgesCard(badges: sampleHomeSummary.badges),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('ACHIEVEMENTS'), findsOneWidget);
        expect(find.text('2/3 EARNED'), findsOneWidget);
        expect(
          tester
              .getSemantics(
                find.byKey(const Key('achievement-badge-first-workout')),
              )
              .label,
          contains('First Step, earned'),
        );
        expect(
          tester
              .getSemantics(
                find.byKey(const Key('achievement-badge-ten-set-session')),
              )
              .label,
          contains('10-Set Session, in progress, 8 of 10'),
        );

        final earnedPill = tester.widget<Container>(
          find.byKey(const Key('achievement-badge-status-first-workout')),
        );
        final earnedBackground =
            (earnedPill.decoration! as BoxDecoration).color!;
        final earnedText = tester.widget<Text>(
          find.descendant(
            of: find.byKey(const Key('achievement-badge-status-first-workout')),
            matching: find.byType(Text),
          ),
        );
        final ratio = _contrastRatio(
          earnedText.style!.color!,
          earnedBackground,
        );
        expect(
          ratio,
          greaterThanOrEqualTo(4.5),
          reason:
              'Earned badge status label in ${brightness.name} theme has '
              'contrast ${ratio.toStringAsFixed(2)}:1 (min 4.5:1)',
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'ProfileScreen keeps newer revoked badge state when an older refresh finishes later',
    (tester) async {
      final earnedBadges = [
        AchievementBadge(
          id: 'first-workout',
          title: 'First Step',
          description: 'Log your first completed workout.',
          ruleSummary: '1 completed workout',
          earned: true,
          currentValue: 1,
          targetValue: 1,
          earnedAtUtc: DateTime.utc(2026, 12, 20),
        ),
        const AchievementBadge(
          id: 'three-day-streak',
          title: '3-Day Streak',
          description: 'Train on 3 consecutive local calendar days.',
          ruleSummary: '3 consecutive training days',
          earned: false,
          currentValue: 1,
          targetValue: 3,
        ),
        AchievementBadge(
          id: 'ten-set-session',
          title: '10-Set Session',
          description: 'Complete at least 10 sets in a single workout.',
          ruleSummary: '10 sets in 1 workout',
          earned: true,
          currentValue: 10,
          targetValue: 10,
          earnedAtUtc: DateTime.utc(2026, 12, 20),
        ),
      ];
      final revokedBadges = [
        earnedBadges[0],
        earnedBadges[1],
        const AchievementBadge(
          id: 'ten-set-session',
          title: '10-Set Session',
          description: 'Complete at least 10 sets in a single workout.',
          ruleSummary: '10 sets in 1 workout',
          earned: false,
          currentValue: 9,
          targetValue: 10,
        ),
      ];

      final progressRepo = FakeProgressRepository(
        progress: ProgressData(
          weeks: const [],
          muscles: const [],
          metrics: const [],
          history: const [],
          badges: earnedBadges,
        ),
      );
      final staleExercisesCompleter = Completer<List<Map<String, dynamic>>>();
      var exercisesCallCount = 0;

      final profileKey = GlobalKey<ProfileScreenState>();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(_SignedInBadgeUser()),
            profileRepositoryProvider.overrideWithValue(
              FakeProfileRepository(),
            ),
            progressRepositoryProvider.overrideWithValue(progressRepo),
            inMemoryWorkoutDatabaseOverride(),
            workoutRepositoryProvider.overrideWith(
              (ref) => _StallFirstExercisesWorkoutRepository(
                ref.watch(localWorkoutRepositoryProvider),
                onExercises: () {
                  exercisesCallCount++;
                  if (exercisesCallCount == 1) {
                    return staleExercisesCompleter.future;
                  }
                  return Future.value(const [
                    {
                      'id': 'barbell-bench-press',
                      'name': 'Bench Press',
                      'primaryMuscleGroup': 'Chest',
                      'category': 'Resistance',
                    },
                  ]);
                },
              ),
            ),
          ],
          child: MaterialApp(
            theme: buildGymTheme(Brightness.dark),
            home: Scaffold(
              body: ProfileScreen(
                key: profileKey,
                themeMode: ThemeMode.dark,
                onThemeChanged: (_) {},
              ),
            ),
          ),
        ),
      );

      // Refresh A has fetched earnedBadges and is now stalled on exercises().
      await tester.pump();
      await tester.pump();
      expect(exercisesCallCount, 1);

      // Refresh B loads the newer revoked badge snapshot and finishes first.
      progressRepo.progress = ProgressData(
        weeks: const [],
        muscles: const [],
        metrics: const [],
        history: const [],
        badges: revokedBadges,
      );
      unawaited(profileKey.currentState!.refresh());
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('profile-achievement-badges-card')),
        250,
        scrollable: find.byType(Scrollable),
      );
      expect(find.text('1/3 EARNED'), findsOneWidget);
      expect(find.text('9/10'), findsOneWidget);

      // Now complete stale refresh A; the newer revoked state must remain visible.
      staleExercisesCompleter.complete(const [
        {
          'id': 'barbell-bench-press',
          'name': 'Bench Press',
          'primaryMuscleGroup': 'Chest',
          'category': 'Resistance',
        },
      ]);
      await tester.pumpAndSettle();

      expect(find.text('1/3 EARNED'), findsOneWidget);
      expect(find.text('9/10'), findsOneWidget);
      expect(find.text('2/3 EARNED'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}

class _SignedInBadgeUser extends FakeAuthRepository {
  @override
  AuthUser get currentUser => const AuthUser(
    uid: 'badge-profile-uid',
    email: 'badge@example.com',
    displayName: 'Ahmet',
  );

  @override
  Stream<AuthUser?> authStateChanges() => Stream.value(currentUser);
}

class _StallFirstExercisesWorkoutRepository extends FakeWorkoutRepository {
  _StallFirstExercisesWorkoutRepository(
    super.local, {
    required this.onExercises,
  });

  final Future<List<Map<String, dynamic>>> Function() onExercises;

  @override
  Future<List<Map<String, dynamic>>> exercises() => onExercises();
}
