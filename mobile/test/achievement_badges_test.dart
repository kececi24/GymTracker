import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/home/presentation/widgets/achievement_badges_card.dart';
import 'package:gymtracker/features/progress/data/home_summary_json.dart';
import 'package:gymtracker/features/progress/data/progress_json.dart';
import 'package:gymtracker/features/progress/domain/home_summary_models.dart';
import 'package:gymtracker/features/progress/domain/progress_models.dart';

import 'support/home_fixtures.dart';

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
        expect(tester.takeException(), isNull);
      },
    );
  }
}
