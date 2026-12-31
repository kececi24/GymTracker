import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:gymtracker/features/workouts/domain/exercise_targets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/storage/local_workout_repository.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/shared/training/widgets/radar_chart.dart';
import 'package:gymtracker/features/progress/presentation/metrics/progress_charts.dart';
import 'package:gymtracker/features/progress/data/progress_repository.dart';
import 'package:gymtracker/features/progress/domain/progress_models.dart';
import 'package:gymtracker/features/progress/domain/progress_repository.dart';
import 'package:gymtracker/features/progress/data/progress_json.dart';
import 'package:gymtracker/features/progress/presentation/progress_screen.dart';
import 'package:gymtracker/features/profile/presentation/unit_preference.dart';
import 'package:gymtracker/features/workouts/data/workout_repository.dart';

import 'package:gymtracker/features/progress/data/transformation_photo_repository.dart';

import 'support/fake_transformation_photo_repository.dart';
import 'support/test_harness.dart';
import 'support/progress_studio_navigation.dart';

import 'package:gymtracker/shared/rive/gimo_mascot_view.dart';

class LoadedProgressRepository extends FakeProgressRepository {
  final requestedPeriods = <int>[];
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

class FailingProgressRepository extends FakeProgressRepository {
  @override
  Future<ProgressData> load({int weeks = 8}) =>
      Future.error(StateError('offline'));
}

class EmptyProgressRepository extends FakeProgressRepository {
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

class ConfigurableWorkoutRepository extends FakeWorkoutRepository {
  ConfigurableWorkoutRepository(super.local);

  bool failSync = false;
  bool failFinish = false;
  bool failDelete = false;
  bool failWorkoutLookup = false;
  int pendingCalls = 0;
  int manualSyncCalls = 0;
  int finishCalls = 0;
  int deleteCalls = 0;
  Map<String, dynamic>? workoutResponse;
  Completer<void>? finishCompleter;

  @override
  Future<void> sync({bool manual = false}) async {
    if (manual) manualSyncCalls++;
    if (failSync) throw StateError('sync failed');
  }

  @override
  Future<List<QueuedWorkoutOperation>> pending() async {
    pendingCalls++;
    return pendingOperations;
  }

  @override
  Future<Map<String, dynamic>> workout(String id) async {
    if (failWorkoutLookup || workoutResponse == null) {
      throw StateError('workout lookup failed');
    }
    return workoutResponse!;
  }

  @override
  Future<void> finish({
    required String draftId,
    required Map<String, Object?> body,
    String? workoutId,
  }) async {
    finishCalls++;
    if (finishCompleter != null) {
      await finishCompleter!.future;
    }
    if (failFinish) throw StateError('save failed');
  }

  @override
  Future<void> deleteWorkout(String id) async {
    deleteCalls++;
    if (failDelete) throw StateError('delete failed');
  }
}

class CustomProgressRepository extends FakeProgressRepository {
  CustomProgressRepository(this._loader);

  final Future<ProgressData> Function(int weeks) _loader;
  int loadCalls = 0;

  @override
  Future<ProgressData> load({int weeks = 8}) {
    loadCalls++;
    return _loader(weeks);
  }
}

void main() {
  Future<void> pump(
    WidgetTester tester,
    ProgressRepository repository, {
    ConfigurableWorkoutRepository Function(LocalWorkoutRepository local)?
    workoutRepoBuilder,
    Size size = const Size(390, 844),
    TextScaler textScaler = TextScaler.noScaling,
    Brightness brightness = Brightness.dark,
    GymViaPalette? palette,
    Locale locale = const Locale('tr', 'TR'),
  }) async {
    tester.platformDispatcher.localeTestValue = locale;
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          progressRepositoryProvider.overrideWithValue(repository),
          transformationPhotoRepositoryProvider.overrideWithValue(
            FakeTransformationPhotoRepository(),
          ),
          inMemoryWorkoutDatabaseOverride(),
          if (workoutRepoBuilder != null)
            workoutRepositoryProvider.overrideWith(
              (ref) =>
                  workoutRepoBuilder(ref.watch(localWorkoutRepositoryProvider)),
            ),
        ],
        child: MaterialApp(
          theme: buildGymTheme(brightness, palette: palette),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: textScaler),
            child: child!,
          ),
          home: const Scaffold(body: ProgressScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'volume compares boundary weeks; Gimo flex and chart have separate targets',
    (tester) async {
      await pump(tester, LoadedProgressRepository());
      final mascot = find.byType(GimoMascotView);
      expect(tester.widget<GimoMascotView>(mascot).pose, GimoPose.flex);
      expect(
        find.descendant(
          of: mascot,
          matching: find.byIcon(Icons.fitness_center_rounded),
        ),
        findsOneWidget,
      );
      await tester.tap(mascot);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final feedback = find
          .ancestor(of: mascot, matching: find.byType(ScaleTransition))
          .first;
      expect(
        tester.widget<ScaleTransition>(feedback).scale.value,
        greaterThan(1),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('progress-volume-detail-sheet')),
        findsNothing,
      );
      expect(find.text('8-WEEK VOLUME'), findsOneWidget);
      expect(find.text('+140%'), findsOneWidget);
      expect(find.text('+560 kg·reps vs week 1'), findsOneWidget);
      await tester.tap(find.text('Open volume chart'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('progress-volume-detail-sheet')),
        findsOneWidget,
      );
    },
  );

  for (final first in <double?>[0, null]) {
    testWidgets(
      'missing or zero baseline ($first) does not invent a percentage',
      (tester) async {
        await pump(
          tester,
          CustomProgressRepository(
            (weeks) async => ProgressData(
              weeks: [
                ProgressWeek(1, first),
                for (var i = 1; i < weeks - 1; ++i) const ProgressWeek(1, 250),
                const ProgressWeek(1, 400),
              ],
              muscles: const [],
              metrics: const [],
              history: [WorkoutHistory(DateTime.utc(2026, 12, 3), const [])],
            ),
          ),
        );
        expect(find.byKey(const Key('progress-volume-delta')), findsNothing);
        expect(find.text('400'), findsOneWidget);
        expect(
          find.text('+400 kg·reps vs week 1'),
          first == null ? findsNothing : findsOneWidget,
        );
        expect(find.textContaining('Infinity'), findsNothing);
        expect(find.textContaining('NaN'), findsNothing);
      },
    );
  }

  testWidgets(
    'record and rep power modes change live without losing the period',
    (tester) async {
      final repo = LoadedProgressRepository();
      await pump(tester, repo);
      await tester.tap(find.byKey(const Key('progress-period-4')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('progress-rep-power-weighted')));
      await tester.pumpAndSettle();
      expect(find.text('Weighted repetitions'), findsOneWidget);
      await openProgressHistory(tester);
      expect(find.text('PR TROPHY WALL'), findsOneWidget);
      expect(find.byKey(const Key('progress-volume-chart')), findsNothing);
      await tester.tap(find.byKey(const Key('progress-pr-mode-reps')));
      await tester.pumpAndSettle();
      final preview = find.byKey(
        const ValueKey('progress-exercise-preview-barbell-bench-press'),
      );
      final chart =
          tester.widget<CustomPaint>(preview).painter! as MiniChartPainter;
      expect(chart.values.whereType<double>(), [12]);
      await tester.tap(preview);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('progress-exercise-record-sheet')),
        findsOneWidget,
      );
      final detail =
          tester
                  .widget<CustomPaint>(
                    find.byKey(const Key('progress-exercise-record-chart')),
                  )
                  .painter!
              as DetailChartPainter;
      expect(detail.integerAxis, isTrue);
      await tester.tap(find.byKey(const Key('progress-exercise-record-close')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('progress-studio-overview')));
      await tester.pumpAndSettle();
      expect(find.text('4-WEEK VOLUME'), findsOneWidget);
      expect(find.text('Weighted repetitions'), findsOneWidget);
      expect(repo.requestedPeriods, [8, 4]);
    },
  );

  testWidgets(
    'milestone uses account workout count, not the visible history page',
    (tester) async {
      await pump(
        tester,
        CustomProgressRepository(
          (weeks) async => const ProgressData(
            weeks: [],
            muscles: [],
            metrics: [],
            history: [],
            badges: [
              AchievementBadge(
                id: 'first-workout',
                title: 'First Step',
                description: '',
                ruleSummary: '',
                earned: true,
                currentValue: 22,
                targetValue: 1,
              ),
            ],
          ),
        ),
      );
      final meter = find.byKey(const Key('progress-consistency-milestone'));
      await tester.scrollUntilVisible(meter, 250);
      expect(find.text('22 / 25 workouts · all time'), findsOneWidget);
      expect(find.text('3 left'), findsOneWidget);
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.descendant(
                of: meter,
                matching: find.byType(LinearProgressIndicator),
              ),
            )
            .value,
        closeTo(22 / 25, 0.00001),
      );
    },
  );

  for (final tone in Brightness.values) {
    for (final palette in GymViaPalette.values) {
      testWidgets(
        'both Studio segments at 200% / ${tone.name} / ${palette.label}',
        (tester) async {
          await pump(
            tester,
            LoadedProgressRepository(),
            size: const Size(360, 800),
            textScaler: const TextScaler.linear(2),
            brightness: tone,
            palette: palette,
          );
          final mascot = find.byType(GimoMascotView);
          expect(
            tester.element(mascot).gym.accent,
            GymColors.forPalette(tone, palette).accent,
          );
          for (final id in [
            'progress-studio-overview',
            'progress-studio-history',
            'progress-period-4',
          ]) {
            final size = tester.getSize(find.byKey(Key(id)));
            expect(
              size.shortestSide,
              greaterThanOrEqualTo(48),
              reason: '$palette: $id',
            );
          }
          final weighted = find.byKey(const Key('progress-rep-power-weighted'));
          await tester.scrollUntilVisible(weighted.hitTestable(), 160);
          expect(
            tester.getSize(weighted).shortestSide,
            greaterThanOrEqualTo(48),
          );
          await tester.tap(weighted);
          await tester.pumpAndSettle();
          final mapButton = find.byKey(const Key('progress-full-muscle-map'));
          await tester.scrollUntilVisible(mapButton.hitTestable(), 160);
          expect(
            tester.getSize(mapButton).shortestSide,
            greaterThanOrEqualTo(48),
          );
          await tester.tap(mapButton);
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('muscle-map-screen')), findsOneWidget);
          await tester.tap(find.byTooltip('Back to progress'));
          await tester.pumpAndSettle();
          await openProgressHistory(tester);
          final toggle = find.byKey(const Key('progress-pr-mode-reps'));
          expect(tester.getSize(toggle).shortestSide, greaterThanOrEqualTo(48));
          await tester.tap(toggle);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('progress remains visible when the API is offline', (
    tester,
  ) async {
    await pump(tester, FailingProgressRepository());
    expect(find.byKey(const Key('progress-volume-chart')), findsOneWidget);
    expect(find.byKey(const Key('progress-sessions-chart')), findsOneWidget);
    expect(find.byKey(const Key('progress-bodyweight-card')), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    await tester.tap(find.byKey(const Key('progress-volume-chart')));
    await tester.pumpAndSettle();
    expect(
      find.text('Chart data is unavailable. Retry to load progress.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('progress-volume-detail-close')));
    await tester.pumpAndSettle();
    await openProgressHistory(tester);
    await tester.scrollUntilVisible(
      find.text('Workout history is unavailable.'),
      250,
    );
    expect(find.text('Workout history is unavailable.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('three summary cards open charts and exercise records render', (
    tester,
  ) async {
    final repository = LoadedProgressRepository();
    await pump(tester, repository);

    expect(find.byKey(const Key('progress-volume-chart')), findsOneWidget);
    expect(find.byKey(const Key('progress-sessions-chart')), findsOneWidget);
    await tester.tap(find.byKey(const Key('progress-sessions-chart')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('progress-sessions-detail-sheet')),
      findsOneWidget,
    );
    expect(find.text('0 sessions this week'), findsOneWidget);
    await tester.tap(find.byKey(const Key('progress-sessions-detail-close')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('progress-bodyweight-card')),
      200,
    );
    expect(find.byKey(const Key('progress-bodyweight-card')), findsOneWidget);

    await openProgressHistory(tester);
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

  testWidgets('regular viewport puts Sessions left of the rep/weight stack', (
    tester,
  ) async {
    await pump(tester, LoadedProgressRepository());
    final sessions = find.byKey(const Key('progress-sessions-chart'));
    final repetitions = find.byKey(const Key('progress-bodyweight-card'));
    final weight = find.byKey(const Key('progress-body-weight-card'));
    await tester.scrollUntilVisible(weight, 200);
    expect(
      tester.getTopLeft(weight).dy,
      greaterThan(tester.getBottomLeft(repetitions).dy),
    );
    expect(
      tester.getTopLeft(weight).dx,
      greaterThan(tester.getTopRight(sessions).dx),
    );
    expect(
      tester.getBottomLeft(sessions).dy,
      closeTo(tester.getBottomLeft(weight).dy, 1),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('bodyweight cards stack on narrow screens', (tester) async {
    await pump(tester, LoadedProgressRepository(), size: const Size(320, 800));
    final repetitions = find.byKey(const Key('progress-bodyweight-card'));
    final weight = find.byKey(const Key('progress-body-weight-card'));
    await tester.scrollUntilVisible(weight, 200);
    expect(
      tester.getTopLeft(weight).dy,
      greaterThan(tester.getBottomLeft(repetitions).dy),
    );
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
    await openProgressHistory(tester);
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

  testWidgets('muscle radar appears below progress controls', (tester) async {
    await pump(tester, LoadedProgressRepository());

    final radar = find.byKey(const Key('progress-muscle-map-preview'));
    final card = find.byKey(const Key('progress-muscle-radar-card'));
    final percentages = find.byKey(
      const Key('progress-muscle-radar-percentages'),
    );
    final modeSwitch = find.byKey(
      const Key('progress-muscle-radar-mode-switch'),
    );
    final controlY = tester
        .getTopLeft(find.byKey(const Key('progress-period-4')))
        .dy;
    await tester.scrollUntilVisible(radar, 200);
    expect(radar, findsOneWidget);
    expect(card, findsOneWidget);
    expect(find.descendant(of: card, matching: percentages), findsOneWidget);
    expect(find.descendant(of: card, matching: modeSwitch), findsOneWidget);
    expect(
      tester.getTopLeft(modeSwitch).dy,
      greaterThan(tester.getBottomLeft(percentages).dy),
    );
    expect(find.byKey(const Key('progress-ai-insight-button')), findsNothing);
    expect(tester.getTopLeft(radar).dy, greaterThanOrEqualTo(controlY - 6));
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
    await tester.tap(find.byKey(const Key('progress-sessions-chart')));
    await tester.pumpAndSettle();
    expect(find.text('0 sessions this week'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an older period response cannot replace the selected period', (
    tester,
  ) async {
    final fourWeeks = Completer<ProgressData>();
    final twelveWeeks = Completer<ProgressData>();
    ProgressData result(String record) => ProgressData(
      weeks: const [ProgressWeek(1, 400)],
      muscles: const [],
      metrics: [
        ExerciseMetric(record, const [80]),
      ],
      history: const [],
    );
    final repository = CustomProgressRepository(
      (weeks) => switch (weeks) {
        4 => fourWeeks.future,
        12 => twelveWeeks.future,
        _ => Future.value(result('Initial record')),
      },
    );
    await pump(tester, repository);

    await tester.tap(find.byKey(const Key('progress-period-4')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('progress-period-12')));
    await tester.pump();
    expect(repository.loadCalls, 3);

    twelveWeeks.complete(result('Latest record'));
    await tester.pumpAndSettle();
    await openProgressHistory(tester);
    await tester.scrollUntilVisible(find.text('Latest record'), 250);

    fourWeeks.complete(result('Stale record'));
    await tester.pumpAndSettle();
    expect(find.text('Latest record'), findsOneWidget);
    expect(find.text('Stale record'), findsNothing);
  });

  Future<Completer<ProgressData>> openTrendWhileLoading(
    WidgetTester tester,
    String cardKey,
  ) async {
    final response = Completer<ProgressData>();
    final initial = LoadedProgressRepository();
    final repository = CustomProgressRepository(
      (weeks) => weeks == 4 ? response.future : initial.load(weeks: weeks),
    );
    await pump(tester, repository);

    await tester.tap(find.byKey(const Key('progress-period-4')));
    await tester.pump();
    final card = find.byKey(Key(cardKey));
    await tester.ensureVisible(card);
    await tester.pump();
    await tester.tap(card);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('LAST 4 WEEKS'), findsOneWidget);
    expect(find.text('Loading chart data…'), findsOneWidget);
    expect(repository.loadCalls, 2);
    return response;
  }

  ProgressData loadedFourWeekTrend() => ProgressData(
    weeks: const [
      ProgressWeek(0, 0),
      ProgressWeek(0, 0),
      ProgressWeek(1, 40, bodyweightRepetitions: 70, weightedRepetitions: 6),
      ProgressWeek(3, 80, bodyweightRepetitions: 90, weightedRepetitions: 12),
    ],
    muscles: const [],
    metrics: const [],
    history: [WorkoutHistory(DateTime.utc(2026, 12, 7), const [])],
  );

  testWidgets('open Sessions chart updates after the selected period loads', (
    tester,
  ) async {
    final response = await openTrendWhileLoading(
      tester,
      'progress-sessions-chart',
    );
    final sheet = find.byKey(const Key('progress-sessions-detail-sheet'));
    final openedSheet = tester.element(sheet);
    expect(find.text('0 sessions this week'), findsNothing);

    response.complete(loadedFourWeekTrend());
    await tester.pumpAndSettle();

    expect(tester.element(sheet), same(openedSheet));
    expect(find.text('Loading chart data…'), findsNothing);
    expect(find.text('3 sessions this week'), findsOneWidget);
    expect(
      find.descendant(
        of: sheet,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint && widget.painter is WeeklyTrendPainter,
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('open trend shows a failed period request', (tester) async {
    final response = await openTrendWhileLoading(
      tester,
      'progress-volume-chart',
    );
    final sheet = find.byKey(const Key('progress-volume-detail-sheet'));
    final openedSheet = tester.element(sheet);

    response.completeError(StateError('offline'));
    await tester.pumpAndSettle();

    expect(tester.element(sheet), same(openedSheet));
    expect(find.text('Loading chart data…'), findsNothing);
    expect(
      find.text('Chart data is unavailable. Retry to load progress.'),
      findsOneWidget,
    );
  });

  testWidgets('open repetitions chart keeps Weighted mode when data arrives', (
    tester,
  ) async {
    final response = await openTrendWhileLoading(
      tester,
      'progress-bodyweight-card',
    );
    await tester.tap(find.byKey(const Key('progress-reps-mode-weighted')));
    await tester.pump();
    expect(find.text('WEIGHTED REPETITIONS'), findsOneWidget);

    response.complete(loadedFourWeekTrend());
    await tester.pumpAndSettle();

    expect(find.text('WEIGHTED REPETITIONS'), findsOneWidget);
    expect(find.text('12 reps this week'), findsOneWidget);
    expect(find.text('18 reps in this period'), findsOneWidget);
    expect(find.text('160 reps in this period'), findsNothing);
  });

  test('parsers preserve missing data and explicit zero load records', () {
    final week = parseProgressWeek({
      'startDate': '2026-12-07',
      'sessions': null,
      'volumeKg': null,
    });
    final metric = parseExerciseMetric({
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

  testWidgets('live metrics open their bottom panel', (tester) async {
    await pump(tester, LoadedProgressRepository());
    await openProgressHistory(tester);
    await tester.scrollUntilVisible(find.text('80 kg'), 250);
    await tester.pumpAndSettle();
    await tester.tap(find.text('80 kg'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('progress-exercise-record-sheet')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('progress-exercise-record-chart')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('progress-exercise-record-close')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('1 set'), 350);
    expect(tester.takeException(), isNull);
  });

  testWidgets('exercise records switch load and reps in one bottom panel', (
    tester,
  ) async {
    await pump(tester, LoadedProgressRepository());
    await openProgressHistory(tester);
    await tester.scrollUntilVisible(find.text('80 kg'), 250);
    final preview = find.byKey(
      const ValueKey('progress-exercise-preview-barbell-bench-press'),
    );
    MiniChartPainter previewPainter() =>
        tester.widget<CustomPaint>(preview).painter! as MiniChartPainter;
    await tester.ensureVisible(preview);
    expect(previewPainter().values.whereType<double>(), [80, 80]);
    expect(
      tester.getTopLeft(find.text('80 kg')).dx,
      greaterThan(tester.getTopLeft(find.text('Bench Press')).dx),
    );
    expect(
      tester.getTopLeft(preview).dy,
      greaterThan(tester.getBottomLeft(find.text('12 reps')).dy),
    );
    await tester.ensureVisible(find.text('80 kg'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('80 kg'));
    await tester.pumpAndSettle();

    final sheet = find.byKey(const Key('progress-exercise-record-sheet'));
    final chart = find.byKey(const Key('progress-exercise-record-chart'));
    expect(sheet, findsOneWidget);
    final sheetElement = tester.element(sheet);
    expect(find.byKey(const Key('progress-screen')), findsOneWidget);
    expect(find.text('Bench Press'), findsWidgets);
    expect(
      (tester.widget<CustomPaint>(chart).painter! as DetailChartPainter)
          .values
          .last,
      80,
    );

    await tester.tap(find.byKey(const Key('progress-record-mode-reps')));
    await tester.pumpAndSettle();
    expect(sheet, findsOneWidget);
    expect(tester.element(sheet), same(sheetElement));
    expect(
      (tester.widget<CustomPaint>(chart).painter! as DetailChartPainter)
          .values
          .last,
      12,
    );
    expect(
      (tester.widget<CustomPaint>(chart).painter! as DetailChartPainter)
          .integerAxis,
      isTrue,
    );
    await tester.tap(find.byKey(const Key('progress-record-mode-load')));
    await tester.pumpAndSettle();
    expect(sheet, findsOneWidget);
    expect(tester.element(sheet), same(sheetElement));
    expect(
      (tester.widget<CustomPaint>(chart).painter! as DetailChartPainter)
          .values
          .last,
      80,
    );

    await tester.tap(find.byKey(const Key('progress-exercise-record-close')));
    await tester.pumpAndSettle();
    expect(sheet, findsNothing);
    await tester.tap(find.text('12 reps'));
    await tester.pumpAndSettle();
    expect(sheet, findsOneWidget);
    expect(
      (tester.widget<CustomPaint>(chart).painter! as DetailChartPainter)
          .values
          .last,
      12,
    );
    await tester.tap(find.byKey(const Key('progress-exercise-record-close')));
    await tester.pumpAndSettle();
    expect(previewPainter().values.whereType<double>(), [12]);
    await tester.tap(preview);
    await tester.pumpAndSettle();
    expect(
      (tester.widget<CustomPaint>(chart).painter! as DetailChartPainter)
          .integerAxis,
      isTrue,
    );
    await tester.tap(find.byKey(const Key('progress-exercise-record-close')));
    await tester.pumpAndSettle();
    final exerciseName = find.text('Bench Press');
    await tester.ensureVisible(exerciseName);
    await tester.tap(exerciseName);
    await tester.pumpAndSettle();
    expect(
      (tester.widget<CustomPaint>(chart).painter! as DetailChartPainter)
          .values
          .last,
      80,
    );
  });

  testWidgets(
    'exercise preview uses weekly workout bests when trends are missing',
    (tester) async {
      await pump(
        tester,
        CustomProgressRepository(
          (_) async => ProgressData(
            weeks: [
              for (final day in [7, 14, 21])
                ProgressWeek(1, 0, startDate: DateTime(2026, 12, day)),
            ],
            muscles: const [],
            metrics: const [ExerciseMetric('Row', [], exerciseId: 'row')],
            history: [
              WorkoutHistory(DateTime(2026, 12, 3, 12).toUtc(), const [
                WorkoutHistorySet('row', 50, 200),
              ]),
              WorkoutHistory(DateTime(2026, 12, 9, 12).toUtc(), const [
                WorkoutHistorySet('row', 12, 45),
                WorkoutHistorySet('row', 8, 50),
                WorkoutHistorySet('other', 30, 100),
              ]),
              WorkoutHistory(DateTime(2026, 12, 22, 12).toUtc(), const [
                WorkoutHistorySet('row', 10, 55),
              ]),
            ],
          ),
        ),
      );
      await openProgressHistory(tester);
      final preview = find.byKey(
        const ValueKey('progress-exercise-preview-row'),
      );
      await tester.scrollUntilVisible(preview.hitTestable(), 150);
      await tester.pumpAndSettle();
      MiniChartPainter painter() =>
          tester.widget<CustomPaint>(preview).painter! as MiniChartPainter;
      expect(painter().values, [50, null, 55]);
      expect(find.text('55 kg'), findsOneWidget);
      await tester.tap(preview);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('progress-record-mode-reps')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('progress-exercise-record-close')));
      await tester.pumpAndSettle();
      expect(painter().values, [12, null, 10]);
      expect(find.text('12 reps'), findsOneWidget);
    },
  );

  testWidgets(
    'one body weight reading draws a flat line to one dot on the right',
    (tester) async {
      final date = DateTime(2026, 12, 10);
      await pump(
        tester,
        CustomProgressRepository(
          (_) async => ProgressData(
            weeks: const [],
            muscles: const [],
            metrics: const [],
            history: const [],
            weightPoints: [WeightPoint(date, 74)],
          ),
        ),
      );
      final card = find.byKey(const Key('progress-body-weight-card'));
      await tester.scrollUntilVisible(card, 250);
      final preview =
          tester
                  .widget<CustomPaint>(
                    find.descendant(
                      of: card,
                      matching: find.byWidgetPredicate(
                        (widget) =>
                            widget is CustomPaint &&
                            widget.painter is MiniChartPainter,
                      ),
                    ),
                  )
                  .painter!
              as MiniChartPainter;
      expect(preview.pointDates, [date]);
      expect(
        (Canvas canvas) => preview.paint(canvas, const Size(100, 40)),
        paints
          ..line(p1: const Offset(2, 20), p2: const Offset(98, 20))
          ..circle(x: 98, y: 20, radius: 2),
      );

      await tester.tap(card);
      await tester.pumpAndSettle();
      final detail =
          tester
                  .widget<CustomPaint>(
                    find.byKey(const Key('progress-body-weight-detail-chart')),
                  )
                  .painter!
              as DetailChartPainter;
      expect(detail.pointDates, [date]);
      expect(detail.values, hasLength(1));
      expect(
        (Canvas canvas) => detail.paint(canvas, const Size(300, 220)),
        paints..circle(x: 290, radius: 4),
      );
    },
  );

  testWidgets('dated body weight entries open a chart in the preferred unit', (
    tester,
  ) async {
    final firstDate = DateTime(2026, 12, 3);
    final secondDate = DateTime(2026, 12, 10);
    final repository = CustomProgressRepository(
      (_) async => ProgressData(
        weeks: [
          for (var index = 0; index < 8; index++)
            ProgressWeek(
              0,
              0,
              startDate: DateTime(2026, 10, 26).add(Duration(days: 7 * index)),
            ),
        ],
        muscles: const [],
        metrics: const [],
        history: const [],
        currentWeightKg: 74,
        weightPoints: [WeightPoint(firstDate, 75), WeightPoint(secondDate, 74)],
      ),
    );

    await pump(tester, repository, locale: const Locale('en', 'US'));
    final card = find.byKey(const Key('progress-body-weight-card'));
    await tester.scrollUntilVisible(card, 250);
    expect(card, findsOneWidget);
    expect(find.text('163.1 lb'), findsOneWidget);
    final preview = tester.widget<CustomPaint>(
      find.descendant(
        of: card,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint && widget.painter is MiniChartPainter,
        ),
      ),
    );
    final previewPainter = preview.painter! as MiniChartPainter;
    expect(previewPainter.rangeStart, firstDate);
    expect(previewPainter.rangeEnd, secondDate);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(ProgressScreen)),
    );
    container.read(unitPreferenceProvider.notifier).setImperial(false);
    await tester.pumpAndSettle();
    expect(find.text('74 kg'), findsOneWidget);

    container.read(unitPreferenceProvider.notifier).setImperial(true);
    await tester.pumpAndSettle();
    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('progress-body-weight-detail-sheet')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('progress-screen')), findsOneWidget);
    expect(find.text('Body Weight'), findsOneWidget);
    expect(find.text('Weight history'), findsOneWidget);
    expect(find.text('165.3 lb'), findsWidgets);
    expect(find.text('163.1 lb'), findsWidgets);
    final chart = tester.widget<CustomPaint>(
      find.byKey(const Key('progress-body-weight-detail-chart')),
    );
    final painter = chart.painter! as DetailChartPainter;
    expect(painter.pointDates, [firstDate, secondDate]);
    expect(painter.rangeStart, firstDate);
    expect(painter.rangeEnd, secondDate);
    expect(painter.values[0], closeTo(165.35, 0.01));
    expect(painter.values[1], closeTo(163.14, 0.01));
    await tester.tap(
      find.byKey(const Key('progress-body-weight-detail-close')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('progress-body-weight-detail-sheet')),
      findsNothing,
    );
    expect(card, findsOneWidget);
  });

  testWidgets('transformation opens with empty account photo slots', (
    tester,
  ) async {
    await pump(tester, LoadedProgressRepository());
    await tester.tap(find.text('Transform'));
    await tester.pumpAndSettle();
    expect(find.text('Transform'), findsWidgets);
    expect(find.text('Add front photo'), findsNWidgets(2));
    expect(find.textContaining('251'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    '7-A edit set dialog validates reps and decimal loads inline before applying',
    (tester) async {
      final repo = CustomProgressRepository(
        (weeks) async => ProgressData(
          weeks: [
            for (var i = 0; i < weeks; i++)
              ProgressWeek(1, 500, startDate: DateTime.utc(2026, 12, 7)),
          ],
          muscles: const [MuscleCount('Chest', 1)],
          metrics: [
            ExerciseMetric(
              'Bench Press',
              List<double?>.filled(weeks, 80),
              exerciseId: 'barbell-bench-press',
              weeklyBestRepetitions: List<int?>.filled(weeks, 5),
              bestLoadKg: 80,
              bestRepetitions: 5,
            ),
          ],
          history: [
            WorkoutHistory(DateTime.utc(2026, 12, 5), const [
              WorkoutHistorySet('barbell-bench-press', 5, 80),
            ], id: 'workout-1'),
          ],
        ),
      );

      await pump(
        tester,
        repo,
        workoutRepoBuilder: (local) =>
            ConfigurableWorkoutRepository(local)..failWorkoutLookup = true,
      );

      await openProgressHistory(tester);
      final workoutRow = find.text('1 set').hitTestable();
      await tester.scrollUntilVisible(workoutRow, 250);
      await tester.pumpAndSettle();
      await tester.tap(workoutRow);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('workout-edit-button')));
      await tester.pumpAndSettle();
      expect(find.text('EDIT WORKOUT'), findsOneWidget);

      await tester.tap(find.widgetWithText(ListTile, 'Bench Press'));
      await tester.pumpAndSettle();
      expect(find.text('Edit set'), findsOneWidget);

      final fields = find.byType(TextField);

      // Invalid load: NaN
      await tester.enterText(fields.at(1), 'NaN');
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(find.text('Edit set'), findsOneWidget);
      expect(
        find.text('Enter a valid load from 0 to 1000 kg.'),
        findsOneWidget,
      );

      // Invalid load: >2 decimal places
      await tester.enterText(fields.at(1), '62.125');
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(find.text('Edit set'), findsOneWidget);
      expect(
        find.text('Use up to 2 decimal places (0–1000 kg).'),
        findsOneWidget,
      );

      // Invalid reps: 0
      await tester.enterText(fields.at(0), '0');
      await tester.enterText(fields.at(1), '62.25');
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(find.text('Edit set'), findsOneWidget);
      expect(find.text('Enter a whole number from 1 to 500.'), findsOneWidget);

      // Invalid reps: 501 (>500)
      await tester.enterText(fields.at(0), '501');
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(find.text('Edit set'), findsOneWidget);
      expect(find.text('Enter a whole number from 1 to 500.'), findsOneWidget);

      // Valid input applies cleanly
      await tester.enterText(fields.at(0), '8');
      await tester.enterText(fields.at(1), '62.25');
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();

      expect(find.text('Edit set'), findsNothing);
      expect(find.text('8 reps · 62.25 kg'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    '7-B edit save failure keeps sheet open and shows inline sheet error',
    (tester) async {
      late ConfigurableWorkoutRepository workoutRepo;
      final repo = CustomProgressRepository(
        (weeks) async => ProgressData(
          weeks: [
            for (var i = 0; i < weeks; i++)
              ProgressWeek(1, 400, startDate: DateTime.utc(2026, 12, 7)),
          ],
          muscles: const [MuscleCount('Chest', 1)],
          metrics: const [],
          history: [
            WorkoutHistory(DateTime.utc(2026, 12, 5), const [
              WorkoutHistorySet('barbell-bench-press', 5, 80),
            ], id: 'workout-1'),
          ],
        ),
      );

      await pump(
        tester,
        repo,
        workoutRepoBuilder: (local) {
          workoutRepo = ConfigurableWorkoutRepository(local)
            ..failWorkoutLookup = true
            ..failFinish = true;
          return workoutRepo;
        },
      );

      await openProgressHistory(tester);
      await tester.scrollUntilVisible(find.text('1 set'), 250);
      await tester.ensureVisible(find.text('1 set'));
      await tester.drag(
        find.byKey(const Key('progress-screen')),
        const Offset(0, -160),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 set'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('workout-edit-button')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('SAVE CHANGES'));
      await tester.pumpAndSettle();

      expect(workoutRepo.finishCalls, 1);
      expect(find.text('EDIT WORKOUT'), findsOneWidget);
      expect(find.byKey(const Key('edit-workout-sheet-error')), findsOneWidget);
      expect(
        find.text(
          'Could not save changes. Check your connection and try again.',
        ),
        findsOneWidget,
      );
      expect(find.text('SAVE CHANGES'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    '7-D delete failure keeps workout detail open and shows inline notice',
    (tester) async {
      late ConfigurableWorkoutRepository workoutRepo;
      final repo = CustomProgressRepository(
        (weeks) async => ProgressData(
          weeks: [
            for (var i = 0; i < weeks; i++)
              ProgressWeek(1, 400, startDate: DateTime.utc(2026, 12, 7)),
          ],
          muscles: const [MuscleCount('Chest', 1)],
          metrics: const [],
          history: [
            WorkoutHistory(DateTime.utc(2026, 12, 5), const [
              WorkoutHistorySet('barbell-bench-press', 5, 80),
            ], id: 'workout-1'),
          ],
        ),
      );

      await pump(
        tester,
        repo,
        workoutRepoBuilder: (local) {
          workoutRepo = ConfigurableWorkoutRepository(local)..failDelete = true;
          return workoutRepo;
        },
      );

      await openProgressHistory(tester);
      await tester.scrollUntilVisible(find.text('1 set'), 250);
      await tester.ensureVisible(find.text('1 set'));
      await tester.drag(
        find.byKey(const Key('progress-screen')),
        const Offset(0, -160),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 set'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('workout-delete-button')));
      await tester.pumpAndSettle();
      expect(find.text('Delete workout?'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(workoutRepo.deleteCalls, 1);
      expect(find.text('WORKOUT DETAILS'), findsOneWidget);
      expect(find.byKey(const Key('workout-detail-notice')), findsOneWidget);
      expect(
        find.text('Could not delete workout. Retry when connected.'),
        findsOneWidget,
      );

      // Closing detail clears the stale notice.
      await tester.tap(find.byKey(const Key('workout-detail-back')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('progress-history-notice')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    '7-C muscle card shows clean relative percentages and opens muscle map with retry',
    (tester) async {
      var failLoad = false;
      final repo = CustomProgressRepository((weeks) async {
        if (failLoad) throw StateError('offline');
        return ProgressData(
          weeks: [
            for (var i = 0; i < weeks; i++)
              ProgressWeek(1, 600, startDate: DateTime.utc(2026, 12, 7)),
          ],
          muscles: [
            for (final entry in exerciseTargetLabels.entries)
              MuscleCount(
                entry.value,
                entry.key == 'chest'
                    ? 3
                    : entry.key == 'leg'
                    ? 1
                    : 0,
                targetId: entry.key,
              ),
          ],
          metrics: const [],
          history: [
            WorkoutHistory(DateTime.utc(2026, 12, 5), const [
              WorkoutHistorySet('barbell-bench-press', 8, 60),
            ]),
          ],
        );
      });

      await pump(tester, repo);

      await tester.scrollUntilVisible(
        find.byKey(const Key('progress-muscle-map-preview')),
        250,
      );
      await tester.pumpAndSettle();

      expect(find.text('SETS BY MUSCLE GROUP'), findsOneWidget);
      expect(find.textContaining('Chest 100%'), findsOneWidget);
      expect(find.textContaining('Lower Body 33%'), findsOneWidget);
      expect(find.textContaining('Back 0%'), findsOneWidget);
      expect(find.textContaining('100.0%'), findsNothing);
      expect(find.textContaining('33.333'), findsNothing);

      final previewRadar = tester.widget<RadarChart>(find.byType(RadarChart));
      expect(previewRadar.data, hasLength(6));
      expect(previewRadar.centerLabel, 'VOLUME');
      expect(previewRadar.minVisualFraction, greaterThan(0));

      await tester.ensureVisible(find.text('Detailed').first);
      await tester.tap(find.text('Detailed').first);
      await tester.pumpAndSettle();
      expect(
        tester.widget<RadarChart>(find.byType(RadarChart)).data,
        hasLength(15),
      );
      expect(find.textContaining('Leg 33%'), findsOneWidget);
      expect(find.textContaining('Back / Wing 0%'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const Key('progress-muscle-map-preview')),
      );
      await tester.tap(find.byKey(const Key('progress-muscle-map-preview')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('muscle-map-screen')), findsOneWidget);
      expect(find.text('LAST 8 WEEKS'), findsOneWidget);
      expect(find.text('CHEST · 3 sets'), findsNothing);

      final expandedCard = find.byKey(
        const Key('muscle-focus-detail-radar-card'),
      );
      final expandedPercentages = find.byKey(
        const Key('muscle-focus-radar-percentages'),
      );
      final expandedModeSwitch = find.byKey(
        const Key('muscle-focus-radar-mode-switch'),
      );
      expect(
        find.descendant(of: expandedCard, matching: expandedPercentages),
        findsOneWidget,
      );
      expect(
        find.descendant(of: expandedCard, matching: expandedModeSwitch),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(expandedModeSwitch).dy,
        greaterThan(tester.getBottomLeft(expandedPercentages).dy),
      );

      final expandedRadar = tester.widget<RadarChart>(
        find.byKey(const Key('muscle-focus-detail-radar')),
      );
      expect(expandedRadar.smoothCurve, isTrue);
      expect(expandedRadar.minVisualFraction, greaterThan(0));
      expect(expandedRadar.pointColors, hasLength(6));
      expect(
        find.byKey(const Key('muscle-focus-detail-rows-card')),
        findsNothing,
      );
      expect(find.text('Sets by Muscle Group'), findsNothing);

      await tester.tap(find.text('Detailed').first);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('muscle-focus-detail-rows-card')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<RadarChart>(
              find.byKey(const Key('muscle-focus-detail-radar')),
            )
            .pointColors,
        hasLength(15),
      );

      final chestLegend = find.byKey(
        const Key('muscle-focus-radar-legend-chest'),
      );
      await tester.ensureVisible(chestLegend);
      await tester.pumpAndSettle();
      await tester.tap(chestLegend);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('muscle-focus-selection-callout')),
        findsOneWidget,
      );

      // Simulate a refresh failure while viewing the muscle map and verify retry.
      failLoad = true;
      final state = tester.state<ProgressScreenState>(
        find.byType(ProgressScreen),
      );
      await state.refresh();
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('muscle-map-retry')), findsOneWidget);
      final callsBeforeRetry = repo.loadCalls;
      failLoad = false;
      await tester.ensureVisible(find.byKey(const Key('muscle-map-retry')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('muscle-map-retry')));
      await tester.pumpAndSettle();

      expect(repo.loadCalls, greaterThan(callsBeforeRetry));
      expect(find.byKey(const Key('muscle-map-retry')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    '7-F & 7-M fractional weights, negative fractional delta, and BEST tile render accurately',
    (tester) async {
      final repo = CustomProgressRepository(
        (weeks) async => ProgressData(
          weeks: [
            for (var i = 0; i < weeks; i++)
              ProgressWeek(
                1,
                500,
                startDate: DateTime.utc(
                  2026,
                  12,
                  7,
                ).subtract(Duration(days: 7 * (weeks - i - 1))),
              ),
          ],
          muscles: const [MuscleCount('Chest', 2)],
          metrics: [
            ExerciseMetric(
              'Incline Press',
              [for (var i = 0; i < weeks - 2; i++) null, 62.75, 62.25],
              exerciseId: 'incline-press',
              weeklyBestRepetitions: [
                for (var i = 0; i < weeks - 1; i++) null,
                10,
              ],
              bestLoadKg: 62.75,
              bestRepetitions: 10,
            ),
            ExerciseMetric(
              'Row',
              [for (var i = 0; i < weeks - 1; i++) null, 62.5],
              exerciseId: 'row',
              weeklyBestRepetitions: [
                for (var i = 0; i < weeks - 1; i++) null,
                12,
              ],
              bestLoadKg: 62.5,
              bestRepetitions: 12,
            ),
          ],
          history: [
            WorkoutHistory(DateTime.utc(2026, 12, 5), const [
              WorkoutHistorySet('incline-press', 10, 62.25),
            ]),
          ],
          currentWeightKg: 78.25,
        ),
      );

      await pump(tester, repo);

      await openProgressHistory(tester);
      await tester.scrollUntilVisible(find.text('62.75 kg'), 250);
      expect(find.text('62.75 kg'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('62.5 kg'), 250);
      expect(find.text('62.5 kg'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('62.75 kg'), -250);
      await tester.pumpAndSettle();
      await tester.tap(find.text('62.75 kg'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('progress-exercise-record-sheet')),
        findsOneWidget,
      );
      expect(find.textContaining('62.25kg'), findsOneWidget);
      expect(find.text('START'), findsOneWidget);
      expect(find.text('CHANGE'), findsOneWidget);
      expect(find.text('BEST'), findsOneWidget);
      expect(find.text('GOAL'), findsNothing);
      expect(find.text('-0.5kg'), findsOneWidget);
      expect(find.text('62.75kg'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  test('7-G chart painters render cleanly across 4, 8, 12 week, zero-max, and max=1 series', () {
    void paintAll(CustomPainter painter, Size size) {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      painter.paint(canvas, size);
      recorder.endRecording().dispose();
    }

    final seriesList = <List<double?>>[
      const [0, 0, 0, 0],
      const [0, 1, 0, 1],
      const [400, 600, null, 1200],
      const [0, 1, 2, 1, 3, 2, 0, 1],
      const [
        1200,
        15000,
        12500,
        null,
        9800,
        11200,
        14000,
        8400,
        10200,
        13100,
        9000,
        15000,
      ],
      const [80],
      const [null, null, null, null],
    ];

    for (final values in seriesList) {
      final labels = [for (var i = 0; i < values.length; i++) '11/${i + 1}'];
      for (final size in const [
        Size(280, 154),
        Size(320, 210),
        Size(180, 48),
        Size(40, 20),
      ]) {
        for (final scaler in const [
          TextScaler.noScaling,
          TextScaler.linear(2.0),
        ]) {
          paintAll(
            WeeklyTrendPainter(
              values: values,
              labels: labels,
              color: Colors.orange,
              gridColor: Colors.grey,
              labelColor: Colors.white70,
              bars: false,
              textScaler: scaler,
            ),
            size,
          );
          paintAll(
            WeeklyTrendPainter(
              values: values,
              labels: labels,
              color: Colors.cyan,
              gridColor: Colors.grey,
              labelColor: Colors.white70,
              bars: true,
              integerAxis: true,
              textScaler: scaler,
            ),
            size,
          );
          paintAll(
            DetailChartPainter(
              values: values,
              weekLabels: labels,
              color: Colors.orange,
              card: Colors.black,
              hairline: Colors.grey,
              muted: Colors.white70,
              textScaler: scaler,
            ),
            size,
          );
          paintAll(MiniChartPainter(values, Colors.green), size);
        }
      }
    }
  });

  testWidgets('7-H interactive controls meet 48dp minimum touch targets', (
    tester,
  ) async {
    await pump(tester, LoadedProgressRepository(), size: const Size(360, 800));

    final progressSwitch = tester.getSize(
      find.ancestor(of: find.text('Progress'), matching: find.byType(InkWell)),
    );
    final transformationSwitch = tester.getSize(
      find.ancestor(of: find.text('Transform'), matching: find.byType(InkWell)),
    );
    expect(progressSwitch.height, greaterThanOrEqualTo(48));
    expect(transformationSwitch.height, greaterThanOrEqualTo(48));

    for (final weeks in const [4, 8, 12]) {
      final chipSize = tester.getSize(
        find.byKey(Key('progress-period-$weeks')),
      );
      expect(
        chipSize.height,
        greaterThanOrEqualTo(48),
        reason: 'ChoiceChip for $weeks weeks must be >= 48dp tall',
      );
      expect(chipSize.width, greaterThanOrEqualTo(48));
    }

    await openProgressHistory(tester);
    final record = find.text('80 kg');
    await tester.scrollUntilVisible(record, 250);
    await Scrollable.ensureVisible(tester.element(record), alignment: .5);
    await tester.pumpAndSettle();
    await tester.tap(record.hitTestable());
    await tester.pumpAndSettle();

    final detailBackSize = tester.getSize(
      find.byKey(const Key('progress-exercise-record-close')),
    );
    expect(detailBackSize.width, greaterThanOrEqualTo(48));
    expect(detailBackSize.height, greaterThanOrEqualTo(48));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    '7-H ProgressScreen, detail view, and workout detail render at 200% text scale on 360px width with zero overflow',
    (tester) async {
      final repo = CustomProgressRepository(
        (weeks) async => ProgressData(
          weeks: [
            for (var i = 0; i < weeks; i++)
              ProgressWeek(
                i % 3,
                400 + i * 150,
                startDate: DateTime.utc(
                  2026,
                  12,
                  7,
                ).subtract(Duration(days: 7 * (weeks - i - 1))),
                bodyweightRepetitions: 15 + i * 5,
              ),
          ],
          muscles: const [
            MuscleCount('Back', 2),
            MuscleCount('Chest', 4),
            MuscleCount('Shoulders', 1),
            MuscleCount('Arms', 2),
            MuscleCount('Core', 1),
            MuscleCount('Legs', 3),
          ],
          metrics: [
            ExerciseMetric(
              'Barbell Bench Press',
              [for (var i = 0; i < weeks; i++) 60.0 + i * 2.5],
              exerciseId: 'barbell-bench-press',
              weeklyBestRepetitions: [for (var i = 0; i < weeks; i++) 8 + i],
              bestLoadKg: 77.5,
              bestRepetitions: 15,
            ),
          ],
          history: [
            WorkoutHistory(DateTime.utc(2026, 12, 5), const [
              WorkoutHistorySet('barbell-bench-press', 8, 77.5),
              WorkoutHistorySet('push-up', 20, null),
            ], id: 'workout-1'),
          ],
          currentWeightKg: 78.5,
        ),
      );

      await pump(
        tester,
        repo,
        workoutRepoBuilder: (local) =>
            ConfigurableWorkoutRepository(local)..failDelete = true,
        size: const Size(360, 800),
        textScaler: const TextScaler.linear(2.0),
      );

      expect(tester.takeException(), isNull);

      // Scroll the bento and radar before opening the other segment.
      await tester.scrollUntilVisible(
        find.byKey(const Key('progress-bodyweight-card')),
        200,
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('progress-muscle-map-preview')),
        200,
      );
      expect(
        find.byKey(const Key('progress-muscle-map-preview')),
        findsOneWidget,
      );
      await openProgressHistory(tester);
      await tester.scrollUntilVisible(find.text('77.5 kg'), 200);
      await tester.scrollUntilVisible(find.text('2 sets'), 200);
      await tester.ensureVisible(find.text('2 sets'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Open _WorkoutDetail and also show inline notice at 200% text scale.
      await tester.tap(find.text('2 sets'));
      await tester.pumpAndSettle();
      expect(find.text('WORKOUT DETAILS'), findsOneWidget);
      await tester.tap(find.byKey(const Key('workout-delete-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('workout-detail-notice')), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const Key('workout-detail-exercise-1')),
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('workout-detail-scroll')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.ensureVisible(
        find.byKey(const Key('workout-detail-set-1-0')),
      );
      await tester.pumpAndSettle();
      expect(find.text('×20'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Return to ProgressScreen and open an exercise record panel at 200% text scale.
      await tester.tap(find.byKey(const Key('workout-detail-back')));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('77.5 kg'), 200);
      await tester.ensureVisible(find.text('77.5 kg'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('77.5 kg'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('progress-exercise-record-sheet')),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.text('BEST'),
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('progress-exercise-record-sheet')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    '7-I bodyweight repetitions card renders weekly and period totals when present',
    (tester) async {
      final parsedWeek = parseProgressWeek({
        'startDate': '2026-12-07',
        'sessions': 2,
        'volumeKg': 1200,
        'bodyweightRepetitions': 45,
        'weightedRepetitions': 24,
      });
      expect(parsedWeek.bodyweightRepetitions, 45);
      expect(parsedWeek.weightedRepetitions, 24);

      final repoWithBodyweight = CustomProgressRepository(
        (weeks) async => ProgressData(
          weeks: [
            ProgressWeek(
              1,
              400,
              startDate: DateTime.utc(2026, 11, 16),
              bodyweightRepetitions: 10,
              weightedRepetitions: 8,
            ),
            ProgressWeek(
              1,
              500,
              startDate: DateTime.utc(2026, 11, 23),
              bodyweightRepetitions: 20,
            ),
            ProgressWeek(
              0,
              0,
              startDate: DateTime.utc(2026, 11, 30),
              bodyweightRepetitions: null,
            ),
            ProgressWeek(
              1,
              600,
              startDate: DateTime.utc(2026, 12, 7),
              bodyweightRepetitions: 15,
              weightedRepetitions: 12,
            ),
          ],
          muscles: const [MuscleCount('Chest', 2)],
          metrics: const [],
          history: [
            WorkoutHistory(DateTime.utc(2026, 12, 5), const [
              WorkoutHistorySet('push-up', 15, null),
            ]),
          ],
        ),
      );

      await pump(tester, repoWithBodyweight);

      await tester.scrollUntilVisible(
        find.byKey(const Key('progress-bodyweight-card')),
        250,
      );
      await tester.ensureVisible(
        find.byKey(const Key('progress-bodyweight-card')),
      );
      await Scrollable.ensureVisible(
        tester.element(find.byKey(const Key('progress-bodyweight-card'))),
        alignment: .5,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('progress-bodyweight-card')), findsOneWidget);
      expect(find.text('Bodyweight repetitions'), findsOneWidget);
      await tester.tap(find.byKey(const Key('progress-bodyweight-card')));
      await tester.pumpAndSettle();
      expect(find.text('BODYWEIGHT REPETITIONS'), findsWidgets);
      expect(find.text('15 reps this week'), findsOneWidget);
      expect(find.text('45 reps in this period'), findsOneWidget);
      final sheet = find.byKey(const Key('progress-bodyweight-detail-sheet'));
      final sheetElement = tester.element(sheet);
      await tester.tap(find.byKey(const Key('progress-reps-mode-weighted')));
      await tester.pumpAndSettle();
      expect(tester.element(sheet), same(sheetElement));
      expect(find.text('12 reps this week'), findsOneWidget);
      expect(find.text('20 reps in this period'), findsOneWidget);
      await tester.tap(
        find.byKey(const Key('progress-bodyweight-detail-close')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Weighted repetitions'), findsOneWidget);
      await tester.tap(find.byKey(const Key('progress-bodyweight-card')));
      await tester.pumpAndSettle();
      expect(find.text('12 reps this week'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('7-I bodyweight repetitions card remains visible when empty', (
    tester,
  ) async {
    await pump(tester, EmptyProgressRepository());
    await tester.scrollUntilVisible(
      find.byKey(const Key('progress-bodyweight-card')),
      250,
    );
    expect(find.byKey(const Key('progress-bodyweight-card')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('7-I bodyweight repetitions card remains visible when offline', (
    tester,
  ) async {
    await pump(tester, FailingProgressRepository());
    await tester.scrollUntilVisible(
      find.byKey(const Key('progress-bodyweight-card')),
      250,
    );
    expect(find.byKey(const Key('progress-bodyweight-card')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    '7-K failed sync still loads and displays locally queued pending workouts',
    (tester) async {
      late ConfigurableWorkoutRepository workoutRepo;

      await pump(
        tester,
        FailingProgressRepository(),
        workoutRepoBuilder: (local) {
          workoutRepo = ConfigurableWorkoutRepository(local)
            ..failSync = true
            ..pendingOperations = [
              QueuedWorkoutOperation(
                sequence: 1,
                ownerUid: 'user-1',
                operationId: 'op-1',
                method: 'POST',
                payload: const {'sets': []},
                queuedAt: DateTime.utc(2026, 12, 7),
                attemptCount: 1,
              ),
            ];
          return workoutRepo;
        },
      );

      expect(workoutRepo.pendingCalls, greaterThanOrEqualTo(1));
      await openProgressHistory(tester);
      await tester.scrollUntilVisible(find.text('Workout saved locally'), 250);
      expect(find.text('Workout saved locally'), findsOneWidget);
      expect(
        find.byKey(const Key('progress-pending-sync-banner')),
        findsOneWidget,
      );
      expect(find.text('1 pending'), findsOneWidget);
      await tester.tap(find.text('Workout saved locally'));
      await tester.pumpAndSettle();
      expect(workoutRepo.manualSyncCalls, 1);
      expect(find.text('1 pending'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    '7-L bodyweight sets show Bodyweight, singular set grammar, and readable exercise names',
    (tester) async {
      final repo = CustomProgressRepository(
        (weeks) async => ProgressData(
          weeks: [
            for (var i = 0; i < weeks; i++)
              ProgressWeek(1, 500, startDate: DateTime.utc(2026, 12, 7)),
          ],
          muscles: const [MuscleCount('Chest', 2)],
          metrics: [
            ExerciseMetric(
              'Push Up',
              List<double?>.filled(weeks, null),
              exerciseId: 'push-up',
              weeklyBestRepetitions: List<int?>.filled(weeks, 15),
              bestRepetitions: 15,
            ),
          ],
          history: [
            WorkoutHistory(DateTime.utc(2026, 12, 6), const [
              WorkoutHistorySet('push-up', 15, null),
              WorkoutHistorySet('incline-dumbbell-press', 1, 22.5),
            ], id: 'w-2'),
            WorkoutHistory(DateTime.utc(2026, 12, 5), const [
              WorkoutHistorySet('push-up', 12, null),
            ], id: 'w-1'),
          ],
        ),
      );

      await pump(tester, repo);

      await openProgressHistory(tester);
      await tester.scrollUntilVisible(find.text('1 set'), 250);
      await tester.ensureVisible(find.text('1 set'));
      expect(find.text('1 set'), findsOneWidget);
      expect(find.text('1 sets'), findsNothing);
      expect(find.text('2 sets'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('2 sets'), 250);
      await tester.drag(
        find.byKey(const Key('progress-screen')),
        const Offset(0, -160),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('2 sets'));
      await tester.pumpAndSettle();

      final pushUp = find.byKey(const Key('workout-detail-exercise-0'));
      final incline = find.byKey(const Key('workout-detail-exercise-1'));
      expect(
        find.descendant(of: pushUp, matching: find.text('Push Up')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: pushUp, matching: find.text('1 set')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: pushUp, matching: find.text('BW')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: pushUp, matching: find.text('×15')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: incline,
          matching: find.text('Incline Dumbbell Press'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: incline, matching: find.text('22.5kg')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: incline, matching: find.text('×1')),
        findsOneWidget,
      );
      expect(find.text('1 sets'), findsNothing);
      expect(find.textContaining('BW kg'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('muscle map hides retry while loading and shows retry on error', (
    tester,
  ) async {
    Completer<ProgressData>? pendingLoad;
    final repo = CustomProgressRepository((weeks) {
      if (pendingLoad != null) {
        return pendingLoad.future;
      }
      return Future.value(
        ProgressData(
          weeks: [
            for (var i = 0; i < weeks; i++)
              ProgressWeek(1, 600, startDate: DateTime.utc(2026, 12, 7)),
          ],
          muscles: const [MuscleCount('Chest', 2)],
          metrics: const [],
          history: [
            WorkoutHistory(DateTime.utc(2026, 12, 5), const [
              WorkoutHistorySet('barbell-bench-press', 8, 60),
            ]),
          ],
        ),
      );
    });

    await pump(tester, repo);

    await tester.scrollUntilVisible(
      find.byKey(const Key('progress-muscle-map-preview')).hitTestable(),
      250,
    );
    await tester.tap(find.byKey(const Key('progress-muscle-map-preview')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('muscle-map-screen')), findsOneWidget);
    expect(find.byKey(const Key('muscle-map-retry')), findsNothing);

    pendingLoad = Completer<ProgressData>();
    final state = tester.state<ProgressScreenState>(
      find.byType(ProgressScreen),
    );
    final refreshFuture = state.refresh();
    await tester.pump();

    expect(find.text('Loading muscle data…'), findsOneWidget);
    expect(find.byKey(const Key('muscle-map-retry')), findsNothing);

    pendingLoad.completeError(StateError('offline'));
    await refreshFuture;
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('muscle-map-retry')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'removing all sets in edit workout shows empty hint and disables save',
    (tester) async {
      final repo = CustomProgressRepository(
        (weeks) async => ProgressData(
          weeks: [
            for (var i = 0; i < weeks; i++)
              ProgressWeek(1, 400, startDate: DateTime.utc(2026, 12, 7)),
          ],
          muscles: const [MuscleCount('Chest', 1)],
          metrics: const [],
          history: [
            WorkoutHistory(DateTime.utc(2026, 12, 5), const [
              WorkoutHistorySet('barbell-bench-press', 5, 80),
            ], id: 'workout-1'),
          ],
        ),
      );

      await pump(
        tester,
        repo,
        workoutRepoBuilder: (local) =>
            ConfigurableWorkoutRepository(local)..failWorkoutLookup = true,
      );

      await openProgressHistory(tester);
      await tester.scrollUntilVisible(find.text('1 set'), 250);
      await tester.ensureVisible(find.text('1 set'));
      await tester.drag(
        find.byKey(const Key('progress-screen')),
        const Offset(0, -160),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 set'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('workout-edit-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('edit-workout-empty-hint')), findsNothing);

      await tester.tap(find.byTooltip('Remove set'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('edit-workout-empty-hint')), findsOneWidget);
      expect(
        find.text(
          'A workout needs at least one set. Close to cancel or delete the workout.',
        ),
        findsOneWidget,
      );
      final saveButton = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'SAVE CHANGES'),
      );
      expect(saveButton.onPressed, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'tapping another workout clears prior history notice before opening detail',
    (tester) async {
      final repo = CustomProgressRepository(
        (weeks) async => ProgressData(
          weeks: [
            for (var i = 0; i < weeks; i++)
              ProgressWeek(1, 500, startDate: DateTime.utc(2026, 12, 7)),
          ],
          muscles: const [MuscleCount('Chest', 3)],
          metrics: const [],
          history: [
            WorkoutHistory(DateTime.utc(2026, 12, 6), const [
              WorkoutHistorySet('barbell-bench-press', 5, 80),
            ], id: 'w-1'),
            WorkoutHistory(DateTime.utc(2026, 12, 5), const [
              WorkoutHistorySet('push-up', 12, null),
              WorkoutHistorySet('push-up', 10, null),
            ], id: 'w-2'),
          ],
        ),
      );

      await pump(
        tester,
        repo,
        workoutRepoBuilder: (local) => ConfigurableWorkoutRepository(local)
          ..failWorkoutLookup = true
          ..pendingOperations = [
            QueuedWorkoutOperation(
              sequence: 1,
              ownerUid: 'user-1',
              operationId: 'op-edit',
              method: 'PUT',
              payload: const {'sets': []},
              queuedAt: DateTime.utc(2026, 12, 6),
              attemptCount: 0,
            ),
          ],
      );

      await openProgressHistory(tester);
      await tester.scrollUntilVisible(find.text('1 set'), 250);
      await tester.ensureVisible(find.text('1 set'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 set'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('workout-edit-button')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('SAVE CHANGES'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('progress-history-notice')),
        250,
      );
      expect(find.byKey(const Key('progress-history-notice')), findsOneWidget);

      await tester.scrollUntilVisible(find.text('2 sets'), 250);
      await tester.ensureVisible(find.text('2 sets'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2 sets'));
      await tester.pumpAndSettle();

      expect(find.text('WORKOUT DETAILS'), findsOneWidget);
      expect(find.byKey(const Key('workout-detail-notice')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('edit workout sheet blocks dismissal while saving is in flight', (
    tester,
  ) async {
    final saveCompleter = Completer<void>();
    late ConfigurableWorkoutRepository workoutRepo;
    final repo = CustomProgressRepository(
      (weeks) async => ProgressData(
        weeks: [
          for (var i = 0; i < weeks; i++)
            ProgressWeek(1, 400, startDate: DateTime.utc(2026, 12, 7)),
        ],
        muscles: const [MuscleCount('Chest', 1)],
        metrics: const [],
        history: [
          WorkoutHistory(DateTime.utc(2026, 12, 5), const [
            WorkoutHistorySet('barbell-bench-press', 5, 80),
          ], id: 'workout-1'),
        ],
      ),
    );

    await pump(
      tester,
      repo,
      workoutRepoBuilder: (local) {
        workoutRepo = ConfigurableWorkoutRepository(local)
          ..failWorkoutLookup = true
          ..finishCompleter = saveCompleter;
        return workoutRepo;
      },
    );

    await openProgressHistory(tester);
    await tester.scrollUntilVisible(find.text('1 set'), 250);
    await tester.ensureVisible(find.text('1 set'));
    await tester.drag(
      find.byKey(const Key('progress-screen')),
      const Offset(0, -160),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 set'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('workout-edit-button')));
    await tester.pumpAndSettle();

    final popScopeFinder = find.ancestor(
      of: find.text('EDIT WORKOUT'),
      matching: find.byType(PopScope),
    );
    expect(tester.widget<PopScope>(popScopeFinder).canPop, isTrue);

    await tester.tap(find.text('SAVE CHANGES'));
    await tester.pump();

    expect(find.text('SAVING…'), findsOneWidget);
    expect(tester.widget<PopScope>(popScopeFinder).canPop, isFalse);

    // Attempt back-route dismissal while saving is in flight.
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('EDIT WORKOUT'), findsOneWidget);
    expect(find.text('SAVING…'), findsOneWidget);

    saveCompleter.complete();
    await tester.pumpAndSettle();

    expect(workoutRepo.finishCalls, 1);
    expect(find.text('EDIT WORKOUT'), findsNothing);
    expect(find.byKey(const Key('progress-screen')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'offline local workout shows Sync to share and unsynced workout detail keeps Share disabled',
    (tester) async {
      final repo = CustomProgressRepository(
        (weeks) async => ProgressData(
          weeks: const [],
          muscles: const [],
          metrics: const [],
          history: [
            WorkoutHistory(DateTime(2026, 12, 5, 12), const [
              WorkoutHistorySet('push-up', 10, null),
            ]),
          ],
        ),
      );
      await pump(
        tester,
        repo,
        workoutRepoBuilder: (local) =>
            ConfigurableWorkoutRepository(local)
              ..pendingOperations = [
                QueuedWorkoutOperation(
                  sequence: 1,
                  ownerUid: 'user-1',
                  operationId: 'op-offline-1',
                  method: 'POST',
                  payload: const {'sets': []},
                  queuedAt: DateTime.utc(2026, 12, 7),
                  attemptCount: 0,
                ),
              ],
      );

      await openProgressHistory(tester);
      await tester.scrollUntilVisible(find.text('Workout saved locally'), 250);
      expect(find.text('Workout saved locally'), findsOneWidget);
      expect(
        find.byKey(const Key('progress-pending-sync-banner')),
        findsOneWidget,
      );
      expect(find.text('1 pending'), findsOneWidget);
      expect(find.text('Sync to share'), findsOneWidget);

      // Opening an unsynced workout (no server id) shows Sync to share disabled, never Share.
      await tester.scrollUntilVisible(find.text('2026-12-05'), 250);
      await tester.ensureVisible(find.text('2026-12-05'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2026-12-05'));
      await tester.pumpAndSettle();

      final syncToShare = find.byKey(const Key('workout-sync-to-share'));
      expect(syncToShare, findsOneWidget);
      expect(find.byTooltip('Sync to share'), findsOneWidget);
      expect(find.byKey(const Key('workout-share-button')), findsNothing);
      expect(tester.widget<IconButton>(syncToShare).onPressed, isNull);
      expect(tester.takeException(), isNull);
    },
  );
}
