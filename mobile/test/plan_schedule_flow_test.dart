import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/plan/data/plan_timezone.dart';
import 'package:gymtracker/features/plan/domain/plan_models.dart';
import 'package:gymtracker/features/plan/plan_providers.dart';
import 'package:gymtracker/features/plan/presentation/dialogs/schedule_workout_dialog.dart';
import 'package:gymtracker/features/plan/presentation/screens/plan_page.dart';
import 'package:gymtracker/features/workouts/domain/training_programs.dart';

import 'support/test_harness.dart';

const _historicalProgram = TrainingProgram(
  id: 'program',
  versionId: 'historical-version',
  name: 'Original program',
  category: 'Intermediate',
  description: 'Original workout prescription',
  moves: ['Bench Press'],
  exerciseIds: ['bench-press'],
  targetSets: [4],
  targetReps: [7],
  targetLoads: [52.5],
  restSeconds: [90],
  accent: Color(0xFFFF3D00),
);

void main() {
  Future<void> pumpPlan(
    WidgetTester tester,
    _HistoricalPlanRepository repository,
    void Function(TrainingProgram, String) onStart, {
    PlanPreferences preferences = const PlanPreferences(
      remindersEnabled: false,
    ),
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          planRepositoryProvider.overrideWithValue(repository),
          jointWorkoutRepositoryProvider.overrideWithValue(
            FakeJointWorkoutRepository(),
          ),
          planLocalNowProvider.overrideWithValue(
            (_) => DateTime.utc(2026, 12, 20, 9),
          ),
          planPreferencesLoaderProvider.overrideWithValue(
            () async => preferences,
          ),
        ],
        child: MaterialApp(
          theme: buildGymTheme(Brightness.light),
          home: PlanPage(onStart: onStart),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Start workout fetches the scheduled snapshot and keeps its link',
    (tester) async {
      final repository = _HistoricalPlanRepository();
      final starts = <(TrainingProgram, String)>[];
      await pumpPlan(
        tester,
        repository,
        (program, sessionId) => starts.add((program, sessionId)),
      );
      expect(repository.versionRequests, [_historicalProgram.versionId]);
      final start = find.text('START WORKOUT');
      await tester.ensureVisible(start);
      await tester.tap(start);
      await tester.pumpAndSettle();

      expect(
        repository.versionRequests,
        List.filled(2, _historicalProgram.versionId),
      );
      expect(starts, [(_historicalProgram, 'session')]);
    },
  );

  testWidgets('moving keeps a historical version and its stored reminder', (
    tester,
  ) async {
    final repository = _HistoricalPlanRepository();
    await pumpPlan(tester, repository, (_, _) => fail('Unexpected start'));
    final menu = find.byTooltip('Manage session');
    await tester.ensureVisible(menu);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Move'));
    await tester.pumpAndSettle();

    expect(find.text('Move workout'), findsOneWidget);
    final dialog = find.byType(AlertDialog);
    expect(
      find.descendant(of: dialog, matching: find.text('Original program')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dialog, matching: find.text('45 minutes')),
      findsOneWidget,
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(repository.moves, [
      (
        'session',
        repository.scheduledSessions.single.localStart,
        'historical-version',
        45,
      ),
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'new sessions use the profile reminder and keep the dialog open on rejection',
    (tester) async {
      final repository = _HistoricalPlanRepository();
      await pumpPlan(
        tester,
        repository,
        (_, _) => fail('Unexpected start'),
        preferences: const PlanPreferences(reminderLeadMinutes: 15),
      );
      final schedule = find.text('SCHEDULE WORKOUT');
      await tester.scrollUntilVisible(
        schedule,
        170,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(schedule);
      await tester.pumpAndSettle();
      await tester.tap(schedule);
      await tester.pumpAndSettle();
      expect(find.text('15 minutes'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Choose a start time in the future.'), findsOneWidget);
      expect(find.text('15 minutes'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.textContaining('Start adjusted'), findsOneWidget);
      expect(repository.createdReminder, 15);
    },
  );

  testWidgets(
    'past records and a profile timezone change are reflected in both views',
    (tester) async {
      final repository = _TimezoneCalendarRepository();
      final key = GlobalKey<PlanPageState>();
      final selectedInstant = DateTime.utc(2028, 1, 7, 22, 35);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            planRepositoryProvider.overrideWithValue(repository),
            jointWorkoutRepositoryProvider.overrideWithValue(
              FakeJointWorkoutRepository(),
            ),
            planLocalNowProvider.overrideWithValue(
              (zone) => planLocalNow(zone, instant: selectedInstant),
            ),
            planPreferencesLoaderProvider.overrideWithValue(
              () async => PlanPreferences(timezone: repository.zone),
            ),
          ],
          child: MaterialApp(
            theme: buildGymTheme(Brightness.light),
            home: PlanPage(
              key: key,
              onStart: (_, _) => fail('Unexpected start'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Times in Europe/Istanbul'), findsOneWidget);
      expect(find.byKey(const Key('plan-day-2028-1-8')), findsOneWidget);
      expect(find.byKey(const ValueKey('plan-history-linked')), findsNothing);
      expect(
        find.byKey(const ValueKey('plan-history-unplanned')),
        findsOneWidget,
      );

      repository.zone = 'Europe/London';
      repository.workoutInstant = DateTime.utc(2028, 1, 7, 22, 5);
      key.currentState!.refresh();
      await tester.pumpAndSettle();
      expect(find.text('Times in Europe/London'), findsOneWidget);
      expect(find.text("TODAY'S PLAN"), findsOneWidget);
      expect(
        find.byKey(const ValueKey('plan-history-unplanned')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('plan-open-calendar')));
      await tester.pumpAndSettle();
      final history = find.byKey(const ValueKey('plan-history-unplanned'));
      await tester.scrollUntilVisible(
        history,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text("TODAY'S SESSIONS"), findsOneWidget);
      expect(history, findsOneWidget);
      expect(find.byKey(const ValueKey('plan-history-linked')), findsNothing);
    },
  );

  Future<void> openCancelConfirmation(WidgetTester tester) async {
    final menu = find.byTooltip('Manage session');
    await tester.ensureVisible(menu);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel session'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('plan-cancel-session-dialog')),
      findsOneWidget,
    );
    expect(
      find.textContaining('Original program on 20/12/2026'),
      findsOneWidget,
    );
  }

  testWidgets('dismissing the cancel confirmation sends no request', (
    tester,
  ) async {
    final repository = _CancellablePlanRepository();
    await pumpPlan(tester, repository, (_, _) => fail('Unexpected start'));

    await openCancelConfirmation(tester);
    await tester.tap(find.byKey(const ValueKey('plan-cancel-session-keep')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('plan-cancel-session-dialog')),
      findsNothing,
    );

    await openCancelConfirmation(tester);
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('plan-cancel-session-dialog')),
      findsNothing,
    );

    expect(repository.cancelRequests, isEmpty);
    expect(find.byTooltip('Manage session'), findsOneWidget);
  });

  testWidgets('confirming cancels the session and refreshes the plan', (
    tester,
  ) async {
    final repository = _CancellablePlanRepository();
    await pumpPlan(tester, repository, (_, _) => fail('Unexpected start'));

    await openCancelConfirmation(tester);
    await tester.tap(find.byKey(const ValueKey('plan-cancel-session-confirm')));
    await tester.pumpAndSettle();

    expect(repository.cancelRequests, ['session']);
    expect(repository.scheduledSessions.single.isCancelled, isTrue);
    expect(find.byTooltip('Manage session'), findsNothing);
    expect(find.text('Could not cancel session.'), findsNothing);
  });

  testWidgets('a failed cancel keeps the session and can be retried', (
    tester,
  ) async {
    final repository = _CancellablePlanRepository(failures: 1);
    await pumpPlan(tester, repository, (_, _) => fail('Unexpected start'));

    await openCancelConfirmation(tester);
    await tester.tap(find.byKey(const ValueKey('plan-cancel-session-confirm')));
    await tester.pumpAndSettle();

    expect(repository.cancelRequests, ['session']);
    expect(find.text('Could not cancel session.'), findsOneWidget);
    expect(find.byTooltip('Manage session'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(repository.cancelRequests, ['session', 'session']);
    expect(repository.scheduledSessions.single.isCancelled, isTrue);
    expect(find.byTooltip('Manage session'), findsNothing);
  });

  testWidgets('an earlier time today never invokes Save', (tester) async {
    final now = DateTime.utc(2028, 1, 8, 15);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ScheduleWorkoutDialog(
            programs: const [
              PlanProgramChoice(versionId: 'version', name: 'Program'),
            ],
            initial: ScheduleInput(
              localStart: now.subtract(const Duration(minutes: 1)),
              versionId: 'version',
              reminderMinutes: 30,
            ),
            moving: true,
            localNow: () => now,
            onSave: (_) async => fail('A past time reached the repository'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a start time in the future.'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
  });
}

class _HistoricalPlanRepository extends FakePlanRepository {
  _HistoricalPlanRepository()
    : super(versions: const {'historical-version': _historicalProgram}) {
    scheduledSessions = [
      ScheduledSession(
        id: 'session',
        localStart: DateTime.utc(2026, 12, 20, 18),
        programVersionId: _historicalProgram.versionId,
        reminderLeadMinutes: 45,
      ),
    ];
  }

  final versionRequests = <String>[];
  final moves = <(String, DateTime, String, int)>[];
  int? createdReminder;

  @override
  Future<List<PlanProgramChoice>> programs() async => const [
    PlanProgramChoice(versionId: 'current-version', name: 'Revised program'),
  ];

  @override
  Future<TrainingProgram> version(String id) {
    versionRequests.add(id);
    return super.version(id);
  }

  @override
  Future<DateTime> create(
    DateTime localStart,
    String versionId,
    int reminderMinutes,
  ) async {
    if (createdReminder == null) {
      createdReminder = reminderMinutes;
      throw const ScheduleRejected('Choose a start time in the future.');
    }
    return localStart.add(const Duration(minutes: 30));
  }

  @override
  Future<DateTime> move(
    String id,
    DateTime localStart,
    String versionId,
    int reminderMinutes,
  ) async {
    moves.add((id, localStart, versionId, reminderMinutes));
    return localStart;
  }
}

class _TimezoneCalendarRepository extends FakePlanRepository {
  String zone = 'Europe/Istanbul';
  DateTime workoutInstant = DateTime.utc(2028, 1, 7, 22, 15);

  @override
  Future<PlanCalendar> calendar(DateTime fromDate, DateTime toDate) async {
    final planned = planLocalNow(zone, instant: DateTime.utc(2028, 1, 7, 22));
    final performed = planLocalNow(zone, instant: workoutInstant);
    return PlanCalendar(
      timezone: zone,
      sessions: [
        ScheduledSession(
          id: 'session',
          localStart: planned,
          completedWorkoutId: 'linked',
        ),
      ],
      workouts: [
        PlanWorkout(id: 'linked', localPerformedAt: performed),
        PlanWorkout(id: 'unplanned', localPerformedAt: performed),
      ],
    );
  }
}

class _CancellablePlanRepository extends _HistoricalPlanRepository {
  _CancellablePlanRepository({this.failures = 0});

  int failures;
  final cancelRequests = <String>[];

  @override
  Future<void> cancel(String id) async {
    cancelRequests.add(id);
    if (failures > 0) {
      failures--;
      throw StateError('Cancellation failed');
    }
    scheduledSessions = [
      for (final session in scheduledSessions)
        session.id == id
            ? ScheduledSession(
                id: session.id,
                localStart: session.localStart,
                programVersionId: session.programVersionId,
                reminderLeadMinutes: session.reminderLeadMinutes,
                cancelledAtUtc: DateTime.utc(2026, 12, 20, 9),
              )
            : session,
    ];
  }
}
