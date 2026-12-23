import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/core/widgets/muscle_map.dart';
import 'package:gymtracker/shared/training/details/target_exercises_screen.dart';
import 'package:gymtracker/features/progress/domain/progress_models.dart';
import 'package:gymtracker/features/workouts/presentation/screens/exercise_details_screen.dart';

void main() {
  testWidgets('region screen retries exercises and opens an exercise', (
    tester,
  ) async {
    var attempts = 0;
    Future<List<Map<String, dynamic>>> loadExercises() async {
      attempts++;
      if (attempts == 1) throw StateError('offline');
      return [
        {
          'id': 'barbell-bench-press',
          'name': 'Bench Press',
          'defaultEquipment': 'Barbell',
          'instructions': ['Press the bar upward.'],
        },
      ];
    }

    await tester.pumpWidget(
      MaterialApp(
        theme: buildGymTheme(Brightness.dark),
        home: TargetExercisesScreen(
          target: const BodyMapGroup('Chest', 3, 'low', targetId: 'chest'),
          loadExercises: loadExercises,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('target-region-summary')), findsOneWidget);
    final chestMap = tester.widget<MuscleMap>(
      find.byKey(const Key('target-region-body-preview')),
    );
    expect(chestMap.side, BodySide.front);
    expect(chestMap.colorsBySlug?['chest'], const Color(0xFFE5373A));
    expect(
      tester.getTopLeft(find.byKey(const Key('target-region-body-preview'))).dy,
      lessThan(tester.getTopLeft(find.text('Chest')).dy),
    );
    expect(find.text('3 sets this week'), findsOneWidget);
    expect(find.text('Could not load exercises.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('target-exercises-retry')));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(
      find.byKey(const Key('target-exercise-barbell-bench-press')),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const Key('target-exercise-barbell-bench-press')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ExerciseDetailsScreen), findsOneWidget);
    expect(find.text('Bench Press'), findsWidgets);
    expect(find.byKey(const Key('exercise-illustrations')), findsOneWidget);
    expect(
      tester
          .widgetList<Image>(find.byType(Image))
          .map((image) => image.semanticLabel),
      containsAll([
        'Bench Press demonstration, pose 1 of 2',
        'Bench Press demonstration, pose 2 of 2',
      ]),
    );
  });

  testWidgets('empty region screen fits 320px width at 200% text size', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildGymTheme(Brightness.light),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: TargetExercisesScreen(
              target: const BodyMapGroup(
                'Erector Spinae',
                12,
                'strong',
                targetId: 'erector-spinae',
              ),
              loadExercises: () async => [],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final backMap = tester.widget<MuscleMap>(
      find.byKey(const Key('target-region-body-preview')),
    );
    expect(backMap.side, BodySide.back);
    expect(backMap.colorsBySlug?['lower-back'], const Color(0xFFE5373A));
    expect(find.text('No reviewed exercises for this target.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
