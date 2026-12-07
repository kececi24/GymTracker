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
  @override
  Future<ProgressData> load() async => ProgressData(
    weeks: const [ProgressWeek(1, 400)],
    muscles: const [
      MuscleCount('Back', 0),
      MuscleCount('Chest', 1),
      MuscleCount('Shoulders', 0),
      MuscleCount('Arms', 0),
      MuscleCount('Core', 0),
      MuscleCount('Legs', 0),
    ],
    metrics: const [
      ExerciseMetric('Bench Press', [
        null,
        null,
        null,
        null,
        null,
        null,
        70,
        80,
      ]),
      ExerciseMetric('Deadlift', [
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        null,
      ]),
      ExerciseMetric('Squat', [null, null, null, null, null, null, null, null]),
    ],
    history: [
      WorkoutHistory(DateTime.utc(2026, 12, 5), const [
        WorkoutHistorySet('barbell-bench-press', 5, 80),
      ]),
    ],
  );
}

class FailingProgressRepository extends ProgressRepository {
  FailingProgressRepository() : super(Dio());
  @override
  Future<ProgressData> load() => Future.error(StateError('offline'));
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
    expect(find.text('MUSCLE GROUP VOLUME'), findsOneWidget);
    expect(find.text('Bench Press'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('live metrics open their detail view', (tester) async {
    await pump(tester, LoadedProgressRepository());
    await tester.scrollUntilVisible(find.text('Bench Press'), 250);
    await tester.tap(find.text('Bench Press'));
    await tester.pumpAndSettle();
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
