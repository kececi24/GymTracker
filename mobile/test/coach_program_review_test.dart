import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/api/api_client.dart';
import 'package:gymtracker/core/storage/local_workout_repository.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/workouts/workout_repository.dart';
import 'package:gymtracker/features/workouts/workout_screen.dart';

import 'support/test_harness.dart';

class _Programs extends FakeWorkoutRepository {
  _Programs(super.local);

  @override
  Future<Options> authOptions() async => Options();

  int reads = 0;
  bool offline = false;
  final saved = <Map<String, Object?>>[];

  @override
  Future<List<Map<String, dynamic>>> programs() async {
    reads++;
    return [];
  }

  @override
  Future<Map<String, dynamic>> saveProgram(
    Map<String, Object?> body, {
    String? id,
  }) async {
    expect(id, isNull);
    if (offline) throw StateError('offline');
    saved.add(body);
    return {'id': 'created'};
  }
}

void main() {
  late _Programs repo;
  late RequestOptions generation;

  Future<void> openCoach(
    WidgetTester tester,
    List<Map<String, dynamic>> messages,
  ) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final dio = Dio();
    addTearDown(dio.close);
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (options.path == '/api/ai/program-proposal') {
            generation = options;
            options.cancelToken!.whenCancel.then(
              (error) => handler.reject(error),
            );
            return;
          }
          final data = switch (options.path) {
            '/api/coach/conversations/status' => {'available': true},
            '/api/coach/conversations' => [
              {'id': 'conversation'},
            ],
            '/api/coach/conversations/conversation' => {'messages': messages},
            _ => throw StateError(options.path),
          };
          handler.resolve(
            Response(requestOptions: options, data: data, statusCode: 200),
          );
        },
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          inMemoryWorkoutDatabaseOverride(),
          apiClientProvider.overrideWithValue(dio),
          workoutRepositoryProvider.overrideWith((ref) {
            repo = _Programs(ref.watch(localWorkoutRepositoryProvider));
            return repo;
          }),
        ],
        child: MaterialApp(
          theme: buildGymTheme(Brightness.dark),
          home: const MediaQuery(
            data: MediaQueryData(size: Size(430, 900), disableAnimations: true),
            child: Scaffold(body: WorkoutScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('workout-hub-coach')));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Empty chat sends the draft with its conversation and can cancel',
    (tester) async {
      await openCoach(tester, []);
      await tester.enterText(find.byKey(const Key('chat-input')), 'No jumping');
      await tester.tap(find.text('Generate an editable program'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(generation.data, {
        'conversationId': 'conversation',
        'request': 'No jumping',
      });
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(generation.cancelToken!.isCancelled, isTrue);
      expect(find.text('No jumping'), findsOneWidget);
      expect(find.text('SAVE PROGRAM'), findsNothing);
      expect(repo.saved, isEmpty);
    },
  );

  testWidgets(
    'Review uses the stored routine, supports discard and retries edited save',
    (tester) async {
      const target = {
        'exerciseId': 'barbell-bench-press',
        'targetSets': 2,
        'targetReps': 8,
        'targetLoadKg': 42.5,
        'restSeconds': 90,
      };
      await openCoach(tester, [
        {'role': 'assistant', 'text': 'Good morning'},
        {
          'role': 'assistant',
          'text': 'Try this session',
          'program': {
            'name': 'Upper day',
            'exercises': [target],
          },
        },
      ]);
      final reads = repo.reads;
      Future<void> tap(String text) async {
        await tester.ensureVisible(find.text(text));
        await tester.tap(find.text(text));
        await tester.pumpAndSettle();
      }

      await tap('Review program');
      expect(find.text('Upper day'), findsOneWidget);
      await tap('Discard');
      expect(repo.saved, isEmpty);
      expect(find.text('Try this session'), findsOneWidget);

      await tap('Review program');
      final nameField = find.byWidgetPredicate(
        (widget) =>
            widget is TextField && widget.decoration?.labelText == 'Name',
      );
      await tester.enterText(nameField, 'Edited day');
      repo.offline = true;
      await tap('SAVE PROGRAM');
      expect(find.textContaining('Could not save program'), findsOneWidget);
      expect(
        tester.widget<TextField>(nameField).controller!.text,
        'Edited day',
      );
      repo.offline = false;
      await tap('SAVE PROGRAM');
      expect(repo.saved.single['name'], 'Edited day');
      expect(repo.saved.single['exercises'], [target]);
      expect(repo.reads, greaterThan(reads));
      expect(find.text('Program saved to your library.'), findsOneWidget);
      expect(find.text('Try this session'), findsOneWidget);
    },
  );
}
