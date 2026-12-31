import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/storage/local_workout_repository.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/shared/rive/rive_set_check_button.dart';
import 'package:gymtracker/features/workouts/presentation/widgets/workout_move_card.dart';
import 'package:gymtracker/features/workouts/data/workout_repository.dart';
import 'package:gymtracker/features/workouts/presentation/screens/workout_screen.dart';

import 'support/test_harness.dart';

class _RecordingWorkoutRepository extends FakeWorkoutRepository {
  _RecordingWorkoutRepository(super.local);

  final List<Map<String, dynamic>> savedPrograms = [];
  final List<Map<String, dynamic>> savedDrafts = [];
  final List<Map<String, dynamic>> finishedWorkouts = [];

  LocalWorkoutDraft? initialDraft;
  final List<String> deletedDrafts = [];

  @override
  Future<List<LocalWorkoutDraft>> drafts() async => [?initialDraft];

  @override
  Future<void> deleteDraft(String id) async => deletedDrafts.add(id);

  @override
  Future<void> saveDraft(
    String draftId,
    Map<String, dynamic> payload, {
    String? workoutId,
  }) async {
    savedDrafts.add(Map<String, dynamic>.from(payload));
  }

  @override
  Future<void> finish({
    required String draftId,
    required Map<String, Object?> body,
    String? workoutId,
  }) async {
    finishedWorkouts.add(Map<String, dynamic>.from(body));
  }

  @override
  Future<Map<String, dynamic>> saveProgram(
    Map<String, Object?> body, {
    String? id,
  }) async {
    savedPrograms.add(Map<String, dynamic>.from(body));
    return {'id': id ?? 'prog-1', ...body};
  }
}

void main() {
  Future<void> pumpThroughExitAnimation(WidgetTester tester) async {
    // Step frame-by-frame across the modal/dialog reverse transition so any
    // premature TextEditingController disposal triggers EditableText /
    // InheritedElement._dependents assertions during exit frames.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull);
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  testWidgets('restores a draft timer and lets the user keep or replace it', (
    tester,
  ) async {
    late _RecordingWorkoutRepository repo;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          inMemoryWorkoutDatabaseOverride(),
          workoutRepositoryProvider.overrideWith((ref) {
            repo =
                _RecordingWorkoutRepository(
                    ref.watch(localWorkoutRepositoryProvider),
                  )
                  ..initialDraft = LocalWorkoutDraft(
                    draftId: 'existing-draft',
                    ownerUid: 'test-user',
                    createdAt: DateTime.utc(2000),
                    updatedAt: DateTime.utc(2000),
                    payload: {
                      'name': 'Existing workout',
                      'elapsedSeconds': 19,
                      'runStartedAt': '2000-01-01T00:00:00.000Z',
                      'exercises': [
                        {
                          'id': 'barbell-bench-press',
                          'name': 'Bench Press',
                          'muscles': 'Chest',
                          'sets': [
                            {'weight': 40, 'reps': 10, 'completed': false},
                          ],
                        },
                      ],
                    },
                  );
            return repo;
          }),
        ],
        child: MaterialApp(
          theme: buildGymTheme(Brightness.dark),
          home: const Scaffold(body: WorkoutScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Existing workout'), findsOneWidget);
    expect(find.text('24:00:19'), findsOneWidget);
    expect(find.text('PAUSED'), findsOneWidget);

    await tester.tap(find.byKey(const Key('workout-library-launcher')));
    await tester.pumpAndSettle();
    expect(find.text('No programs yet'), findsOneWidget);
    await tester.tap(find.byKey(const Key('workout-library-templates')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('explore-Total Strength')));
    await tester.pumpAndSettle();
    expect(find.text('Strength session'), findsOneWidget);

    await tester.tap(find.text('Start Workout'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep draft'));
    await tester.pumpAndSettle();
    expect(repo.deletedDrafts, isEmpty);
    expect(find.text('Start Workout'), findsOneWidget);

    await tester.tap(find.text('Start Workout'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Replace'));
    await tester.pumpAndSettle();

    expect(repo.deletedDrafts, ['existing-draft']);
    expect(find.text('Total Strength'), findsOneWidget);
    expect(find.text('00:00:00'), findsOneWidget);
    expect(repo.savedDrafts.last['name'], 'Total Strength');
  });

  testWidgets(
    'showWorkoutSetEditor closes cleanly during exit animation without controller disposal or _dependents assertion',
    (tester) async {
      WorkoutSetEditResult? result;

      await tester.pumpWidget(
        MaterialApp(
          theme: buildGymTheme(Brightness.dark),
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () async {
                    result = await showWorkoutSetEditor(
                      context,
                      exerciseName: 'Bench Press',
                      setNumber: 1,
                      initial: const WorkoutSetView(reps: 10, loadKg: 60),
                    );
                  },
                  child: const Text('OPEN EDITOR'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OPEN EDITOR'));
      await tester.pumpAndSettle();

      final fields = find.byType(TextField);
      expect(fields, findsNWidgets(2));
      await tester.enterText(fields.at(0), '62.5');
      await tester.enterText(fields.at(1), '12');
      await tester.pump();

      // Clicking MARK SET COMPLETE immediately validates, marks complete, and closes cleanly.
      expect(find.text('MARK SET COMPLETE'), findsOneWidget);
      await tester.tap(find.byKey(const Key('set-editor-complete-toggle')));
      await pumpThroughExitAnimation(tester);

      expect(result, isNotNull);
      expect(result!.loadKg, 62.5);
      expect(result!.reps, 12);
      expect(result!.completed, isTrue);
    },
  );

  testWidgets(
    'showWorkoutSetEditor rejects NaN, >2 decimals, and hex reps without crashing or popping',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildGymTheme(Brightness.dark),
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => showWorkoutSetEditor(
                    context,
                    exerciseName: 'Bench Press',
                    setNumber: 1,
                    initial: const WorkoutSetView(reps: 10, loadKg: 60),
                  ),
                  child: const Text('OPEN EDITOR'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OPEN EDITOR'));
      await tester.pumpAndSettle();

      final fields = find.byType(TextField);

      for (final (load, reps, error) in const [
        ('NaN', '10', 'Enter a valid load from 0 to 1000 kg.'),
        ('62.125', '10', 'Use up to 2 decimal places (0–1000 kg).'),
        ('60', '0x10', 'Enter a whole number from 1 to 500.'),
      ]) {
        await tester.enterText(fields.at(0), load);
        await tester.enterText(fields.at(1), reps);
        await tester.tap(find.text('DONE'));
        await tester.pump();

        expect(find.text(error), findsOneWidget);
      }

      await tester.tap(find.byTooltip('Close set editor'));
      await pumpThroughExitAnimation(tester);
    },
  );

  testWidgets(
    'WorkoutScreen set editor, rename dialog, and program editor dispose controllers cleanly across exit animations',
    (tester) async {
      tester.platformDispatcher.localeTestValue = const Locale('tr', 'TR');
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);
      tester.view.physicalSize = const Size(430, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      late _RecordingWorkoutRepository repo;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            inMemoryWorkoutDatabaseOverride(),
            workoutRepositoryProvider.overrideWith((ref) {
              repo = _RecordingWorkoutRepository(
                ref.watch(localWorkoutRepositoryProvider),
              );
              return repo;
            }),
          ],
          child: MaterialApp(
            theme: buildGymTheme(Brightness.dark),
            home: const Scaffold(body: WorkoutScreen()),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const Key('workout-hub-log')));
      await tester.pumpAndSettle();

      // 1. Add an exercise and edit set 1 (kept uncompleted on DONE).
      await tester.tap(find.text('ADD EXERCISE'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bench Press'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('set-0-0')));
      await tester.pumpAndSettle();
      final setFields = find.byType(TextField);
      await tester.enterText(setFields.at(0), '80');
      await tester.enterText(setFields.at(1), '8');
      await tester.tap(find.text('DONE'));
      await pumpThroughExitAnimation(tester);

      // 1b. Clicking + SET opens the editor pre-filled with previous set (80 kg, 8 reps).
      await tester.ensureVisible(find.byKey(const Key('set-0-add')));
      await tester.tap(find.byKey(const Key('set-0-add')));
      await tester.pumpAndSettle();
      final addedFields = find.byType(TextField);
      expect(
        tester.widget<TextField>(addedFields.at(0)).controller!.text,
        '80',
      );
      expect(tester.widget<TextField>(addedFields.at(1)).controller!.text, '8');
      await tester.tap(find.text('DONE'));
      await pumpThroughExitAnimation(tester);

      // Both rows remain independently editable and reflect the actual draft;
      // the first incomplete set is highlighted even before it is checked.
      RiveSetCheckButton checkbox(int i) =>
          tester.widget<RiveSetCheckButton>(find.byKey(Key('set-0-$i-check')));
      expect(checkbox(0).completed, isFalse);
      expect(checkbox(1).completed, isFalse);
      expect(find.text('Set 1 · Active'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('set-0-0')));
      await tester.tap(find.byKey(const Key('set-0-0')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('set-editor-complete-toggle')));
      await pumpThroughExitAnimation(tester);

      expect(checkbox(0).completed, isTrue);
      expect(checkbox(1).completed, isFalse);
      expect(find.text('Set 2 · Active'), findsOneWidget);
      // Finishing workout sends the completed set to backend.
      await tester.ensureVisible(find.byKey(const Key('finish-workout')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('finish-workout')));
      await tester.pumpAndSettle();
      expect(repo.finishedWorkouts, hasLength(1));
      final sentSets = repo.finishedWorkouts.first['sets'] as List;
      expect(sentSets, hasLength(1));
      expect((sentSets.first as Map)['loadKg'], 80.0);
      expect((sentSets.first as Map)['repetitions'], 8);

      expect(find.text('1/2 sets · 640 kg·reps'), findsOneWidget);
      await tester.tap(find.byKey(const Key('dismiss-workout-summary')));
      await tester.pumpAndSettle();

      // 2. Rename workout dialog closes cleanly while focused.
      await tester.ensureVisible(find.byTooltip('Rename workout'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Rename workout'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Push Day');
      await tester.tap(find.text('Save'));
      await pumpThroughExitAnimation(tester);
      expect(find.text('Push Day'), findsOneWidget);

      // 3. The program editor closes cleanly while focused.
      await tester.tap(find.byKey(const Key('workout-library-launcher')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('workout-library-create')));
      await tester.pumpAndSettle();

      final programFields = find.byType(TextField);
      await tester.enterText(programFields.at(0), 'Upper Strength');
      await tester.enterText(programFields.at(1), 'Heavy presses');
      await tester.tap(find.text('ADD EXERCISE'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bench Press').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('SAVE PROGRAM'));
      await pumpThroughExitAnimation(tester);

      expect(repo.savedPrograms, hasLength(1));
      expect(repo.savedPrograms.first['name'], 'Upper Strength');
    },
  );

  // WBS-11.9: the reported '_dependents.isEmpty' crash happened on Android
  // while the soft keyboard was still visible, a condition the exit-animation
  // tests above do not model. Simulate the keyboard insets at dismissal time.
  testWidgets(
    'showWorkoutSetEditor closes cleanly while the soft keyboard is visible',
    (tester) async {
      addTearDown(tester.view.resetViewInsets);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildGymTheme(Brightness.dark),
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => showWorkoutSetEditor(
                    context,
                    exerciseName: 'Bench Press',
                    setNumber: 1,
                    initial: const WorkoutSetView(reps: 10, loadKg: 60),
                  ),
                  child: const Text('OPEN EDITOR'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OPEN EDITOR'));
      await tester.pumpAndSettle();

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), '82.5');
      await tester.enterText(fields.at(1), '6');
      await tester.pump();

      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await tester.pump();

      await tester.tap(find.text('DONE'));
      await pumpThroughExitAnimation(tester);
    },
  );

  testWidgets(
    'rename dialog and program editor close cleanly while the soft keyboard is visible',
    (tester) async {
      tester.view.physicalSize = const Size(430, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            inMemoryWorkoutDatabaseOverride(),
            workoutRepositoryProvider.overrideWith(
              (ref) => _RecordingWorkoutRepository(
                ref.watch(localWorkoutRepositoryProvider),
              ),
            ),
          ],
          child: MaterialApp(
            theme: buildGymTheme(Brightness.dark),
            home: const Scaffold(body: WorkoutScreen()),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const Key('workout-hub-log')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('ADD EXERCISE'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bench Press'));
      await tester.pumpAndSettle();

      // Rename dialog: keyboard visible when Save is pressed.
      await tester.ensureVisible(find.byTooltip('Rename workout'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Rename workout'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Push Day');
      await tester.pump();

      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await tester.pump();

      await tester.tap(find.text('Save'));
      await pumpThroughExitAnimation(tester);
      expect(find.text('Push Day'), findsOneWidget);

      tester.view.resetViewInsets();
      await tester.pump();

      // Program editor: keyboard visible when navigating back.
      await tester.tap(find.byKey(const Key('workout-library-launcher')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('workout-library-create')));
      await tester.pumpAndSettle();

      final programFields = find.byType(TextField);
      await tester.enterText(programFields.at(0), 'Upper Strength');
      await tester.enterText(programFields.at(1), 'Heavy presses');
      await tester.pump();

      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await tester.pump();

      await tester.tap(find.byKey(const Key('program-editor-back')));
      await pumpThroughExitAnimation(tester);
      expect(find.byKey(const Key('program-editor-screen')), findsNothing);
    },
  );
}
