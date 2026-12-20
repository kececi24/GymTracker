import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/features/plan/domain/plan_models.dart';
import 'package:gymtracker/features/plan/presentation/controllers/plan_controller.dart';
import 'package:gymtracker/features/workouts/domain/training_programs.dart';

import 'support/test_harness.dart';

void main() {
  final day = DateTime(2026, 12, 20);

  test(
    'an unavailable version is looked up once and its sessions stay visible',
    () async {
      final repository = _RecordingPlanRepository()
        ..scheduledSessions = [
          ScheduledSession(
            id: 'first',
            localStart: day.add(const Duration(hours: 9)),
            programVersionId: 'missing',
          ),
          ScheduledSession(
            id: 'second',
            localStart: day.add(const Duration(hours: 18)),
            programVersionId: 'missing',
          ),
        ];
      final controller = PlanController(
        repository,
        () async => const PlanPreferences(
          timezone: 'Europe/Istanbul',
          remindersEnabled: false,
          reminderLeadMinutes: 60,
        ),
        day,
      );
      addTearDown(controller.dispose);

      expect(await controller.refresh(), isTrue);
      expect(repository.versionRequests, ['missing']);
      expect(controller.sessionsOn(day), repository.scheduledSessions);
      expect(controller.previewFor(repository.scheduledSessions.first), isNull);
      expect(controller.trainingCountOn(day), 2);
      expect(controller.preferences.timezone, 'Europe/Istanbul');
      expect(controller.preferences.defaultReminderLeadMinutes, 0);
    },
  );

  test(
    'a slower refresh cannot overwrite a more recent calendar load',
    () async {
      final repository = _DelayedPlanRepository();
      final controller = PlanController(
        repository,
        () async => const PlanPreferences(),
        day,
      );
      addTearDown(controller.dispose);

      final olderLoad = controller.refresh();
      await Future<void>.delayed(Duration.zero);
      final january = DateTime.utc(2027, 1, 1);
      final newerLoad = controller.refresh(date: january);
      await Future<void>.delayed(Duration.zero);
      expect(repository.windows, [
        (DateTime.utc(2026, 11, 24), DateTime.utc(2027, 2)),
        (DateTime.utc(2026, 12, 25), DateTime.utc(2027, 3)),
      ]);

      final current = ScheduledSession(id: 'current', localStart: january);
      repository.pendingLoads.last.complete([current]);
      expect(await newerLoad, isTrue);
      repository.pendingLoads.first.completeError(StateError('older request'));
      expect(await olderLoad, isFalse);
      expect(controller.selectedDate, january);
      expect(controller.sessionsOn(january), [current]);
      expect(controller.loading, isFalse);
      expect(controller.loadFailed, isFalse);
    },
  );

  test(
    'a failed reminder registration keeps the saved session and reloads',
    () async {
      final repository = _RecordingPlanRepository();
      final controller = PlanController(
        repository,
        () async => const PlanPreferences(),
        day,
      );
      addTearDown(controller.dispose);
      final start = DateTime(2027, 1, 5, 18);

      final result = await controller.save(
        ScheduleInput(
          localStart: start,
          versionId: 'saved-version',
          reminderMinutes: 15,
        ),
      );

      expect(result?.result, PlanSaveResult.reminderRegistrationFailed);
      expect(repository.writes, ['create', 'register']);
      expect(controller.selectedDate, DateTime.utc(2027, 1, 5));
      expect(controller.sessionsOn(start).single.reminderLeadMinutes, 15);
      expect(controller.loadFailed, isFalse);
    },
  );
}

class _RecordingPlanRepository extends FakePlanRepository {
  final versionRequests = <String>[];
  final writes = <String>[];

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
    writes.add('create');
    scheduledSessions = [
      ScheduledSession(
        id: 'saved',
        localStart: localStart,
        programVersionId: versionId,
        reminderLeadMinutes: reminderMinutes,
      ),
    ];
    return localStart;
  }

  @override
  Future<bool> registerReminders() async {
    writes.add('register');
    throw StateError('notifications unavailable');
  }
}

class _DelayedPlanRepository extends FakePlanRepository {
  final windows = <(DateTime, DateTime)>[];
  final pendingLoads = <Completer<List<ScheduledSession>>>[];

  @override
  Future<List<ScheduledSession>> sessions(DateTime from, DateTime to) {
    windows.add((from, to));
    final pending = Completer<List<ScheduledSession>>();
    pendingLoads.add(pending);
    return pending.future;
  }
}
