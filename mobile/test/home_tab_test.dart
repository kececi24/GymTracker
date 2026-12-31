import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/widgets/muscle_map.dart';
import 'package:gymtracker/features/home/presentation/widgets/week_activity_chart.dart';
import 'package:gymtracker/features/progress/domain/home_summary_models.dart';

import 'support/home_fixtures.dart';

void main() {
  testWidgets(
    'home displays real Bento cards, smart banners, and real WeekActivityChart',
    (tester) async {
      await pumpHome(
        tester,
        now: DateTime(2026, 12, 6, 12, 0),
        summary: sampleHomeSummary,
        pendingSyncCount: 2,
      );

      expect(find.text('GYMVIA'), findsOneWidget);
      expect(find.text('AHMET'), findsOneWidget);
      expect(find.text('Sunday, December 6'), findsOneWidget);
      expect(find.text('DAY 3 · Sun Dec 6'), findsNothing);
      expect(find.byType(MuscleMap), findsNWidgets(2));
      await revealHomeMap(tester);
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
      await returnHomeToTop(tester);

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
      expect(find.text('DAILY MOTIVATION'), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const Key('home-daily-motivation-card')),
          matching: find.byType(SvgPicture),
        ),
        findsOneWidget,
      );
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
      (sampleStartingMap, 'Log your first workout to see muscle focus here.'),
      (sampleRestingMap, 'No muscle groups trained this week yet.'),
    ]) {
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpHome(tester, bodyMap: map, summary: sampleHomeSummary);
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
      await pumpHome(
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
      await revealHomeMap(tester);
      expect(find.text('Muscle map unavailable'), findsOneWidget);
      final maps = tester
          .widgetList<MuscleMap>(
            find.descendant(
              of: find.byKey(const Key('muscle-map-preview')),
              matching: find.byType(MuscleMap),
            ),
          )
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
      await pumpHome(
        tester,
        now: DateTime(2026, 12, 14, 12, 0),
        summary: sampleHomeSummary,
      );
      expect(find.byKey(const Key('home-date-label')), findsOneWidget);
      expect(find.text('Monday, December 14'), findsOneWidget);

      await pumpHome(
        tester,
        size: const Size(320, 568),
        now: DateTime(2026, 9, 30, 12, 0),
        summary: sampleHomeSummary,
      );
      expect(find.text('Wednesday, September 30'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'lower Home analytics cards open dedicated details without navigating to Progress',
    (tester) async {
      var progressCalls = 0;
      await pumpHome(
        tester,
        now: DateTime(2026, 12, 6, 12, 0),
        summary: sampleHomeSummary,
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
      expect(
        find.descendant(
          of: consistencyScreen,
          matching: find.text(
            'Counts active workout days · resets after 5 consecutive rest days.',
          ),
        ),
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
        bodyMap: sampleStartingMap,
        todaySession: null,
        weeklySummary: sampleHomeSummary.weeklySummary,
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

      await pumpHome(
        tester,
        now: DateTime(2026, 12, 6, 12, 0),
        bodyMap: sampleStartingMap,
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
        await pumpHome(
          tester,
          brightness: brightness,
          size: const Size(320, 568),
          now: DateTime(2026, 12, 6, 12, 0),
          summary: sampleHomeSummary,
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
    'VolumeDetailScreen uses zero baseline, real week ranges, updates hero & stats on tap, opens workouts, and has explicit bodyweight toggle',
    (tester) async {
      final detailedSummary = HomeSummaryData(
        bodyMap: sampleActiveMap,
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
          dailyActivity: sampleHomeSummary.weeklySummary.dailyActivity,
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
        consistency: sampleHomeSummary.consistency,
        pendingInvitations: const [],
      );

      var openWorkoutsCalls = 0;
      await pumpHome(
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
        bodyMap: sampleActiveMap,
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
          dailyActivity: sampleHomeSummary.weeklySummary.dailyActivity,
          weeklyVolumeTrend: const [0, 0, 0, 0, 0, 0, 0, 0],
          weeklyBodyweightTrend: const [0, 0, 0, 10, 15, 20, 25, 45],
        ),
        consistency: sampleHomeSummary.consistency,
        pendingInvitations: const [],
      );

      await pumpHome(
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
