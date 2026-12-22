import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/storage/local_workout_repository.dart';
import 'package:gymtracker/core/storage/workout_database.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/auth/presentation/controllers/auth_controller.dart';
import 'package:gymtracker/features/profile/data/community_safety_repository.dart';
import 'package:gymtracker/features/workouts/data/api_shared_program_repository.dart';
import 'package:gymtracker/features/workouts/data/workout_repository.dart';
import 'package:gymtracker/features/workouts/domain/shared_programs.dart';
import 'package:gymtracker/features/workouts/presentation/controllers/shared_programs_controller.dart';
import 'package:gymtracker/features/workouts/presentation/screens/workout_screen.dart';

import 'support/public_plan_server.dart';
import 'support/test_harness.dart';

const _privateNote = 'Private rehab notes';

class _SignedIn extends AuthController {
  _SignedIn(this.uid);

  final String uid;

  @override
  AuthState build() => AuthState(status: AuthStatus.signedIn, uid: uid);
}

ServerProgram _pushDay({String exerciseId = 'barbell-bench-press'}) =>
    ServerProgram(
      id: 'plan-1',
      owner: 'alice',
      name: 'Push Day',
      description: _privateNote,
      exercises: [
        {
          'exerciseId': exerciseId,
          'targetSets': 3,
          'targetReps': 10,
          'targetLoadKg': 40,
          'restSeconds': 90,
        },
      ],
    );

ServerProgram _publicPlan(int number) {
  final program = ServerProgram(
    id: 'plan-$number',
    owner: 'alice',
    name: 'Plan $number',
    exercises: [
      {'exerciseId': 'push-up', 'targetSets': 1, 'targetReps': 12},
    ],
  );
  return program..public = (title: program.name, exercises: program.exercises);
}

Future<void> _openLibrary(
  WidgetTester tester,
  PublicPlanServer server,
  String uid, {
  double textScale = 1,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        inMemoryWorkoutDatabaseOverride(),
        authControllerProvider.overrideWith(() => _SignedIn(uid)),
        communitySafetyProvider.overrideWithValue(PublicPlanTerms(server)),
        workoutRepositoryProvider.overrideWith(
          (ref) => PublicPlanAccount(
            server,
            uid,
            ref.watch(localWorkoutRepositoryProvider),
          ),
        ),
      ],
      child: MaterialApp(
        theme: buildGymTheme(Brightness.dark),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: true,
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: const Scaffold(body: WorkoutScreen()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await _tapKey(tester, 'workout-hub-library');
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _tapKey(WidgetTester tester, String key) =>
    _tap(tester, find.byKey(Key(key)));

Future<void> _openSharing(WidgetTester tester, String program) async {
  await _tapKey(tester, 'explore-$program');
  await _tapKey(tester, 'workout-program-share-publicly');
}

Future<void> _openPublicPlans(WidgetTester tester) =>
    _tapKey(tester, 'workout-library-public-plans');

String _status(WidgetTester tester) => tester
    .widget<Text>(find.byKey(const Key('program-publication-status')))
    .data!;

void main() {
  testWidgets(
    'two accounts publish, preview, import once, edit apart, and unpublish',
    (tester) async {
      final server = PublicPlanServer()..add(_pushDay());

      // Alice previews what will be public, then publishes.
      await _openLibrary(tester, server, 'alice');
      await _openSharing(tester, 'Push Day');
      expect(_status(tester), 'Private');
      expect(find.text('WHAT WILL BE PUBLIC'), findsOneWidget);
      expect(find.text('Push Day'), findsOneWidget);
      expect(
        find.text('3 sets × 10 reps · 88.2 lb · 90 s rest'),
        findsOneWidget,
      );
      expect(find.textContaining(_privateNote), findsNothing);
      expect(server.programs['plan-1']!.public, isNull);
      await _tapKey(tester, 'program-publish');
      expect(_status(tester), 'Public');
      expect(find.byKey(const Key('program-publish')), findsNothing);

      // Bob browses and previews only public fields.
      await _openLibrary(tester, server, 'bob');
      expect(find.text('No programs yet'), findsOneWidget);
      await _openPublicPlans(tester);
      expect(find.text('Your plan'), findsNothing);
      await _tapKey(tester, 'shared-program-plan-1');
      expect(find.text('Bench Press'), findsOneWidget);
      expect(find.textContaining(_privateNote), findsNothing);
      expect(find.textContaining('alice'), findsNothing);

      // The import reaches the server, but the response is lost.
      server.loseResponse = (request) => request.path.endsWith('/imports');
      await _tapKey(tester, 'shared-program-import');
      expect(find.textContaining('Could not confirm'), findsOneWidget);
      expect(server.ownedBy('bob'), hasLength(1));
      server.loseResponse = null;
      await _tapKey(tester, 'shared-program-import');
      expect(server.ownedBy('bob'), hasLength(1));
      final keys = server
          .sent('POST', '/imports')
          .map((request) => request.headers['Idempotency-Key'])
          .toList();
      expect(keys, hasLength(2));
      expect(keys.toSet(), hasLength(1));

      // The copy lands in My Programs and is private.
      expect(find.text('Plan imported to My Programs.'), findsOneWidget);
      expect(find.byKey(const Key('explore-Push Day')), findsOneWidget);
      final copy = server.ownedBy('bob').single;
      expect(copy.public, isNull);
      expect(copy.description, isNull);

      // Let the import confirmation leave the screen.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      // Bob edits the copy; Alice's program does not change.
      await _tapKey(tester, 'explore-Push Day');
      await _tap(tester, find.text('Edit'));
      await tester.enterText(find.byType(TextField).first, 'Bob Day');
      await _tap(tester, find.text('SAVE PROGRAM'));
      expect(copy.name, 'Bob Day');
      expect(server.programs['plan-1']!.name, 'Push Day');
      expect(server.programs['plan-1']!.public!.title, 'Push Day');

      // Alice edits; the public version waits until she updates it.
      server.programs['plan-1']!
        ..name = 'Push Day 2'
        ..version = 2;
      await _openLibrary(tester, server, 'alice');
      await _openSharing(tester, 'Push Day 2');
      expect(_status(tester), 'Public');
      expect(find.textContaining('Those edits stay private'), findsOneWidget);
      expect(server.programs['plan-1']!.public!.title, 'Push Day');
      await _tapKey(tester, 'program-republish');
      expect(server.programs['plan-1']!.public!.title, 'Push Day 2');
      expect(find.textContaining('Those edits stay private'), findsNothing);

      // Unpublishing hides the plan but keeps Bob's copy.
      await _tapKey(tester, 'program-unpublish');
      expect(_status(tester), 'Private');
      await _openLibrary(tester, server, 'bob');
      expect(find.byKey(const Key('explore-Bob Day')), findsOneWidget);
      await _openPublicPlans(tester);
      expect(find.textContaining('No public plans yet'), findsOneWidget);
    },
  );

  testWidgets('browsing pages, retries failures, and marks own plans', (
    tester,
  ) async {
    final server = PublicPlanServer()..pageSize = 2;
    for (var i = 1; i <= 3; i++) {
      server.add(_publicPlan(i));
    }
    await _openLibrary(tester, server, 'alice');

    server.before = (request) => request.path == '/api/shared-programs'
        ? throw PublicPlanServer.offline(request)
        : null;
    await _openPublicPlans(tester);
    expect(find.textContaining('Could not load public plans'), findsOneWidget);
    server.before = null;
    await _tap(tester, find.text('Try again'));
    expect(find.text('Plan 1'), findsOneWidget);
    expect(find.text('Plan 3'), findsNothing);
    expect(find.text('Your plan'), findsNWidgets(2));

    server.before = (request) => throw PublicPlanServer.offline(request);
    await _tapKey(tester, 'shared-programs-load-more');
    expect(find.text('Could not load more plans.'), findsOneWidget);
    expect(find.text('Plan 1'), findsOneWidget);
    server.before = null;
    await _tapKey(tester, 'shared-programs-load-more');
    expect(find.text('Plan 3'), findsOneWidget);
    expect(find.byKey(const Key('shared-programs-load-more')), findsNothing);
    expect(server.sent('GET', '/api/shared-programs').last.queryParameters, {
      'afterId': 'plan-2',
    });
  });

  testWidgets('a plan unpublished after browsing or previewing is explained', (
    tester,
  ) async {
    final server = PublicPlanServer()
      ..add(_publicPlan(1))
      ..add(_publicPlan(2));
    await _openLibrary(tester, server, 'bob');
    await _openPublicPlans(tester);

    server.programs['plan-1']!.public = null;
    await _tapKey(tester, 'shared-program-plan-1');
    expect(find.text('This plan is no longer public.'), findsOneWidget);
    expect(find.byKey(const Key('shared-program-import')), findsNothing);
    await _tap(tester, find.text('Back to public plans'));
    expect(find.text('Plan 1'), findsNothing);

    await _tapKey(tester, 'shared-program-plan-2');
    server.programs['plan-2']!.public = null;
    await _tapKey(tester, 'shared-program-import');
    expect(find.text('This plan is no longer public.'), findsOneWidget);
    expect(server.ownedBy('bob'), isEmpty);
  });

  testWidgets('custom exercises block publishing with a clear reason', (
    tester,
  ) async {
    final server = PublicPlanServer()..add(_pushDay(exerciseId: 'alice-press'));
    await _openLibrary(tester, server, 'alice');
    await _openSharing(tester, 'Push Day');

    expect(find.textContaining('Replace Alice Press'), findsOneWidget);
    await _tapKey(tester, 'program-publish');
    expect(server.sent('PUT', '/publication'), isEmpty);
  });

  testWidgets('a refused publish shows the server reason and stays private', (
    tester,
  ) async {
    final server = PublicPlanServer()..add(_pushDay());
    await _openLibrary(tester, server, 'alice');
    await _openSharing(tester, 'Push Day');
    server.before = (request) => request.path.endsWith('/publication')
        ? PublicPlanServer.error(428, 'Accept the current community terms.')
        : null;
    await _tapKey(tester, 'program-publish');
    expect(_status(tester), 'Private');
    expect(
      find.text(
        'Could not update sharing. Accept the current community terms.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('status is read back when a publish response is lost', (
    tester,
  ) async {
    final server = PublicPlanServer()
      ..add(_pushDay())
      ..loseResponse = (request) => request.path.endsWith('/publication');
    await _openLibrary(tester, server, 'alice');
    await _openSharing(tester, 'Push Day');
    await _tapKey(tester, 'program-publish');
    expect(_status(tester), 'Public');
    expect(find.byKey(const Key('program-publication-error')), findsNothing);
  });

  testWidgets('publishing asks for the community terms first', (tester) async {
    final plan = _pushDay();
    plan.public = (title: 'Old Push Day', exercises: plan.exercises);
    final server = PublicPlanServer()
      ..add(plan)
      ..acceptedTerms.clear();
    await _openLibrary(tester, server, 'alice');
    await _openSharing(tester, 'Push Day');

    await _tapKey(tester, 'program-republish');
    await _tap(tester, find.text('Not now'));
    expect(server.sent('PUT', '/publication'), isEmpty);
    expect(plan.public!.title, 'Old Push Day');

    await _tapKey(tester, 'program-republish');
    await _tap(tester, find.text('Agree and continue'));
    expect(plan.public!.title, 'Push Day');
    expect(_status(tester), 'Public');
  });

  testWidgets('an edit on another device must be reviewed before publishing', (
    tester,
  ) async {
    final plan = _pushDay();
    final server = PublicPlanServer()..add(plan);
    await _openLibrary(tester, server, 'alice');
    await _openSharing(tester, 'Push Day');
    plan
      ..name = 'Edited elsewhere'
      ..version = 2;

    await _tapKey(tester, 'program-publish');
    expect(plan.public, isNull);
    expect(_status(tester), 'Private');
    expect(find.textContaining('changed after you previewed'), findsOneWidget);
    expect(find.text('Edited elsewhere'), findsOneWidget);
    await _tapKey(tester, 'program-publish');
    expect(plan.public!.title, 'Edited elsewhere');

    // The same applies to an update, which keeps the old public version.
    plan
      ..name = 'Third version'
      ..version = 3;
    await _openLibrary(tester, server, 'alice');
    await _openSharing(tester, 'Third version');
    plan
      ..name = 'Fourth version'
      ..version = 4;
    await _tapKey(tester, 'program-republish');
    expect(plan.public!.title, 'Edited elsewhere');
    expect(_status(tester), 'Public');
    expect(find.textContaining('changed after you previewed'), findsOneWidget);
    await _tapKey(tester, 'program-republish');
    expect(plan.public!.title, 'Fourth version');
  });

  testWidgets('a failed update keeps the old version public', (tester) async {
    final plan = _pushDay();
    plan.public = (title: 'Old Push Day', exercises: plan.exercises);
    final server = PublicPlanServer()..add(plan);
    await _openLibrary(tester, server, 'alice');
    await _openSharing(tester, 'Push Day');
    server.before = (request) => request.path.endsWith('/publication')
        ? throw PublicPlanServer.offline(request)
        : null;
    await _tapKey(tester, 'program-republish');
    expect(_status(tester), 'Public');
    expect(plan.public!.title, 'Old Push Day');
    expect(find.byKey(const Key('program-publication-error')), findsOneWidget);

    server.before = null;
    await _tapKey(tester, 'program-republish');
    expect(plan.public!.title, 'Push Day');
  });

  testWidgets('screens fit a small phone at 200% text with 48 dp targets', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    final handle = tester.ensureSemantics();
    final plan = _pushDay();
    plan.public = (title: 'Old Push Day', exercises: plan.exercises);
    final server = PublicPlanServer()..add(plan);

    Future<void> check() async {
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    }

    await _openLibrary(tester, server, 'alice', textScale: 2);
    await _openPublicPlans(tester);
    await check();
    await _tapKey(tester, 'shared-program-plan-1');
    await check();
    await _tapKey(tester, 'shared-program-back');
    await _tapKey(tester, 'shared-program-back');
    await _openSharing(tester, 'Push Day');
    await check();
    handle.dispose();
  });

  group('ApiSharedProgramRepository', () {
    (ApiSharedProgramRepository, PublicPlanServer) build() {
      final container = ProviderContainer(
        overrides: [inMemoryWorkoutDatabaseOverride()],
      );
      addTearDown(container.dispose);
      final server = PublicPlanServer()
        ..add(_publicPlan(1))
        ..add(_publicPlan(2));
      return (
        ApiSharedProgramRepository(
          PublicPlanAccount(
            server,
            'bob',
            container.read(localWorkoutRepositoryProvider),
          ),
        ),
        server,
      );
    }

    test(
      'keeps one key per unfinished import and renews it after success',
      () async {
        final (repository, server) = build();
        server.before = (request) => throw PublicPlanServer.offline(request);
        for (final id in ['plan-1', 'plan-2', 'plan-1']) {
          await expectLater(
            repository.importProgram(id),
            throwsA(isA<DioException>()),
          );
        }
        server.before = null;
        final first = await repository.importProgram('plan-1');
        final second = await repository.importProgram('plan-1');

        final keys = [
          for (final request in server.sent('POST', '/imports'))
            request.headers['Idempotency-Key'],
        ];
        expect(keys[0], keys[2]);
        expect(keys[0], keys[3]);
        expect(keys[1], isNot(keys[0]));
        expect(keys[4], isNot(keys[0]));
        expect(second, isNot(first));
      },
    );

    test('an unconfirmed import is replayed after an app restart', () async {
      final directory = await Directory.systemTemp.createTemp('imports');
      addTearDown(() => directory.delete(recursive: true));
      final file = File('${directory.path}/app.sqlite');
      final server = PublicPlanServer()..add(_publicPlan(1));

      // Each run opens the stored database with a new repository.
      Future<T> run<T>(
        String uid,
        Future<T> Function(ApiSharedProgramRepository, LocalWorkoutRepository)
        body, {
        int? downgradeTo,
      }) async {
        final database = WorkoutDatabase(NativeDatabase(file));
        final local = LocalWorkoutRepository(database);
        try {
          return await body(
            ApiSharedProgramRepository(PublicPlanAccount(server, uid, local)),
            local,
          );
        } finally {
          if (downgradeTo != null) {
            await database.customStatement(
              'DROP TABLE pending_program_imports',
            );
            await database.customStatement(
              'PRAGMA user_version = $downgradeTo',
            );
          }
          await database.close();
        }
      }

      // Start from the schema of the previous app version.
      await run('bob', (_, local) => local.draftsFor('bob'), downgradeTo: 3);

      server.loseResponse = (request) => request.path.endsWith('/imports');
      await expectLater(
        run('bob', (repository, _) => repository.importProgram('plan-1')),
        throwsA(isA<DioException>()),
      );
      expect(server.ownedBy('bob'), hasLength(1));
      server.loseResponse = null;

      // Another account on this phone does not reuse the key.
      await run('carol', (repository, _) => repository.importProgram('plan-1'));
      final replayed = await run(
        'bob',
        (repository, _) => repository.importProgram('plan-1'),
      );
      expect(server.ownedBy('bob').single.id, replayed);
      final keys = [
        for (final request in server.sent('POST', '/imports'))
          request.headers['Idempotency-Key'],
      ];
      expect(keys[2], keys[0]);
      expect(keys[1], isNot(keys[0]));

      // Clearing the account's local data forgets its pending imports.
      await run('bob', (_, local) async {
        final key = await local.pendingImportKey('bob', 'plan-1');
        await local.clearAccountData('bob');
        expect(await local.pendingImportKey('bob', 'plan-1'), isNot(key));
      });
    });

    test('server errors are not reported as a refusal', () async {
      final (repository, server) = build();
      server.before = (_) => PublicPlanServer.error(500, 'Internal detail');
      await expectLater(
        repository.importProgram('plan-1'),
        throwsA(isA<DioException>()),
      );
      server.before = null;
      await expectLater(
        repository.publishedProgram('missing'),
        throwsA(isA<SharedProgramUnavailable>()),
      );
    });
  });

  test('a refresh discards a page that was still loading', () async {
    final repository = _SlowCatalogue();
    final controller = SharedProgramsController(repository);
    addTearDown(controller.dispose);
    await controller.refresh();
    final more = controller.loadMore();
    await controller.refresh();
    await more;
    expect(controller.items.map((item) => item.id), ['first']);
    expect(controller.loadingMore, isFalse);
  });
}

class _SlowCatalogue implements SharedProgramRepository {
  @override
  Future<SharedProgramPage> browse({String? afterId}) async {
    if (afterId == null) {
      return const SharedProgramPage(
        items: [SharedProgramSummary(id: 'first', title: 'First')],
        nextCursor: 'first',
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
    return const SharedProgramPage(
      items: [SharedProgramSummary(id: 'second', title: 'Second')],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
