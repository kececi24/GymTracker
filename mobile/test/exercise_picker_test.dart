import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/workouts/presentation/widgets/exercise_picker.dart';

void main() {
  testWidgets('combines search and filters and returns the selected exercise', (
    tester,
  ) async {
    const catalogue = [
      {
        'id': 'shrug',
        'name': 'Dumbbell Shrug',
        'primaryMuscleGroup': 'Back',
        'primaryMuscles': ['Trapezius'],
        'defaultEquipment': 'Dumbbell',
        'difficulty': 'Beginner',
      },
      {
        'id': 'row',
        'name': 'Dumbbell Row',
        'primaryMuscleGroup': 'Back',
        'primaryMuscles': ['Lats'],
        'secondaryMuscles': ['Trapezius'],
        'defaultEquipment': 'Dumbbell',
        'difficulty': 'Intermediate',
        'instructions': ['Pull the dumbbell toward your hip.'],
      },
      {
        'id': 'pull-up',
        'name': 'Pull-Up',
        'primaryMuscleGroup': 'Back',
        'defaultEquipment': 'Bodyweight',
      },
    ];
    Map<String, dynamic>? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildGymTheme(Brightness.dark),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                picked = await pickCatalogueExercise(context, catalogue);
              },
              child: const Text('Add exercise'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Add exercise'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Filter by equipment'), findsOneWidget);
    expect(find.byTooltip('Filter by difficulty'), findsOneWidget);
    await tester.tap(find.byTooltip('Filter by muscle'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(PopupMenuItem<String>, 'Trapezius'));
    await tester.pumpAndSettle();
    expect(find.text('Dumbbell Shrug'), findsOneWidget);
    expect(find.text('Dumbbell Row'), findsOneWidget);
    expect(find.text('Pull-Up'), findsNothing);

    await tester.tap(find.byTooltip('Filter by equipment'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(PopupMenuItem<String>, 'Bodyweight'));
    await tester.pumpAndSettle();
    expect(find.text('No exercises match these filters.'), findsOneWidget);

    await tester.tap(find.byTooltip('Filter by equipment'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(PopupMenuItem<String>, 'Dumbbell'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Filter by difficulty'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(PopupMenuItem<String>, 'Intermediate'),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'ROW dumbbell');
    await tester.pumpAndSettle();

    expect(find.text('Dumbbell Shrug'), findsNothing);
    await tester.tap(find.byTooltip('Exercise details'));
    await tester.pumpAndSettle();
    expect(find.text('Pull the dumbbell toward your hip.'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      'ROW dumbbell',
    );
    expect(find.text('Dumbbell Shrug'), findsNothing);

    await tester.tap(find.byTooltip('Exercise details'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Add Exercise'));
    await tester.pumpAndSettle();
    expect(picked?['id'], 'row');
  });
}
