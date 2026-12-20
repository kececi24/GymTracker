import 'dart:async';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/storage/local_workout_repository.dart';
import 'package:gymtracker/core/storage/workout_database.dart';
import 'package:gymtracker/core/sync/workout_sync_service.dart';
import 'package:gymtracker/features/home/presentation/home_controller.dart';
import 'package:gymtracker/features/progress/domain/home_summary_models.dart';
import 'package:gymtracker/features/progress/domain/progress_models.dart';

import 'support/home_fixtures.dart';
import 'support/test_harness.dart';

void main() {
  late _ProgressRepository progress;
  late FakeProfileRepository profile;
  late _WorkoutRepository workouts;
  late HomeController controller;

  setUp(() {
    final database = WorkoutDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    progress = _ProgressRepository();
    profile = FakeProfileRepository();
    workouts = _WorkoutRepository(LocalWorkoutRepository(database));
    controller = HomeController(progress, profile, workouts);
    addTearDown(controller.dispose);
  });

  Future<void> signIn() async {
    controller.setAccount('user-a');
    await Future<void>.delayed(Duration.zero);
  }

  test(
    'failed automatic sync still loads summary, profile, and queue',
    () async {
      workouts.runSync = (_) async => throw StateError('Offline');

      await signIn();

      expect(controller.summary, same(sampleHomeSummary));
      expect(controller.profileName, 'Ahmet');
      expect(workouts.pendingLoads, 1);
    },
  );

  test('only a missing summary falls back to the current-week map', () async {
    progress.summaryErrorStatus = 404;
    await signIn();
    expect(controller.summaryUnavailable, isTrue);
    expect(controller.bodyMapUnavailable, isFalse);
    expect(controller.bodyMap, same(sampleRestingMap));
    expect(progress.mapLoads, 1);

    progress.failBodyMap = true;
    await controller.refresh();
    expect(controller.bodyMapUnavailable, isTrue);
    expect(controller.bodyMap, isNull);

    progress.summaryErrorStatus = 503;
    await controller.refresh();
    expect(controller.bodyMapUnavailable, isTrue);
    expect(progress.mapLoads, 2);
  });

  test('older refresh results cannot overwrite a newer summary', () async {
    await signIn();
    final previousRequest = Completer<HomeSummaryData>();
    progress.loadSummary = () => previousRequest.future;
    final olderRefresh = controller.refresh();
    await Future<void>.delayed(Duration.zero);

    progress.loadSummary = () async => throw StateError('Unavailable');
    await controller.refresh();
    expect(controller.summaryUnavailable, isTrue);

    previousRequest.complete(sampleHomeSummary);
    await olderRefresh;
    expect(controller.summary, isNull);
    expect(controller.summaryUnavailable, isTrue);
  });

  test(
    'manual sync is single-flight and refreshes after failure and success',
    () async {
      await signIn();
      final manual = Completer<void>();
      workouts.runSync = (isManual) async {
        if (isManual) await manual.future;
      };
      final results = <HomeActionResult>[];
      final attempt = controller.syncNow(onResult: results.add);
      expect(controller.syncing, isTrue);
      await controller.syncNow(onResult: results.add);

      manual.completeError(StateError('Offline'));
      await attempt;
      expect(controller.syncing, isFalse);
      expect(results, [HomeActionResult.failed]);
      expect(workouts.syncModes, [false, true, false]);

      workouts.runSync = null;
      await controller.syncNow(onResult: results.add);
      expect(results, [HomeActionResult.failed, HomeActionResult.succeeded]);
      expect(workouts.syncModes, [false, true, false, true, false]);
    },
  );

  test(
    'invitation failure clears busy state and successful retry refreshes',
    () async {
      await signIn();
      final response = Completer<void>();
      progress.reply = () => response.future;
      final results = <HomeActionResult>[];
      final failed = controller.respondToInvitation(
        'inv-1',
        'accepted',
        onResult: results.add,
      );
      expect(controller.respondingInvitationId, 'inv-1');
      await controller.respondToInvitation(
        'inv-2',
        'declined',
        onResult: results.add,
      );

      response.completeError(StateError('Unavailable'));
      await failed;
      expect(controller.respondingInvitationId, isNull);
      expect(results, [HomeActionResult.failed]);
      expect(progress.summaryLoads, 1);

      progress.reply = null;
      await controller.respondToInvitation(
        'inv-1',
        'declined',
        onResult: results.add,
      );
      expect(progress.invitationResponses, [('inv-1', 'declined')]);
      expect(results, [HomeActionResult.failed, HomeActionResult.succeeded]);
      expect(progress.summaryLoads, 2);
    },
  );

  test(
    'account change discards old action, map, queue, and refresh results',
    () async {
      await signIn();
      final response = Completer<void>();
      final map = Completer<BodyMapData>();
      final summary = Completer<HomeSummaryData>();
      final sync = Completer<void>();
      progress.reply = () => response.future;
      progress.loadMap = () => map.future;
      progress.loadSummary = () => summary.future;
      workouts.runSync = (isManual) async {
        if (isManual) await sync.future;
      };
      final results = <HomeActionResult>[];
      final account = controller.accountGeneration;
      final oldMap = controller.loadBodyMap(account);
      final oldRefresh = controller.refresh();
      final oldSync = controller.syncNow(onResult: results.add);
      final oldInvitation = controller.respondToInvitation(
        'inv-1',
        'accepted',
        onResult: results.add,
      );
      await Future<void>.delayed(Duration.zero);

      progress.loadSummary = () async => throw StateError('Start fresh');
      profile.profile = const {'displayName': 'Deniz'};
      controller.setAccount('user-b');
      expect(controller.pendingSyncCount, 0);
      expect(controller.syncing, isFalse);
      expect(controller.respondingInvitationId, isNull);
      controller.updateSyncState(
        null,
        const WorkoutSyncState(activeUid: 'user-a', pendingCount: 5),
      );
      expect(controller.pendingSyncCount, 0);

      response.complete();
      map.complete(sampleActiveMap);
      summary.complete(sampleHomeSummary);
      sync.complete();
      await Future.wait([oldRefresh, oldSync, oldInvitation]);
      expect(await oldMap, isNull);
      controller.applyBodyMap(account, sampleActiveMap);
      expect(results, isEmpty);
      expect(controller.bodyMap, isNull);
      expect(controller.summary, isNull);
      expect(controller.profileName, 'Deniz');
    },
  );

  test('sync revision refreshes the signed-in dashboard', () async {
    await signIn();
    controller.updateSyncState(
      const WorkoutSyncState(activeUid: 'user-a'),
      const WorkoutSyncState(activeUid: 'user-a', syncedRevision: 1),
    );
    await Future<void>.delayed(Duration.zero);
    expect(progress.summaryLoads, 2);
  });
}

class _ProgressRepository extends FakeProgressRepository {
  _ProgressRepository()
    : super(summary: sampleHomeSummary, bodyMap: sampleRestingMap);

  int summaryLoads = 0;
  int mapLoads = 0;
  int? summaryErrorStatus;
  Future<HomeSummaryData> Function()? loadSummary;
  Future<BodyMapData> Function()? loadMap;
  Future<void> Function()? reply;

  @override
  Future<HomeSummaryData> homeSummary() async {
    summaryLoads++;
    final status = summaryErrorStatus;
    if (status != null) {
      final request = RequestOptions();
      throw DioException.badResponse(
        statusCode: status,
        requestOptions: request,
        response: Response<void>(requestOptions: request, statusCode: status),
      );
    }
    return loadSummary?.call() ?? super.homeSummary();
  }

  @override
  Future<BodyMapData> currentWeekBodyMap() {
    mapLoads++;
    return loadMap?.call() ?? super.currentWeekBodyMap();
  }

  @override
  Future<void> respondToInvitation(String invitationId, String decision) async {
    await reply?.call();
    await super.respondToInvitation(invitationId, decision);
  }
}

class _WorkoutRepository extends FakeWorkoutRepository {
  _WorkoutRepository(super.local);

  final syncModes = <bool>[];
  int pendingLoads = 0;
  Future<void> Function(bool manual)? runSync;

  @override
  Future<void> sync({bool manual = false}) async {
    syncModes.add(manual);
    await runSync?.call(manual);
  }

  @override
  Future<List<QueuedWorkoutOperation>> pending() {
    pendingLoads++;
    return super.pending();
  }
}
