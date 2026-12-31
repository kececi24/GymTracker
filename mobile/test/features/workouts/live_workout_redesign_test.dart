import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/storage/local_workout_repository.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/profile/presentation/unit_preference.dart';
import 'package:gymtracker/features/workouts/data/workout_repository.dart';
import 'package:gymtracker/features/workouts/presentation/screens/workout_screen.dart';
import 'package:gymtracker/shared/rive/gymvia_rive.dart';
import 'package:gymtracker/shared/widgets/gymvia/gymvia_ui.dart';

import '../../support/test_harness.dart';

class _WorkoutRepo extends FakeWorkoutRepository {
  _WorkoutRepo(super.local);
  bool offline = false, failSave = false;
  final workoutsSent = <Map<String, Object?>>[];
  Completer<List<Map<String, dynamic>>>? delayedRefresh;
  @override
  Future<List<Map<String, dynamic>>> workouts() async {
    if (workoutsSent.isNotEmpty && delayedRefresh != null) {
      return delayedRefresh!.future;
    }
    return [
      {
        'id': 'old',
        'sets': [
          {'exerciseId': 'barbell-bench-press', 'loadKg': 40, 'repetitions': 4},
        ],
      },
    ];
  }

  @override
  Future<void> saveDraft(
    String id,
    Map<String, dynamic> payload, {
    String? workoutId,
  }) async {}
  @override
  Future<void> finish({
    required String draftId,
    required Map<String, Object?> body,
    String? workoutId,
  }) async {
    if (failSave) throw StateError('Could not save');
    workoutsSent.add(body);
    if (offline) {
      pendingOperations.add(
        QueuedWorkoutOperation(
          sequence: 1,
          ownerUid: 'test-user',
          operationId: 'op',
          method: 'POST',
          payload: {},
          queuedAt: DateTime.utc(2026),
          attemptCount: 0,
        ),
      );
    }
  }
}

Future<_WorkoutRepo> _mount(
  WidgetTester t, {
  GymViaPalette palette = GymViaPalette.electricMint,
  Brightness mode = Brightness.dark,
  double scale = 1.0,
  double width = 390,
}) async {
  t.view.physicalSize = Size(width, 800);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  late _WorkoutRepo repo;
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        inMemoryWorkoutDatabaseOverride(),
        useImperialUnitsProvider.overrideWithValue(false),
        workoutRepositoryProvider.overrideWith(
          (ref) =>
              repo = _WorkoutRepo(ref.watch(localWorkoutRepositoryProvider)),
        ),
      ],
      child: MaterialApp(
        theme: buildGymTheme(mode, palette: palette),
        builder: (ctx, child) => MediaQuery(
          data: MediaQuery.of(ctx)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: const Scaffold(body: WorkoutScreen()),
      ),
    ),
  );
  await t.pumpAndSettle();
  return repo;
}

Finder byKey(String v) => find.byKey(Key(v));
Future<void> tap(WidgetTester t, String key) async {
  final f = byKey(key);
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> start(WidgetTester t) async {
  await tap(t, 'workout-hub-library');
  expect(find.text('No programs yet'), findsOneWidget);
  await tap(t, 'workout-library-templates');
  await tap(t, 'start-program-Total Strength');
}

void main() {
  testWidgets(
    'Hub -> Library -> live workout: edit real sets, record lifts, pause/skip rest, celebrate exactly one offline save',
    (t) async {
      final repo = await _mount(t);
      repo.offline = true;
      await start(t);
      expect(find.text('0/3 sets'), findsOneWidget);
      final initial = t.widget<GimoMascotView>(find.byType(GimoMascotView));
      expect(initial.flexSignal, 0);
      expect(initial.heavyPrSignal, 0);
      await tap(t, 'set-0-0-weight-plus'); // 42.5 kg vs a previous 40 kg
      await tap(t, 'set-0-0-reps-minus'); // 9 reps
      await tap(t, 'set-0-0-check');
      expect(find.text('1/3 sets'), findsOneWidget);
      expect(find.text('382.5 kg·reps'), findsOneWidget);
      expect(find.text('PR WEIGHT!'), findsOneWidget);
      final mascot = t.widget<GimoMascotView>(find.byType(GimoMascotView));
      expect(
        (mascot.flexSignal, mascot.heavyPrSignal, mascot.pose),
        (1, 1, GimoPose.rest),
      );
      expect(
        t.widget<RiveRestTimerCard>(find.byType(RiveRestTimerCard)).state,
        RiveRestTimerState.active,
      );
      await tap(t, 'rest-pause');
      expect(
        t.widget<RiveRestTimerCard>(find.byType(RiveRestTimerCard)).state,
        RiveRestTimerState.paused,
      );
      await tap(t, 'rest-extend');
      expect(
        t
            .widget<RiveRestTimerCard>(find.byType(RiveRestTimerCard))
            .totalSeconds,
        24,
      );
      await tap(t, 'rest-pause');
      await tap(t, 'rest-skip');
      expect(
        t.widget<RiveRestTimerCard>(find.byType(RiveRestTimerCard)).state,
        RiveRestTimerState.done,
      );
      await tap(t, 'log-set');
      expect(find.text('2/3 sets'), findsOneWidget);
      expect(
        t.widget<GimoMascotView>(find.byType(GimoMascotView)).flexSignal,
        2,
      );
      await tap(t, 'finish-workout');
      expect(repo.workoutsSent, hasLength(1));
      expect(repo.workoutsSent.single['sets'], [
        {'exerciseId': 'barbell-bench-press', 'repetitions': 9, 'loadKg': 42.5},
        {
          'exerciseId': 'barbell-bench-press',
          'repetitions': 10,
          'loadKg': 40.0,
        },
      ]);
      expect(find.byType(RiveCelebrationOverlay), findsOneWidget);
      expect(find.text('2/3 sets · 782.5 kg·reps'), findsOneWidget);
      expect(find.text('+ 50 session XP'), findsOneWidget);
      expect(find.text('1 weight PR'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(RiveCelebrationOverlay),
          matching: find.text('Saved locally. Sync pending.'),
        ),
        findsOneWidget,
      );
      await tap(t, 'dismiss-workout-summary');
      expect(find.byType(RiveCelebrationOverlay), findsNothing);
      expect(repo.workoutsSent, hasLength(1));
      // The saved 42.5 kg is still queued. A second 42.5 kg set cannot
      // earn a second PR against the server's stale 40 kg history.
      await tap(t, 'workout-back-to-hub');
      await start(t);
      await tap(t, 'set-0-0-weight-plus');
      await tap(t, 'set-0-0-check');
      expect(find.text('PR WEIGHT!'), findsNothing);
      await tap(t, 'finish-workout');
      expect(find.text('PR history unavailable'), findsOneWidget);
      await tap(t, 'dismiss-workout-summary');
    },
  );

  testWidgets(
    'missing sets or an actual save failure never present the celebration',
    (t) async {
      final repo = await _mount(t);
      repo.failSave = true;
      await start(t);
      await tap(t, 'finish-workout');
      expect(find.byType(RiveCelebrationOverlay), findsNothing);
      await tap(t, 'set-0-0-check');
      await tap(t, 'finish-workout');
      expect(find.byType(RiveCelebrationOverlay), findsNothing);
      expect(repo.workoutsSent, isEmpty);
      expect(find.text('Could not save locally. Retry.'), findsOneWidget);
      repo.failSave = false;
      repo.delayedRefresh = Completer();
      await tap(t, 'finish-workout');
      expect(find.byType(RiveCelebrationOverlay), findsOneWidget);
      expect(repo.delayedRefresh!.isCompleted, isFalse);
      repo.delayedRefresh!.complete([]);
      await tap(t, 'dismiss-workout-summary');
    },
  );

  for (final palette in GymViaPalette.values) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'Workout entrances: ${palette.name} ${brightness.name}, 320dp and 200% text',
        (t) async {
          await _mount(
            t,
            palette: palette,
            mode: brightness,
            scale: 2,
            width: 320,
          );
          final card = byKey('workout-hub-log');
          expect(t.widget<GymViaCard>(card).highlighted, isTrue);
          await tap(t, 'workout-hub-library');
          final segment = byKey('workout-library-templates');
          expect(t.getSize(segment).height, greaterThanOrEqualTo(48));
          expect(find.byType(GymViaSegmentedPill<bool>), findsOneWidget);
          await tap(t, 'workout-library-templates');
          await tap(t, 'start-program-Total Strength');
          for (final key in [
            'timer-toggle',
            'finish-workout',
            'set-0-0-check',
            'set-0-0-reps-plus',
            'set-0-0-weight-minus',
          ]) {
            final s = t.getSize(byKey(key));
            expect(s.width, greaterThanOrEqualTo(48), reason: key);
            expect(s.height, greaterThanOrEqualTo(48), reason: key);
          }
          await tap(t, 'set-0-0-check');
          await tap(t, 'finish-workout');
          expect(find.text('1/3 sets · 400 kg·reps'), findsOneWidget);
          await tap(t, 'dismiss-workout-summary');
          // Layout assertions remain uncaught, so Flutter reports the originating widget.
        },
      );
    }
  }
}
