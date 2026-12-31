import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/core/widgets/muscle_map.dart';
import 'package:gymtracker/features/home/presentation/home_tab.dart';
import 'package:gymtracker/features/progress/domain/home_summary_models.dart';
import 'package:gymtracker/features/progress/domain/progress_models.dart';

const sampleActiveMap = BodyMapData(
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

const sampleStartingMap = BodyMapData(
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

const sampleRestingMap = BodyMapData(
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

final sampleHomeSummary = HomeSummaryData(
  bodyMap: sampleActiveMap,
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
  badges: [
    AchievementBadge(
      id: 'first-workout',
      title: 'First Step',
      description: 'Log your first completed workout.',
      ruleSummary: '1 completed workout',
      earned: true,
      currentValue: 14,
      targetValue: 1,
      earnedAtUtc: DateTime.utc(2026, 11, 10, 18, 0),
    ),
    AchievementBadge(
      id: 'three-day-streak',
      title: '3-Day Streak',
      description: 'Train on 3 consecutive local calendar days.',
      ruleSummary: '3 consecutive training days',
      earned: true,
      currentValue: 9,
      targetValue: 3,
      earnedAtUtc: DateTime.utc(2026, 11, 14, 18, 0),
    ),
    const AchievementBadge(
      id: 'ten-set-session',
      title: '10-Set Session',
      description: 'Complete at least 10 sets in a single workout.',
      ruleSummary: '10 sets in 1 workout',
      earned: false,
      currentValue: 8,
      targetValue: 10,
    ),
  ],
);

Future<void> pumpHome(
  WidgetTester tester, {
  Brightness brightness = Brightness.dark,
  VoidCallback? onOpenMuscleMap,
  VoidCallback? onOpenProgress,
  Size size = const Size(390, 844),
  double topInset = 0,
  BodyMapData? bodyMap = sampleActiveMap,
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
    ProviderScope(
      child: MaterialApp(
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
    ),
  );
  await tester.pumpAndSettle();
}

/// The full front/back training map now sits underneath today's workout and focus
/// card. Navigate there through the actual Home scroll view, not a fixture route.
Future<void> revealHomeMap(WidgetTester tester) async {
  final map = find.byKey(const Key('muscle-map-preview'));
  final list = find
      .descendant(
        of: find.byKey(const Key('home-screen')),
        matching: find.byType(Scrollable),
      )
      .first;
  if (map.evaluate().isEmpty) {
    await tester.scrollUntilVisible(map, 180, scrollable: list);
  }
  await tester.ensureVisible(map);
  await tester.pumpAndSettle();
}

Future<void> returnHomeToTop(WidgetTester tester) async {
  final list = find
      .descendant(
        of: find.byKey(const Key('home-screen')),
        matching: find.byType(Scrollable),
      )
      .first;
  tester.state<ScrollableState>(list).position.jumpTo(0);
  await tester.pumpAndSettle();
}
