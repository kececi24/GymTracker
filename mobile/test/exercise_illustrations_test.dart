import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/workouts/domain/exercise_illustrations.dart';
import 'package:gymtracker/features/workouts/presentation/screens/exercise_details_screen.dart';

void main() {
  test('each mapped exercise has both bundled illustrations', () async {
    expect(exerciseIllustrations, isNotEmpty);
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    for (final slug in exerciseIllustrations.values.toSet()) {
      expect(
        manifest.listAssets(),
        contains('assets/exercise_illustrations/$slug-1.webp'),
      );
      expect(
        manifest.listAssets(),
        contains('assets/exercise_illustrations/$slug-2.webp'),
      );
    }
  });

  testWidgets('an exercise without a match keeps a text-only explanation', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildGymTheme(Brightness.light),
        home: const ExerciseDetailsScreen(
          exercise: {
            'id': 'custom-push-up',
            'name': 'Push-Up',
            'instructions': ['Lower and raise your body.'],
          },
        ),
      ),
    );
    expect(find.byKey(const Key('exercise-illustrations')), findsNothing);
    expect(find.byType(Image), findsNothing);
    expect(find.text('Instructions'), findsOneWidget);
    expect(find.text('Lower and raise your body.'), findsOneWidget);
  });
}
