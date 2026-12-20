import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/dashboard/presentation/details/target_exercises_screen.dart';
import 'package:gymtracker/features/dashboard/presentation/widgets/body_map_visual.dart';
import 'package:gymtracker/features/progress/domain/progress_models.dart';
import 'package:gymtracker/features/workouts/domain/exercise_targets.dart';

void main() {
  test('map paths use independent targets and omit non-anatomical targets', () {
    final data = BodyMapData(
      hasWorkoutHistory: true,
      groups: [
        for (final target in exerciseTargetLabels.entries)
          BodyMapGroup(
            target.value,
            target.key == 'biceps' ? 8 : 0,
            target.key == 'biceps' ? 'building' : 'rest',
            targetId: target.key,
          ),
      ],
    );

    final sets = BodyMapVisual.sets(data);
    expect(sets['biceps'], 8);
    expect(sets['triceps'], 0);
    expect(BodyMapVisual.colors(data)['biceps'], BodyMapVisual.yellow);
    expect(BodyMapVisual.colors(data)['triceps'], BodyMapVisual.rest);
    expect(BodyMapVisual.targetForPath('upper-back'), 'back-wing');
    expect(BodyMapVisual.targetForPath('abs'), 'abs-core');
    expect(BodyMapVisual.targetForPath('obliques'), 'abs-core');
    for (final path in ['hair', 'hands', 'cardio', 'full-body']) {
      expect(BodyMapVisual.targetForPath(path), isNull);
      expect(sets.containsKey(path), isFalse);
    }
    expect(BodyMapVisual.pathsByTarget.length, 13);
  });

  testWidgets('target details retry, show instructions and navigate back', (
    tester,
  ) async {
    final first = Completer<List<Map<String, dynamic>>>();
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildGymTheme(Brightness.light),
        home: TargetExercisesScreen(
          target: const BodyMapGroup('Biceps', 5, 'low', targetId: 'biceps'),
          loadExercises: () {
            if (calls++ == 0) return first.future;
            return Future.value([
              {
                'name': 'Barbell Curl',
                'defaultEquipment': 'Barbell',
                'instructions': ['Raise the bar.', 'Lower it under control.'],
              },
            ]);
          },
        ),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    first.completeError(StateError('Unavailable'));
    await tester.pumpAndSettle();
    expect(find.text('Could not load exercises.'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Barbell Curl'));
    await tester.pumpAndSettle();
    expect(find.text('2'), findsOneWidget);
    expect(find.text('Lower it under control.'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Biceps'), findsOneWidget);
  });
}
