import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/history/progress_repository.dart';
import 'package:gymtracker/features/history/progress_screen.dart';

import 'support/test_harness.dart';

class LoadedProgressRepository extends ProgressRepository {
  LoadedProgressRepository() : super(Dio());
  final requestedPeriods = <int>[];
  String insightText =
      'Session frequency is stable and resistance volume increased.';
  bool failInsight = false;
  int insightRequests = 0;

  @override
  Future<String> insight({CancelToken? cancelToken}) async {
    insightRequests++;
    if (failInsight) throw StateError('AI unavailable');
    return insightText;
  }

  @override
  Future<ProgressData> load({int weeks = 8}) async {
    requestedPeriods.add(weeks);
    return ProgressData(
      weeks: [
        for (var index = 0; index < weeks; index++)
          ProgressWeek(
            index == weeks - 1 ? 0 : index % 3,
            index == 2 ? null : 400 + (index * 80),
            startDate: DateTime.utc(
              2026,
              12,
              7,
            ).subtract(Duration(days: 7 * (weeks - index - 1))),
          ),
      ],
      muscles: const [
        MuscleCount('Back', 0),
        MuscleCount('Chest', 1),
        MuscleCount('Shoulders', 0),
        MuscleCount('Arms', 0),
        MuscleCount('Core', 0),
        MuscleCount('Legs', 0),
      ],
      metrics: [
        ExerciseMetric(
          'Bench Press',
          [
            for (var index = 0; index < weeks; index++)
              index < weeks - 2 ? null : 80,
          ],
          exerciseId: 'barbell-bench-press',
          weeklyBestRepetitions: [
            for (var index = 0; index < weeks; index++)
              index < weeks - 1 ? null : 12,
          ],
          bestLoadKg: 80,
          bestRepetitions: 12,
        ),
        ExerciseMetric(
          'Push Up',
          List<double?>.filled(weeks, null),
          exerciseId: 'push-up',
          weeklyBestRepetitions: [
            for (var index = 0; index < weeks; index++)
              index < weeks - 1 ? null : 20,
          ],
          bestRepetitions: 20,
        ),
        ExerciseMetric(
          'Zero Load Lift',
          [for (var index = 0; index < weeks; index++) 0],
          exerciseId: 'zero-load-lift',
          weeklyBestRepetitions: [
            for (var index = 0; index < weeks; index++) 1,
          ],
          bestLoadKg: 0,
          bestRepetitions: 1,
        ),
      ],
      history: [
        WorkoutHistory(DateTime.utc(2026, 12, 5), const [
          WorkoutHistorySet('barbell-bench-press', 5, 80),
        ]),
      ],
      currentWeightKg: 78,
    );
  }
}

class FailingProgressRepository extends ProgressRepository {
  FailingProgressRepository() : super(Dio());
  @override
  Future<ProgressData> load({int weeks = 8}) =>
      Future.error(StateError('offline'));
}

class EmptyProgressRepository extends ProgressRepository {
  EmptyProgressRepository() : super(Dio());

  @override
  Future<ProgressData> load({int weeks = 8}) async => ProgressData(
    weeks: [
      for (var index = 0; index < weeks; index++)
        ProgressWeek(0, 0, startDate: DateTime.utc(2026, 12, 7)),
    ],
    muscles: const [],
    metrics: const [],
    history: const [],
  );
}

void main() {
  Future<void> pump(WidgetTester tester, ProgressRepository repository) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          progressRepositoryProvider.overrideWithValue(repository),
          inMemoryWorkoutDatabaseOverride(),
        ],
        child: MaterialApp(
          theme: buildGymTheme(Brightness.dark),
          home: const Scaffold(body: ProgressScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('progress remains visible when the API is offline', (
    tester,
  ) async {
    await pump(tester, FailingProgressRepository());
    expect(find.text('RESISTANCE VOLUME'), findsOneWidget);
    expect(find.text('SESSIONS PER WEEK'), findsOneWidget);
    expect(
      find.text('Chart data is unavailable. Retry to load progress.'),
      findsNWidgets(2),
    );
    expect(find.text('Retry'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Workout history is unavailable.'),
      250,
    );
    expect(find.text('Workout history is unavailable.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('two server charts and exercise weight and rep records render', (
    tester,
  ) async {
    final repository = LoadedProgressRepository();
    await pump(tester, repository);

    expect(find.byKey(const Key('progress-volume-chart')), findsOneWidget);
    expect(find.byKey(const Key('progress-sessions-chart')), findsOneWidget);
    expect(find.text('0 sessions this week'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Bench Press'), 250);
    expect(find.text('Bench Press'), findsOneWidget);
    expect(find.text('80 kg'), findsOneWidget);
    expect(find.text('12 reps'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('No weighted record'), 250);
    expect(find.text('No weighted record'), findsOneWidget);
    expect(find.text('20 reps'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Zero Load Lift'), 250);
    expect(find.text('0 kg'), findsOneWidget);
    expect(repository.requestedPeriods, [8]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty progress explains how to begin without implying records', (
    tester,
  ) async {
    await pump(tester, EmptyProgressRepository());

    expect(
      find.text('Log a workout to see weekly resistance volume.'),
      findsOneWidget,
    );
    expect(
      find.text('Log a workout to see weekly session frequency.'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.text('No exercise records for this period.'),
      250,
    );
    expect(find.text('No exercise records for this period.'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('No completed workouts yet.'),
      250,
    );
    expect(find.textContaining('No completed workouts yet.'), findsOneWidget);
    expect(find.text('0 kg'), findsNothing);
    expect(find.text('0 reps'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'AI progress insight is displayed read-only and generated from metrics',
    (tester) async {
      final repository = LoadedProgressRepository();
      await pump(tester, repository);

      await tester.tap(find.byKey(const Key('progress-ai-insight-button')));
      await tester.pumpAndSettle();

      expect(find.text('AI PROGRESS INSIGHT'), findsOneWidget);
      expect(find.byKey(const Key('ai-request-output')), findsOneWidget);
      expect(find.text(repository.insightText), findsOneWidget);
      expect(repository.insightRequests, 1);
      expect(find.byKey(const Key('ai-request-input')), findsNothing);

      await tester.tap(find.byKey(const Key('ai-request-accept')));
      await tester.pumpAndSettle();

      // The charts remain after closing the read-only insight.
      expect(find.byKey(const Key('progress-volume-chart')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('AI progress failure keeps the charts and manual retry visible', (
    tester,
  ) async {
    final repository = LoadedProgressRepository()..failInsight = true;
    await pump(tester, repository);

    await tester.tap(find.byKey(const Key('progress-ai-insight-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('ai-request-error')), findsOneWidget);
    expect(
      find.text('Your charts remain available while AI is unavailable.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('ai-request-close')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('progress-volume-chart')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('period selection requests a new server-computed range', (
    tester,
  ) async {
    final repository = LoadedProgressRepository();
    await pump(tester, repository);

    await tester.tap(find.byKey(const Key('progress-period-4')));
    await tester.pumpAndSettle();

    expect(repository.requestedPeriods, [8, 4]);
    expect(find.text('0 sessions this week'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('parsers preserve missing data and explicit zero load records', () {
    final week = ProgressWeek.fromJson({
      'startDate': '2026-12-07',
      'sessions': null,
      'volumeKg': null,
    });
    final metric = ExerciseMetric.fromJson({
      'exerciseId': 'zero-load-lift',
      'label': 'Zero Load Lift',
      'weeklyBestKg': [null, 0],
      'weeklyBestRepetitions': [null, 8],
      'bestLoadKg': 0,
      'bestRepetitions': 8,
    });

    expect(week.startDate, DateTime(2026, 12, 7));
    expect(week.sessions, isNull);
    expect(week.volumeKg, isNull);
    expect(metric.exerciseId, 'zero-load-lift');
    expect(metric.weeklyBestKg, [null, 0]);
    expect(metric.weeklyBestRepetitions, [null, 8]);
    expect(metric.bestLoadKg, 0);
    expect(metric.bestRepetitions, 8);
  });

  testWidgets('live metrics open their detail view', (tester) async {
    await pump(tester, LoadedProgressRepository());
    await tester.scrollUntilVisible(find.text('80 kg'), 250);
    await tester.pumpAndSettle();
    await tester.tap(find.text('80 kg'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('progress-detail-screen')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const Key('progress-detail-chart')),
      250,
    );
    expect(find.byKey(const Key('progress-detail-chart')), findsOneWidget);
    await tester.tap(find.byKey(const Key('progress-detail-back')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('1 sets'), 350);
    expect(tester.takeException(), isNull);
  });

  testWidgets('transformation opens with empty account photo slots', (
    tester,
  ) async {
    await pump(tester, LoadedProgressRepository());
    await tester.tap(find.text('TRANSFORMATION'));
    await tester.pumpAndSettle();
    expect(find.text('YOUR TRANSFORMATION'), findsOneWidget);
    expect(find.text('Add front photo'), findsNWidgets(2));
    expect(find.textContaining('251'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
