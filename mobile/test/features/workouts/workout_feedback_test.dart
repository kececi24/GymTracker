import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/workouts/presentation/screens/live_workout_screen.dart';
import 'package:gymtracker/shared/rive/gymvia_rive.dart';
import 'package:gymtracker/features/workouts/domain/live_workout.dart';
import 'package:gymtracker/features/workouts/domain/training_programs.dart';
import 'package:gymtracker/features/workouts/presentation/controllers/workout_feedback.dart';
import 'package:gymtracker/features/workouts/presentation/controllers/workout_session_controller.dart';

class _MemorySession implements WorkoutSessionRepository {
  WorkoutDraft? draft;
  bool pending = false, reject = false;
  int saves = 0;
  @override
  Future<WorkoutDraft?> latestDraft() async => draft;
  @override
  Future<void> saveDraft(WorkoutDraft value) async {
    draft = value;
  }

  @override
  Future<void> deleteDraft(String id) async {
    draft = null;
  }

  @override
  Future<void> finish({
    required WorkoutDraft draft,
    required DateTime performedAt,
  }) async {
    if (reject) throw StateError('save failed');
    saves++;
  }

  @override
  Future<bool> hasPendingWrites() async => pending;
  @override
  Future<void> sync() async {}
}

const _program = TrainingProgram(
  id: 'p',
  versionId: 'pv',
  name: 'Pull',
  category: 'Strength',
  description: '',
  moves: ['Pull up', 'Row'],
  exerciseIds: ['pull', 'row'],
  targetSets: [2, 1],
  targetReps: [5, 10],
  targetLoads: [null, 50],
  restSeconds: [0, 90],
  accent: Colors.orange,
);

void main() {
  testWidgets(
    'the logger renders the final-five cue from a prescribed rest, including after background time',
    (tester) async {
      var now = DateTime.utc(2026);
      final s = WorkoutSessionController(_MemorySession(), now: () => now);
      await s.startProgram(_program, replaceDraft: false);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: buildGymTheme(Brightness.dark),
            home: Scaffold(
              body: LiveWorkoutScreen(
                session: s,
                catalogue: const [],
                coachAvailable: false,
                onBack: () {},
                onOpenLibrary: () {},
                onOpenCoach: () {},
                onFinish: s.finish,
              ),
            ),
          ),
        ),
      );
      final check = find.byKey(const Key('set-1-0-check'));
      await tester.ensureVisible(check);
      await tester.pumpAndSettle();
      await tester.tap(check);
      await tester.pump();
      expect(
        tester
            .widget<RiveRestTimerCard>(find.byType(RiveRestTimerCard))
            .totalSeconds,
        90,
      );
      now = now.add(const Duration(seconds: 85));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('GET READY!'), findsOneWidget);
      expect(find.text('0:05'), findsOneWidget);
      expect(
        tester.widget<GimoMascotView>(find.byType(GimoMascotView)).pose,
        GimoPose.getReady,
      );
      now = now.add(const Duration(minutes: 5));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('GET READY!'), findsNothing);
      expect(find.text('Rest complete'), findsOneWidget);
      expect(s.feedback.totals(s.exercises).sets, 1);
      await tester.pumpWidget(const SizedBox.shrink());
      s.dispose();
    },
  );

  test('real rest deadline: prescribed duration, last five seconds, pause, extend, skip, foreground catch-up', () {
    var now = DateTime.utc(2026);
    final rest = WorkoutRest(() => now)..start(90);
    expect(rest.phase, RestPhase.active);
    expect(rest.secondsRemaining, 90);
    now = now.add(const Duration(milliseconds: 84300));
    expect(rest.secondsRemaining, 6);
    expect(rest.getReady, isFalse);
    now = now.add(const Duration(milliseconds: 700));
    expect(rest.secondsRemaining, 5);
    expect(rest.getReady, isTrue);
    rest.pause();
    now = now.add(const Duration(hours: 1));
    expect(rest.secondsRemaining, 5);
    expect(rest.getReady, isFalse);
    rest.extend();
    expect(rest.totalSeconds, 102);
    expect(rest.secondsRemaining, 17);
    rest.resume();
    now = now.add(const Duration(seconds: 20));
    expect(rest.phase, RestPhase.done);
    expect(rest.secondsRemaining, 0);
    rest.start(12);
    rest.extend();
    rest.skip();
    expect(rest.phase, RestPhase.done);
    expect(rest.secondsRemaining, 0);
  });

  test('draft replacement resets feedback; no false PR for ties, unknown loads, restore or repeated taps', () async {
    final repo = _MemorySession();
    final s = WorkoutSessionController(repo);
    addTearDown(s.dispose);
    s.useHistory([
      {
        'id': 'old',
        'sets': [
          {'exerciseId': 'row', 'loadKg': 40},
          {'exerciseId': 'row', 'loadKg': 50},
        ],
      },
    ]);
    expect(await s.startProgram(_program, replaceDraft: false), isTrue);
    s.logSet();
    s.logSet();
    expect(s.feedback.rest.phase, RestPhase.done); // zero prescribed rest
    expect(s.feedback.heavyPrSignal, 0); // bodyweight
    final row = s.exercises.last;
    s.logSet();
    expect(s.feedback.rest.totalSeconds, 90);
    expect(s.feedback.heavyPrSignal, 0); // tie isn't a record
    s.addSet(row, LiveWorkoutSet(52.5, 6, completed: true));
    expect(s.feedback.heavyPrSignal, 1);
    expect(s.feedback.lastWasPr, isTrue);
    s.editSet(row, row.sets.last, LiveWorkoutSet(52.5, 6));
    s.editSet(row, row.sets.last, LiveWorkoutSet(52.5, 6, completed: true));
    expect(s.feedback.heavyPrSignal, 1);
    final t = s.feedback.totals(s.exercises);
    expect((t.sets, t.volumeKg, t.prs), (4, 815, 1));
    final unknown = LiveWorkoutExercise('unknown', 'Another lift', '', [
      LiveWorkoutSet(200, 3),
    ]);
    s.addExercise(unknown);
    s.logSet();
    expect(s.feedback.heavyPrSignal, 1);
    expect(s.feedback.totals(s.exercises).prs, 1);
    s.setRunning(false);
    expect(s.feedback.rest.phase, RestPhase.paused);
    s.setRunning(true);
    expect(s.feedback.rest.phase, RestPhase.active);
    expect(await s.startProgram(_program, replaceDraft: true), isTrue);
    expect(s.feedback.flexSignal, 0);
    expect(s.feedback.rest.phase, RestPhase.ready);
    expect(s.feedback.totals(s.exercises).sets, 0);
    await s.persist();
  });

  test('edited and restored drafts exclude their own record and do not replay check/rest', () async {
    final repo = _MemorySession()
      ..draft = WorkoutDraft(
        id: 'draft',
        workoutId: 'self',
        name: 'Pull',
        versionId: 'pv',
        plannedMinutes: 60,
        elapsedSeconds: 99,
        exercises: [
          LiveWorkoutExercise('row', 'Row', '', [
            LiveWorkoutSet(55, 4, completed: true),
            LiveWorkoutSet(56, 4),
          ]),
        ],
      );
    final s = WorkoutSessionController(repo);
    addTearDown(s.dispose);
    await s.restore();
    s.applyRestPrescription([_program]);
    s.useHistory([
      {
        'id': 'self',
        'sets': [
          {'exerciseId': 'row', 'loadKg': 100},
        ],
      },
      {
        'id': 'other',
        'sets': [
          {'exerciseId': 'row', 'loadKg': 51},
        ],
      },
    ]);
    expect(s.feedback.flexSignal, 0);
    expect(s.feedback.rest.phase, RestPhase.ready);
    s.logSet();
    expect(s.feedback.heavyPrSignal, 1);
    expect(s.feedback.rest.totalSeconds, 90);
    expect(s.feedback.totals(s.exercises).prs, 1);
    await s.persist();
  });

  test(
    'milestones represent 33/66/100 percent and handle empty or removed sets',
    () {
      for (final (c, n, stars) in [
        (0, 0, 0),
        (1, 4, 0),
        (1, 3, 1),
        (2, 3, 2),
        (99, 100, 2),
        (3, 3, 3),
      ]) {
        expect(
          workoutMilestones((planned: n, sets: c, volumeKg: 0, prs: 0)),
          stars,
        );
      }
    },
  );
}
