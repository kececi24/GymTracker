import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/storage/local_workout_repository.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/profile/presentation/unit_preference.dart';
import 'package:gymtracker/features/workouts/data/workout_repository.dart';
import 'package:gymtracker/features/workouts/domain/live_workout.dart';
import 'package:gymtracker/features/workouts/presentation/controllers/workout_providers.dart';
import 'package:gymtracker/features/workouts/presentation/screens/manual_workout_screen.dart';
import 'package:gymtracker/features/workouts/presentation/screens/workout_screen.dart';

import 'support/test_harness.dart';

const List<Map<String, dynamic>> _catalogue = [
  {
    'id': 'barbell-bench-press',
    'name': 'Bench Press',
    'primaryMuscleGroup': 'Chest',
  },
];

class _RecordingSessionRepository implements WorkoutSessionRepository {
  final saves = <(WorkoutDraft, DateTime)>[];
  int failures = 0;

  @override
  Future<void> finish({
    required WorkoutDraft draft,
    required DateTime performedAt,
  }) async {
    if (failures > 0) {
      failures--;
      throw StateError('Local storage unavailable');
    }
    saves.add((draft, performedAt));
  }

  @override
  Future<WorkoutDraft?> latestDraft() async => null;

  @override
  Future<void> saveDraft(WorkoutDraft draft) async {}

  @override
  Future<void> deleteDraft(String id) async {}

  @override
  Future<bool> hasPendingWrites() async => false;

  @override
  Future<void> sync() async {}
}

class _QueueingWorkoutRepository extends FakeWorkoutRepository {
  _QueueingWorkoutRepository(super.local);

  final List<Map<String, Object?>> finished = [];

  @override
  Future<void> finish({
    required String draftId,
    required Map<String, Object?> body,
    String? workoutId,
  }) async {
    finished.add(body);
  }

  @override
  Future<List<Map<String, dynamic>>> workouts() async => [
    for (final (index, body) in finished.indexed)
      {'id': 'workout-$index', ...body},
  ];
}

void main() {
  final now = DateTime(2026, 12, 20, 15, 30);

  Future<(_RecordingSessionRepository, Future<bool?>)> openScreen(
    WidgetTester tester,
  ) async {
    final repository = _RecordingSessionRepository();
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          workoutSessionRepositoryProvider.overrideWithValue(repository),
          useImperialUnitsProvider.overrideWithValue(false),
        ],
        child: MaterialApp(
          navigatorKey: navigator,
          theme: buildGymTheme(Brightness.dark),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
            child: child!,
          ),
          home: const Scaffold(),
        ),
      ),
    );
    final screen = ManualWorkoutScreen(catalogue: _catalogue, now: () => now);
    final result = navigator.currentState!.push<bool>(
      MaterialPageRoute<bool>(builder: (_) => screen),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('manual-workout-screen')), findsOneWidget);
    return (repository, result);
  }

  Future<void> addBenchPress(WidgetTester tester) async {
    await tester.tap(find.text('ADD EXERCISE'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bench Press').last);
    await tester.pumpAndSettle();
  }

  Future<void> pickDay(WidgetTester tester, String day) async {
    await tester.tap(find.byKey(const Key('manual-workout-date')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(day));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
  }

  Future<void> pickTime(WidgetTester tester, String hour, String minute) async {
    await tester.tap(find.byKey(const Key('manual-workout-time')));
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), hour);
    await tester.enterText(fields.at(1), minute);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('manual-workout-save')));
    await tester.pumpAndSettle();
  }

  String? errorText(WidgetTester tester) {
    final error = find.byKey(const Key('manual-workout-error'));
    return error.evaluate().isEmpty ? null : tester.widget<Text>(error).data;
  }

  testWidgets('saves a past workout with edited sets at its entered time', (
    tester,
  ) async {
    final (repository, result) = await openScreen(tester);
    expect(find.text('2026-12-20'), findsOneWidget);
    expect(find.text('15:30'), findsOneWidget);

    await pickDay(tester, '12');
    expect(find.text('2026-12-12'), findsOneWidget);
    await addBenchPress(tester);

    await tester.tap(find.byKey(const Key('manual-barbell-bench-press-0')));
    await tester.pumpAndSettle();
    final setFields = find.byType(TextField);
    await tester.enterText(setFields.at(0), '62.5');
    await tester.enterText(setFields.at(1), '12');
    await tester.tap(find.text('DONE'));
    await tester.pumpAndSettle();

    await save(tester);

    expect(await result, isTrue);
    final (draft, performedAt) = repository.saves.single;
    expect(performedAt, DateTime(2026, 12, 12, 15, 30));
    expect(draft.id, startsWith('manual-'));
    expect(draft.versionId, isNull);
    expect(draft.scheduledSessionId, isNull);
    final sets = draft.exercises.single.sets;
    expect(draft.exercises.single.id, 'barbell-bench-press');
    expect(sets, hasLength(3));
    expect(sets.every((set) => set.completed), isTrue);
    expect(sets.first.weight, 62.5);
    expect(sets.first.reps, 12);
  });

  testWidgets('rejects an empty workout and a future time', (tester) async {
    final (repository, result) = await openScreen(tester);

    await save(tester);
    expect(errorText(tester), 'Add at least one exercise.');

    await addBenchPress(tester);
    await pickTime(tester, '17', '45');
    expect(find.text('17:45'), findsOneWidget);
    await save(tester);
    expect(errorText(tester), 'Choose a time that is not in the future.');
    expect(repository.saves, isEmpty);
    expect(find.byKey(const Key('manual-workout-screen')), findsOneWidget);

    await pickDay(tester, '19');
    await save(tester);
    expect(await result, isTrue);
    expect(repository.saves.single.$2, DateTime(2026, 12, 19, 17, 45));
  });

  testWidgets('a failed save stays open for retry and discard saves nothing', (
    tester,
  ) async {
    var (repository, result) = await openScreen(tester);
    repository.failures = 1;
    await addBenchPress(tester);

    await save(tester);
    expect(errorText(tester), 'Could not save workout. Try again.');
    expect(find.byKey(const Key('manual-workout-screen')), findsOneWidget);

    await save(tester);
    expect(await result, isTrue);
    expect(repository.saves, hasLength(1));

    (repository, result) = await openScreen(tester);
    await addBenchPress(tester);
    await tester.tap(find.byKey(const Key('manual-workout-discard')));
    await tester.pumpAndSettle();
    expect(await result, isFalse);
    expect(repository.saves, isEmpty);
  });

  testWidgets('the hub queues a completed workout and history shows it', (
    tester,
  ) async {
    late _QueueingWorkoutRepository repository;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          inMemoryWorkoutDatabaseOverride(),
          workoutRepositoryProvider.overrideWith((ref) {
            return repository = _QueueingWorkoutRepository(
              ref.watch(localWorkoutRepositoryProvider),
            );
          }),
        ],
        child: MaterialApp(
          theme: buildGymTheme(Brightness.dark),
          // The Workout hub repeats a shine animation that would otherwise
          // keep pumpAndSettle from settling.
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: const Scaffold(body: WorkoutScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final logCompleted = find.byKey(const Key('workout-hub-log-completed'));
    await tester.ensureVisible(logCompleted);
    await tester.tap(logCompleted);
    await tester.pumpAndSettle();
    await addBenchPress(tester);
    final before = DateTime.now().toUtc();
    await save(tester);

    expect(find.byKey(const Key('manual-workout-screen')), findsNothing);
    expect(find.text('Workout logged.'), findsOneWidget);
    final body = repository.finished.single;
    final performedAt = DateTime.parse(body['performedAtUtc'] as String);
    expect(performedAt.isAfter(before), isFalse);
    expect(body['programVersionId'], isNull);
    final sets = (body['sets'] as List).cast<Map>();
    expect(sets, hasLength(3));
    expect(
      sets.map((set) => set['exerciseId']),
      everyElement('barbell-bench-press'),
    );

    final library = find.byKey(const Key('workout-hub-library'));
    await tester.ensureVisible(library);
    await tester.tap(library);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('workout-library-templates')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('explore-Total Strength')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bench Press'));
    await tester.pumpAndSettle();

    final day = (body['performedAtUtc'] as String).split('T').first;
    expect(find.text(day), findsWidgets);
  });
}
