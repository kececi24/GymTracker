import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/storage/local_workout_repository.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/core/widgets/gym_mode_switch.dart';
import 'package:gymtracker/features/auth/auth_providers.dart';
import 'package:gymtracker/features/profile/data/goals_preferences_repository.dart';
import 'package:gymtracker/features/profile/data/profile_repository.dart';
import 'package:gymtracker/features/profile/presentation/screens/profile_screen.dart';
import 'package:gymtracker/features/progress/data/progress_repository.dart';
import 'package:gymtracker/features/progress/domain/progress_models.dart';
import 'package:gymtracker/features/progress/presentation/exercise_record_selection.dart';
import 'package:gymtracker/features/progress/presentation/metrics/progress_charts.dart';
import 'package:gymtracker/features/progress/presentation/progress_screen.dart';
import 'package:gymtracker/features/workouts/data/workout_repository.dart';

import 'support/progress_studio_navigation.dart';
import 'support/test_harness.dart';

const _catalogue = <Map<String, dynamic>>[
  {
    'id': 'barbell-bench-press',
    'name': 'Barbell Bench Press',
    'primaryMuscleGroup': 'Chest',
    'category': 'Resistance',
    'defaultEquipment': 'Barbell',
    'difficulty': 'Intermediate',
  },
  {
    'id': 'cable-fly',
    'name': 'Cable Fly',
    'primaryMuscleGroup': 'Chest',
    'category': 'Resistance',
    'defaultEquipment': 'Cable',
    'difficulty': 'Beginner',
  },
  {
    'id': 'deadlift',
    'name': 'Deadlift',
    'primaryMuscleGroup': 'Back',
    'category': 'Resistance',
    'defaultEquipment': 'Barbell',
    'difficulty': 'Advanced',
  },
  {
    'id': 'dumbbell-curl',
    'name': 'Dumbbell Curl',
    'primaryMuscleGroup': 'Arms',
    'category': 'Resistance',
    'defaultEquipment': 'Dumbbell',
    'difficulty': 'Beginner',
  },
  {
    'id': 'lat-pulldown',
    'name': 'Lat Pulldown',
    'primaryMuscleGroup': 'Back',
    'category': 'Resistance',
    'defaultEquipment': 'Cable',
    'difficulty': 'Beginner',
  },
  {
    'id': 'overhead-press',
    'name': 'Overhead Press',
    'primaryMuscleGroup': 'Shoulders',
    'category': 'Resistance',
    'defaultEquipment': 'Barbell',
    'difficulty': 'Intermediate',
  },
  {
    'id': 'plank',
    'name': 'Plank',
    'primaryMuscleGroup': 'Core',
    'category': 'Bodyweight',
    'defaultEquipment': 'Bodyweight',
    'difficulty': 'Beginner',
  },
  {
    'id': 'zero-set-lunge',
    'name': 'Zero Set Lunge',
    'primaryMuscleGroup': 'Legs',
    'category': 'Resistance',
    'defaultEquipment': 'Dumbbell',
    'difficulty': 'Beginner',
  },
];

class _CatalogueWorkoutRepository extends FakeWorkoutRepository {
  _CatalogueWorkoutRepository(super.local);

  @override
  Future<List<Map<String, dynamic>>> exercises() async {
    if (failCatalogue) throw StateError('catalogue unavailable');
    return _catalogue;
  }

  bool failCatalogue = false;
}

ProgressData _sevenExerciseProgress() => ProgressData(
  weeks: [
    ProgressWeek(
      3,
      2400,
      startDate: DateTime(2026, 12, 7),
      bodyweightRepetitions: 40,
      weightedRepetitions: 60,
    ),
    ProgressWeek(
      3,
      2800,
      startDate: DateTime(2026, 12, 14),
      bodyweightRepetitions: 50,
      weightedRepetitions: 70,
    ),
  ],
  muscles: const [MuscleCount('Chest', 6)],
  metrics: const [
    ExerciseMetric(
      'Plank',
      [null, null],
      exerciseId: 'plank',
      weeklyBestRepetitions: [15, 20],
      bestRepetitions: 20,
    ),
    ExerciseMetric(
      'Overhead Press',
      [45, 50],
      exerciseId: 'overhead-press',
      weeklyBestRepetitions: [8, 8],
      bestLoadKg: 50,
      bestRepetitions: 8,
    ),
    ExerciseMetric(
      'Barbell Bench Press',
      [70, 80],
      exerciseId: 'barbell-bench-press',
      weeklyBestRepetitions: [10, 12],
      bestLoadKg: 80,
      bestRepetitions: 12,
    ),
    ExerciseMetric(
      'Deadlift',
      [110, 120],
      exerciseId: 'deadlift',
      weeklyBestRepetitions: [5, 5],
      bestLoadKg: 120,
      bestRepetitions: 5,
    ),
    ExerciseMetric(
      'Cable Fly',
      [15, 20],
      exerciseId: 'cable-fly',
      weeklyBestRepetitions: [12, 12],
      bestLoadKg: 20,
      bestRepetitions: 12,
    ),
    ExerciseMetric(
      'Dumbbell Curl',
      [12, 14],
      exerciseId: 'dumbbell-curl',
      weeklyBestRepetitions: [10, 12],
      bestLoadKg: 14,
      bestRepetitions: 12,
    ),
    ExerciseMetric(
      'Lat Pulldown',
      [50, 55],
      exerciseId: 'lat-pulldown',
      weeklyBestRepetitions: [10, 10],
      bestLoadKg: 55,
      bestRepetitions: 10,
    ),
  ],
  history: [
    WorkoutHistory(DateTime.utc(2026, 12, 14, 10), const [
      WorkoutHistorySet('plank', 20, null),
      WorkoutHistorySet('overhead-press', 8, 50),
      WorkoutHistorySet('barbell-bench-press', 12, 80),
      WorkoutHistorySet('deadlift', 5, 120),
      WorkoutHistorySet('cable-fly', 12, 20),
      WorkoutHistorySet('dumbbell-curl', 12, 14),
      WorkoutHistorySet('lat-pulldown', 10, 55),
    ], id: 'w-1'),
  ],
);

void main() {
  test('resolveProgressExerciseRecords defaults to alphabetical top 5, supports 0-set exercises, and skips orphans', () {
    final metrics = _sevenExerciseProgress().metrics;

    final defaultTop5 = resolveProgressExerciseRecords(
      metrics: metrics,
      selectedIds: const [],
      catalogue: _catalogue,
      periodWeeks: 8,
    );
    expect(defaultTop5.map((m) => m.label).toList(), [
      'Barbell Bench Press',
      'Cable Fly',
      'Deadlift',
      'Dumbbell Curl',
      'Lat Pulldown',
    ]);

    final customWithZeroAndOrphan = resolveProgressExerciseRecords(
      metrics: metrics,
      selectedIds: const ['zero-set-lunge', 'deleted-orphan-id', 'plank'],
      catalogue: _catalogue,
      periodWeeks: 8,
    );
    expect(customWithZeroAndOrphan.map((m) => m.exerciseId).toList(), [
      'zero-set-lunge',
      'plank',
    ]);
    expect(customWithZeroAndOrphan.first.weeklyBestKg, List.filled(8, null));
    expect(
      customWithZeroAndOrphan.first.weeklyBestRepetitions,
      List.filled(8, null),
    );
  });

  test('resolveProfilePersonalRecordIds defaults to alphabetical top 5 and skips orphans', () {
    final exerciseNames = {
      for (final item in _catalogue)
        item['id'] as String: item['name'] as String,
    };
    final recordedIds = [
      'plank',
      'overhead-press',
      'barbell-bench-press',
      'deadlift',
      'cable-fly',
      'dumbbell-curl',
      'lat-pulldown',
    ];

    expect(
      resolveProfilePersonalRecordIds(
        recordedExerciseIds: recordedIds,
        selectedIds: const [],
        exerciseNames: exerciseNames,
        metricsByExercise: const {},
      ),
      [
        'barbell-bench-press',
        'cable-fly',
        'deadlift',
        'dumbbell-curl',
        'lat-pulldown',
      ],
    );

    expect(
      resolveProfilePersonalRecordIds(
        recordedExerciseIds: recordedIds,
        selectedIds: const [
          'zero-set-lunge',
          'deleted-orphan-id',
          'overhead-press',
        ],
        exerciseNames: exerciseNames,
        metricsByExercise: const {},
      ),
      ['zero-set-lunge', 'overhead-press'],
    );
  });

  testWidgets(
    'Progress Exercise Records 3-dot picker enforces max 5, turns selected red, renders zero-constant graph, and keeps Profile selection separate',
    (tester) async {
      final prefsRepo = FakeHarnessGoalsPreferencesRepository();
      final authRepo = FakeAuthRepository();
      await authRepo.signInWithEmail(
        email: 'athlete@example.com',
        password: 'Password123!',
      );
      final progressRepo = FakeProgressRepository(
        progress: _sevenExerciseProgress(),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            inMemoryWorkoutDatabaseOverride(),
            authRepositoryProvider.overrideWithValue(authRepo),
            progressRepositoryProvider.overrideWithValue(progressRepo),
            profileRepositoryProvider.overrideWithValue(
              FakeProfileRepository(),
            ),
            goalsPreferencesRepositoryProvider.overrideWithValue(prefsRepo),
            workoutRepositoryProvider.overrideWith(
              (ref) => _CatalogueWorkoutRepository(
                ref.watch(localWorkoutRepositoryProvider),
              ),
            ),
          ],
          child: MaterialApp(
            theme: buildGymTheme(Brightness.dark),
            home: const Scaffold(body: ProgressScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await openProgressHistory(tester);
      // Scroll to Exercise Records header and verify horizontal 3-dot button in red box.
      final selectButton = find.byKey(
        const Key('progress-exercise-records-select'),
      );
      await tester.scrollUntilVisible(
        selectButton,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(selectButton, findsOneWidget);
      expect(
        find.descendant(
          of: selectButton,
          matching: find.byIcon(Icons.more_horiz_rounded),
        ),
        findsOneWidget,
      );
      final buttonSize = tester.getSize(selectButton);
      expect(buttonSize.width, greaterThanOrEqualTo(48));
      expect(buttonSize.height, greaterThanOrEqualTo(48));

      // Default shows alphabetical top 5 (Overhead Press & Plank are 6th & 7th).
      expect(find.text('Barbell Bench Press'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Lat Pulldown'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Lat Pulldown'), findsOneWidget);
      expect(find.text('Overhead Press'), findsNothing);
      expect(find.text('Plank'), findsNothing);

      // Scroll back to the 3-dot button and open multi-select exercise picker.
      await tester.scrollUntilVisible(
        selectButton,
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(selectButton);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('exercise-multi-picker')), findsOneWidget);
      expect(find.text('0 / 5 selected'), findsOneWidget);

      // Select 5 exercises and verify red highlight on selected tile.
      final pickerScroll = find
          .descendant(
            of: find.byKey(const Key('exercise-picker-list')),
            matching: find.byType(Scrollable),
          )
          .first;
      final fiveToSelect = [
        'barbell-bench-press',
        'cable-fly',
        'deadlift',
        'dumbbell-curl',
        'lat-pulldown',
      ];
      for (final id in fiveToSelect) {
        final tile = find.byKey(ValueKey('exercise-option-$id'));
        await tester.scrollUntilVisible(tile, 200, scrollable: pickerScroll);
        await tester.tap(tile);
        await tester.pumpAndSettle();
      }
      expect(find.text('5 / 5 selected'), findsOneWidget);

      // Verify selected tile uses the red selection fill.
      final selectedMaterial = tester.widget<Material>(
        find
            .descendant(
              of: find.byKey(const ValueKey('exercise-option-lat-pulldown')),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(
        selectedMaterial.color,
        GymModeSwitch.selectedFill(
          tester.element(find.byKey(const Key('exercise-multi-picker'))),
        ),
      );

      // Trying to select a 6th shows limit notice and keeps count at 5.
      final sixthTile = find.byKey(const ValueKey('exercise-option-plank'));
      await tester.scrollUntilVisible(sixthTile, 200, scrollable: pickerScroll);
      await tester.tap(sixthTile);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('exercise-picker-limit-notice')),
        findsOneWidget,
      );
      expect(find.text('5 / 5 selected'), findsOneWidget);

      // Clear and select Zero Set Lunge (0 workouts) + Overhead Press.
      await tester.tap(find.byKey(const Key('exercise-picker-clear')));
      await tester.pumpAndSettle();
      expect(find.text('0 / 5 selected'), findsOneWidget);

      final zeroSetTile = find.byKey(
        const ValueKey('exercise-option-zero-set-lunge'),
      );
      await tester.scrollUntilVisible(
        zeroSetTile,
        200,
        scrollable: pickerScroll,
      );
      await tester.tap(zeroSetTile);
      await tester.pumpAndSettle();

      final ohpTile = find.byKey(
        const ValueKey('exercise-option-overhead-press'),
      );
      await tester.scrollUntilVisible(ohpTile, -200, scrollable: pickerScroll);
      await tester.tap(ohpTile);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('exercise-picker-save')));
      await tester.pumpAndSettle();

      // Saved to backend preferences (progress only; profile remains empty/separate).
      expect(prefsRepo.preferences.progressExerciseRecordIds, [
        'zero-set-lunge',
        'overhead-press',
      ]);
      expect(prefsRepo.preferences.profilePersonalRecordIds, isEmpty);

      // Zero Set Lunge renders with empty zero-constant MiniChartPainter graph!
      expect(find.text('Zero Set Lunge'), findsOneWidget);
      expect(find.text('Overhead Press'), findsOneWidget);
      expect(find.text('Barbell Bench Press'), findsNothing);

      final zeroPreview = find.byKey(
        const ValueKey('progress-exercise-preview-zero-set-lunge'),
      );
      expect(zeroPreview, findsOneWidget);
      final miniPainter =
          tester.widget<CustomPaint>(zeroPreview).painter as MiniChartPainter;
      expect(miniPainter.showEmptyZeroBaseline, isTrue);

      // Tapping the 0-set preview opens the detail sheet with a zero-constant DetailChartPainter.
      await tester.scrollUntilVisible(
        zeroPreview,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(zeroPreview);
      await tester.pumpAndSettle();
      final detailChart = find.byKey(
        const Key('progress-exercise-record-chart'),
      );
      expect(detailChart, findsOneWidget);
      final detailPainter =
          tester.widget<CustomPaint>(detailChart).painter as DetailChartPainter;
      expect(detailPainter.showEmptyZeroBaseline, isTrue);
    },
  );

  testWidgets(
    'Profile Personal Records has independent 3-dot picker separate from Progress selection',
    (tester) async {
      final prefsRepo = FakeHarnessGoalsPreferencesRepository();
      prefsRepo.preferences = prefsRepo.preferences.copyWith(
        progressExerciseRecordIds: const ['barbell-bench-press'],
        profilePersonalRecordIds: const ['retired-id'],
      );
      late _CatalogueWorkoutRepository workoutRepo;
      final authRepo = FakeAuthRepository();
      await authRepo.signInWithEmail(
        email: 'athlete@example.com',
        password: 'Password123!',
      );
      final progressRepo = FakeProgressRepository(
        progress: _sevenExerciseProgress(),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            inMemoryWorkoutDatabaseOverride(),
            authRepositoryProvider.overrideWithValue(authRepo),
            progressRepositoryProvider.overrideWithValue(progressRepo),
            profileRepositoryProvider.overrideWithValue(
              FakeProfileRepository(),
            ),
            goalsPreferencesRepositoryProvider.overrideWithValue(prefsRepo),
            workoutRepositoryProvider.overrideWith(
              (ref) => workoutRepo = _CatalogueWorkoutRepository(
                ref.watch(localWorkoutRepositoryProvider),
              ),
            ),
          ],
          child: MaterialApp(
            theme: buildGymTheme(Brightness.dark),
            home: ProfileScreen(
              themeMode: ThemeMode.dark,
              onThemeChanged: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final profileSelect = find.byKey(
        const Key('profile-personal-records-select'),
      );
      await tester.scrollUntilVisible(
        profileSelect,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(profileSelect, findsOneWidget);
      final buttonSize = tester.getSize(profileSelect);
      expect(buttonSize.width, greaterThanOrEqualTo(48));
      expect(buttonSize.height, greaterThanOrEqualTo(48));

      // A failed catalogue fetch must not erase even an unresolvable saved ID.
      workoutRepo.failCatalogue = true;
      await tester.tap(profileSelect);
      await tester.pumpAndSettle();
      expect(
        find.text('Could not load the exercise catalogue. Try again.'),
        findsOneWidget,
      );
      expect(prefsRepo.preferences.profilePersonalRecordIds, ['retired-id']);
      expect(prefsRepo.updates, isEmpty);
      workoutRepo.failCatalogue = false;
      // After a successful fetch, the missing ID no longer uses one of five slots.
      await tester.tap(profileSelect);
      await tester.pumpAndSettle();
      expect(find.text('0 / 5 selected'), findsOneWidget);

      final pickerScroll = find
          .descendant(
            of: find.byKey(const Key('exercise-picker-list')),
            matching: find.byType(Scrollable),
          )
          .first;
      final plankTile = find.byKey(const ValueKey('exercise-option-plank'));
      await tester.scrollUntilVisible(plankTile, 200, scrollable: pickerScroll);
      await tester.tap(plankTile);
      await tester.pumpAndSettle();

      final zeroTile = find.byKey(
        const ValueKey('exercise-option-zero-set-lunge'),
      );
      await tester.scrollUntilVisible(zeroTile, 200, scrollable: pickerScroll);
      await tester.tap(zeroTile);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('exercise-picker-save')));
      await tester.pumpAndSettle();

      // Profile selection persisted separately; Progress selection untouched!
      expect(prefsRepo.preferences.profilePersonalRecordIds, [
        'plank',
        'zero-set-lunge',
      ]);
      expect(prefsRepo.preferences.progressExerciseRecordIds, [
        'barbell-bench-press',
      ]);
      expect(find.text('Plank'), findsOneWidget);
      expect(find.text('Zero Set Lunge'), findsOneWidget);
      expect(find.text('No workouts yet'), findsOneWidget);
    },
  );
}
