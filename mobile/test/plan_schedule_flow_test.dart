import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/plan/domain/plan_models.dart';
import 'package:gymtracker/features/plan/plan_providers.dart';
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
    void Function(TrainingProgram, String) onStart,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          planRepositoryProvider.overrideWithValue(repository),
          planPreferencesLoaderProvider.overrideWithValue(
            () async => const PlanPreferences(remindersEnabled: false),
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
}

class _HistoricalPlanRepository extends FakePlanRepository {
  _HistoricalPlanRepository()
    : super(versions: const {'historical-version': _historicalProgram}) {
    final today = DateTime.now();
    scheduledSessions = [
      ScheduledSession(
        id: 'session',
        localStart: DateTime(today.year, today.month, today.day, 18),
        programVersionId: _historicalProgram.versionId,
        reminderLeadMinutes: 45,
      ),
    ];
  }

  final versionRequests = <String>[];
  final moves = <(String, DateTime, String, int)>[];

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
  Future<void> move(
    String id,
    DateTime localStart,
    String versionId,
    int reminderMinutes,
  ) async => moves.add((id, localStart, versionId, reminderMinutes));
}
