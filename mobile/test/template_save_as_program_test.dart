import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/storage/local_workout_repository.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/workouts/data/workout_repository.dart';
import 'package:gymtracker/features/workouts/presentation/screens/workout_screen.dart';

import 'support/test_harness.dart';

class _TemplateSaveRepository extends FakeWorkoutRepository {
  _TemplateSaveRepository(super.local);

  final List<Map<String, dynamic>> attempts = [];
  final List<Exception> failures = [];

  @override
  Future<Map<String, dynamic>> saveProgram(
    Map<String, Object?> body, {
    String? id,
  }) async {
    attempts.add({'id': id, ...body});
    if (failures.isNotEmpty) throw failures.removeAt(0);
    return {'id': 'owned-1', ...body};
  }
}

DioException _rejected(String message) {
  final request = RequestOptions(path: '/api/programs');
  return DioException(
    requestOptions: request,
    response: Response(
      requestOptions: request,
      statusCode: 400,
      data: {'error': message},
    ),
  );
}

void main() {
  Future<_TemplateSaveRepository> openTemplate(WidgetTester tester) async {
    late _TemplateSaveRepository repository;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          inMemoryWorkoutDatabaseOverride(),
          workoutRepositoryProvider.overrideWith((ref) {
            return repository = _TemplateSaveRepository(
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
    await tester.tap(find.byKey(const Key('workout-hub-library')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('workout-library-templates')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('explore-Total Strength')));
    await tester.pumpAndSettle();
    expect(find.text('Start Workout'), findsOneWidget);
    return repository;
  }

  Future<void> openEditor(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('workout-template-save-as-program')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('program-editor-screen')), findsOneWidget);
  }

  testWidgets('saves an edited template as an independent owned program', (
    tester,
  ) async {
    final repository = await openTemplate(tester);
    await openEditor(tester);

    final fields = find.byType(TextField);
    expect(
      tester.widget<TextField>(fields.at(0)).controller!.text,
      'Total Strength',
    );
    expect(find.text('Bench Press'), findsWidgets);
    await tester.enterText(fields.at(0), 'My Strength');
    await tester.tap(find.text('SAVE PROGRAM'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('program-editor-screen')), findsNothing);
    expect(find.text('Program saved to your library.'), findsOneWidget);
    expect(repository.attempts, hasLength(1));
    final body = repository.attempts.single;
    expect(body['id'], isNull);
    expect(body['templateId'], 'strength');
    expect(body['name'], 'My Strength');
    final exercises = (body['exercises'] as List).cast<Map>();
    expect(exercises.single['exerciseId'], 'barbell-bench-press');
    expect(exercises.single.containsKey('exerciseName'), isFalse);

    final template = (await repository.templates()).single;
    expect(template['name'], 'Total Strength');
  });

  testWidgets('a rejected save keeps the editor open and can be retried', (
    tester,
  ) async {
    final repository = await openTemplate(tester);
    repository.failures.addAll([
      _rejected('targetSets must be between 1 and 20.'),
      Exception('offline'),
    ]);
    await openEditor(tester);

    await tester.tap(find.text('SAVE PROGRAM'));
    await tester.pumpAndSettle();
    expect(find.text('targetSets must be between 1 and 20.'), findsOneWidget);
    expect(find.byKey(const Key('program-editor-screen')), findsOneWidget);

    await tester.tap(find.text('SAVE PROGRAM'));
    await tester.pumpAndSettle();
    expect(
      find.text('Could not save program. Check your connection and try again.'),
      findsOneWidget,
    );

    await tester.tap(find.text('SAVE PROGRAM'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('program-editor-screen')), findsNothing);
    expect(repository.attempts, hasLength(3));
    expect(
      repository.attempts.map((body) => body['templateId']),
      everyElement('strength'),
    );
  });

  testWidgets('discarding the editor saves nothing', (tester) async {
    final repository = await openTemplate(tester);
    await openEditor(tester);

    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('program-editor-screen')), findsNothing);
    expect(repository.attempts, isEmpty);
    expect(find.text('Start Workout'), findsOneWidget);
  });
}
