import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/auth/auth_repository.dart';
import 'package:gymtracker/features/plan/data/plan_json.dart';
import 'package:gymtracker/features/plan/domain/plan_models.dart';
import 'package:gymtracker/features/plan/presentation/dialogs/create_program_prompt_dialog.dart';
import 'package:gymtracker/features/profile/data/profile_repository.dart';
import 'package:gymtracker/features/workouts/data/training_program_mapper.dart';
import 'package:gymtracker/features/workouts/domain/training_programs.dart';

import 'support/test_harness.dart';

void main() {
  Future<void> pumpApp(
    WidgetTester tester,
    _PlanningBackend backend, {
    Size viewport = const Size(390, 844),
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = viewport;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      buildTestApp(
        repository: _SignedInUser(),
        profileRepository: _PlanningProfileRepository(),
        planRepository: _PlanningPlanRepository(backend),
        workoutRepositoryFactory: (local) =>
            _PlanningWorkoutRepository(backend, local),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openPlanAndTapSchedule(WidgetTester tester) async {
    await tester.tap(find.text('Plan'));
    await tester.pumpAndSettle();
    final planScroll = find
        .descendant(
          of: find.byKey(const Key('plan-overview-screen')),
          matching: find.byType(Scrollable),
        )
        .first;
    final scheduleButton = find.text('SCHEDULE WORKOUT');
    await tester.scrollUntilVisible(
      scheduleButton.hitTestable(),
      250,
      scrollable: planScroll,
    );
    await tester.pumpAndSettle();
    await tester.tap(scheduleButton);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'empty-program Plan path shows centered prompt and Cancel or barrier dismiss leaves Plan unchanged',
    (tester) async {
      final backend = _PlanningBackend();
      await pumpApp(tester, backend);

      await openPlanAndTapSchedule(tester);

      expect(
        find.byKey(const ValueKey('plan-create-program-dialog')),
        findsOneWidget,
      );
      expect(find.text('Create a program?'), findsOneWidget);
      expect(find.text('Create a program in Workout first.'), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('Schedule workout'), findsNothing);

      final titleText = tester.widget<Text>(
        find.byKey(const ValueKey('plan-create-program-title')),
      );
      expect(titleText.style?.fontFamily, 'Oswald');

      // Cancel closes the modal without mutating state or calling write APIs.
      await tester.tap(
        find.byKey(const ValueKey('plan-create-program-cancel')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('plan-create-program-dialog')),
        findsNothing,
      );
      expect(find.byKey(const Key('plan-overview-screen')), findsOneWidget);
      expect(backend.programs, isEmpty);
      expect(backend.sessions, isEmpty);

      // Re-open and dismiss via tapping the modal barrier.
      await tester.tap(find.text('SCHEDULE WORKOUT'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('plan-create-program-dialog')),
        findsOneWidget,
      );
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('plan-create-program-dialog')),
        findsNothing,
      );
      expect(find.byKey(const Key('plan-overview-screen')), findsOneWidget);
      expect(backend.programs, isEmpty);
      expect(backend.sessions, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'confirming opens program editor and cancelling editor schedules nothing',
    (tester) async {
      final backend = _PlanningBackend();
      await pumpApp(tester, backend);

      await openPlanAndTapSchedule(tester);
      await tester.tap(
        find.byKey(const ValueKey('plan-create-program-confirm')),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('CREATE PROGRAM'), findsOneWidget);
      expect(find.text('SAVE PROGRAM'), findsOneWidget);

      await tester.tap(find.byKey(const Key('program-editor-back')));
      final editor = find.byKey(const Key('program-editor-screen'));
      for (var frame = 0; frame < 20 && editor.evaluate().isNotEmpty; frame++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(editor, findsNothing);
      expect(find.text('Schedule workout'), findsNothing);
      expect(backend.programs, isEmpty);
      expect(backend.sessions, isEmpty);

      // Returning to Plan remains possible and shows Plan cleanly.
      await tester.tap(find.text('Plan'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('plan-overview-screen')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'confirming and saving a program reloads Plan and opens scheduling for the selected date',
    (tester) async {
      final backend = _PlanningBackend();
      await pumpApp(tester, backend);

      await tester.tap(find.text('Plan'));
      await tester.pumpAndSettle();

      // Pick a distinct date in the visible weekly strip so we verify date preservation.
      final today = DateUtils.dateOnly(DateTime.now());
      final monday = today.subtract(Duration(days: today.weekday - 1));
      final targetDate = DateUtils.isSameDay(monday, today)
          ? monday.add(const Duration(days: 1))
          : monday;
      final dayTile = find.byKey(
        Key(
          'plan-day-${targetDate.year}-${targetDate.month}-${targetDate.day}',
        ),
      );
      await tester.tap(dayTile);
      await tester.pumpAndSettle();

      final planScroll = find
          .descendant(
            of: find.byKey(const Key('plan-overview-screen')),
            matching: find.byType(Scrollable),
          )
          .first;
      final scheduleButton = find.text('SCHEDULE WORKOUT');
      await tester.scrollUntilVisible(
        scheduleButton.hitTestable(),
        250,
        scrollable: planScroll,
      );
      await tester.pumpAndSettle();
      await tester.tap(scheduleButton);
      await tester.pumpAndSettle();

      expect(find.text('Create a program?'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('plan-create-program-confirm')),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('CREATE PROGRAM'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Name'),
        'Upper Power',
      );
      await tester.pump();
      final addExerciseButton = find.text('ADD EXERCISE');
      await tester.ensureVisible(addExerciseButton);
      await tester.pump();
      await tester.tap(addExerciseButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.text('Bench Press').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final saveProgramButton = find.widgetWithText(
        FilledButton,
        'SAVE PROGRAM',
      );
      await tester.ensureVisible(saveProgramButton);
      await tester.pump();
      await tester.tap(saveProgramButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      expect(backend.programs, hasLength(1));
      expect(backend.programs.single['name'], 'Upper Power');

      // Returned to Plan and opened the existing scheduling dialog with the preserved date.
      expect(find.text('Schedule workout'), findsOneWidget);
      expect(find.text('Upper Power'), findsOneWidget);
      expect(
        find.text('${targetDate.day}/${targetDate.month}/${targetDate.year}'),
        findsOneWidget,
      );

      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();

      expect(backend.sessions, hasLength(1));
      final savedStart = DateTime.parse(
        backend.sessions.single['localStart'] as String,
      );
      expect(savedStart.year, targetDate.year);
      expect(savedStart.month, targetDate.month);
      expect(savedStart.day, targetDate.day);
      expect(
        backend.sessions.single['programVersionId'],
        backend.programs.single['currentVersionId'],
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'existing-program Plan path opens the scheduling dialog directly',
    (tester) async {
      final backend = _PlanningBackend(
        initialPrograms: [
          {
            'id': 'prog-1',
            'name': 'Full Body Foundation',
            'currentVersionId': 'ver-1',
            'currentVersion': {
              'id': 'ver-1',
              'name': 'Full Body Foundation',
              'description': 'Starter split',
              'exercises': [
                {
                  'exerciseId': 'barbell-bench-press',
                  'exerciseName': 'Bench Press',
                  'targetSets': 3,
                  'targetReps': 10,
                  'targetLoadKg': 40,
                },
              ],
            },
          },
        ],
      );
      await pumpApp(tester, backend);

      await openPlanAndTapSchedule(tester);

      expect(find.text('Schedule workout'), findsOneWidget);
      expect(find.text('Create a program?'), findsNothing);
      expect(find.text('Full Body Foundation'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'one-time workout logging remains available without creating a program',
    (tester) async {
      final backend = _PlanningBackend();
      await pumpApp(tester, backend);

      await tester.tap(find.text('Workout'));
      await tester.pump();
      expect(find.byKey(const Key('workout-hub-log')), findsOneWidget);

      await tester.tap(find.byKey(const Key('workout-hub-log')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('workout-screen')), findsOneWidget);
      expect(find.text('ADD EXERCISE'), findsOneWidget);
      expect(backend.programs, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  for (final brightness in [Brightness.light, Brightness.dark]) {
    testWidgets(
      'CreateProgramPromptDialog handles ${brightness.name} theme, narrow viewport, 2.0x text scale, and accessible targets',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 640);
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        await tester.pumpWidget(
          MaterialApp(
            theme: buildGymTheme(brightness),
            home: const Scaffold(body: CreateProgramPromptDialog()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Create a program?'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
        expect(find.text('Create program'), findsOneWidget);

        final cancelFinder = find.byKey(
          const ValueKey('plan-create-program-cancel'),
        );
        final confirmFinder = find.byKey(
          const ValueKey('plan-create-program-confirm'),
        );
        expect(tester.getSize(cancelFinder).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(confirmFinder).height, greaterThanOrEqualTo(48));
        expect(tester.getSemantics(cancelFinder).label, contains('Cancel'));
        expect(
          tester.getSemantics(confirmFinder).label,
          contains('Create program'),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}

class _SignedInUser extends FakeAuthRepository {
  @override
  AuthUser get currentUser => const AuthUser(
    uid: 'planner-uid',
    email: 'planner@example.com',
    displayName: 'Planner',
  );

  @override
  Stream<AuthUser?> authStateChanges() => Stream.value(currentUser);
}

class _PlanningProfileRepository extends ProfileRepository {
  _PlanningProfileRepository() : super(Dio());

  @override
  Future<Map<String, dynamic>> load() async => {
    'displayName': 'Planner',
    'displayTimezone': 'UTC',
    'workoutRemindersEnabled': false,
    'defaultReminderLeadMinutes': 0,
  };
}

class _PlanningBackend {
  _PlanningBackend({List<Map<String, dynamic>>? initialPrograms})
    : programs = List<Map<String, dynamic>>.from(initialPrograms ?? const []);

  final List<Map<String, dynamic>> programs;
  final List<Map<String, dynamic>> sessions = [];
  int _counter = 0;

  Map<String, dynamic> saveProgram(Map<String, Object?> body) {
    final id = 'prog-${++_counter}';
    final versionId = 'ver-$_counter';
    final name = body['name'] as String;
    final description = body['description'] as String? ?? '';
    final rawExercises = (body['exercises'] as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final version = {
      'id': versionId,
      'name': name,
      'description': description,
      'exercises': [
        for (final exercise in rawExercises)
          {
            ...exercise,
            'exerciseName': exercise['exerciseId'] == 'barbell-bench-press'
                ? 'Bench Press'
                : exercise['exerciseId'].toString(),
          },
      ],
    };
    final detail = {
      'id': id,
      'name': name,
      'currentVersionId': versionId,
      'currentVersion': version,
    };
    programs.add(detail);
    return detail;
  }

  void createSession(
    DateTime localStart,
    String versionId,
    int reminderMinutes,
  ) {
    sessions.add({
      'id': 'session-${++_counter}',
      'localStart': localStart.toIso8601String(),
      'programVersionId': versionId,
      'reminderLeadMinutes': reminderMinutes,
      'completedWorkoutId': null,
      'cancelledAtUtc': null,
    });
  }

  Map<String, dynamic> version(String versionId) {
    final match = programs.firstWhere(
      (p) => p['currentVersionId'] == versionId,
    );
    return Map<String, dynamic>.from(match['currentVersion'] as Map);
  }
}

class _PlanningPlanRepository extends FakePlanRepository {
  _PlanningPlanRepository(this.backend);

  final _PlanningBackend backend;

  @override
  Future<List<ScheduledSession>> sessions(DateTime from, DateTime to) async =>
      backend.sessions.map(scheduledSessionFromJson).toList();

  @override
  Future<List<PlanProgramChoice>> programs() async =>
      backend.programs.map(planProgramChoiceFromJson).toList();

  @override
  Future<TrainingProgram> version(String id) async =>
      trainingProgramFromApi(backend.version(id), versionId: id);

  @override
  Future<void> create(
    DateTime localStart,
    String versionId,
    int reminderMinutes,
  ) async {
    backend.createSession(localStart, versionId, reminderMinutes);
  }

  @override
  Future<bool> registerReminders() async => true;
}

class _PlanningWorkoutRepository extends FakeWorkoutRepository {
  _PlanningWorkoutRepository(this.backend, super.local);

  final _PlanningBackend backend;

  @override
  Future<List<Map<String, dynamic>>> programs() async => [
    for (final p in backend.programs)
      {
        'id': p['id'],
        'name': p['name'],
        'currentVersionId': p['currentVersionId'],
      },
  ];

  @override
  Future<Map<String, dynamic>> program(String id) async =>
      backend.programs.firstWhere((p) => p['id'] == id);

  @override
  Future<Map<String, dynamic>> saveProgram(
    Map<String, Object?> body, {
    String? id,
  }) async => backend.saveProgram(body);
}
