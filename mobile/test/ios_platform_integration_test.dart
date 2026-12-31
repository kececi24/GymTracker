import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/storage/local_workout_repository.dart';
import 'package:gymtracker/core/storage/workout_database.dart';
import 'package:gymtracker/core/sync/connectivity_monitor.dart';
import 'package:gymtracker/core/sync/workout_sync_service.dart';
import 'package:gymtracker/core/time/device_timezone.dart';
import 'package:gymtracker/features/onboarding/data/onboarding_draft_store.dart';
import 'package:gymtracker/features/onboarding/domain/onboarding_state.dart';
import 'package:gymtracker/features/onboarding/presentation/onboarding_controller.dart';
import 'package:gymtracker/features/profile/data/goals_preferences_repository.dart';
import 'package:gymtracker/features/profile/data/profile_repository.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class _FakeWorkoutSyncAdapter implements HttpClientAdapter {
  bool failNetwork = false;
  final List<Map<String, dynamic>> postedWorkouts = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (failNetwork) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'iOS offline simulation',
      );
    }
    final payload = Map<String, dynamic>.from(options.data as Map);
    postedWorkouts.add(payload);
    return ResponseBody.fromString(
      jsonEncode({
        'id': 'ios-workout-${postedWorkouts.length}',
        'performedAtUtc': payload['performedAtUtc'],
        'sets': payload['sets'],
      }),
      201,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _StubProfileRepository extends ProfileRepository {
  _StubProfileRepository() : super(Dio());

  @override
  Future<Map<String, dynamic>> completeOnboarding(
    Map<String, Object?> onboarding,
  ) async => {...onboarding, 'onboardingCompleted': true};
}

class _StubGoalsRepository extends GoalsPreferencesRepository {
  _StubGoalsRepository() : super(Dio());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    tz_data.initializeTimeZones();
  });

  group('iOS connectivity & offline sync reconnection', () {
    test('PlatformConnectivityMonitor uses native channels on iOS and reconnect drains exhausted sync queue without manual retry', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      var nativeOnline = false;
      const statusChannel = MethodChannel(
        'com.gymtracker.app/connectivity_status',
      );
      const eventChannelName = 'com.gymtracker.app/connectivity';
      const eventControlChannel = MethodChannel(eventChannelName);
      const codec = StandardMethodCodec();

      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

      messenger.setMockMethodCallHandler(statusChannel, (call) async {
        if (call.method == 'isOnline') return nativeOnline;
        return null;
      });
      messenger.setMockMethodCallHandler(eventControlChannel, (call) async {
        return null;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(statusChannel, null);
        messenger.setMockMethodCallHandler(eventControlChannel, null);
      });

      Future<void> emitIosConnectivity(bool online) async {
        nativeOnline = online;
        await messenger.handlePlatformMessage(
          eventChannelName,
          codec.encodeSuccessEnvelope(online),
          (_) {},
        );
      }

      final monitor = PlatformConnectivityMonitor();
      addTearDown(monitor.dispose);

      expect(await monitor.isOnline(), isFalse);

      final db = WorkoutDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final local = LocalWorkoutRepository(db);
      final adapter = _FakeWorkoutSyncAdapter()..failNetwork = true;
      final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com'))
        ..httpClientAdapter = adapter;

      final syncService = WorkoutSyncService(
        client: dio,
        local: local,
        connectivityMonitor: monitor,
        retryDelays: const [Duration(milliseconds: 5)],
        maxAutoRetries: 2,
        getAuthToken: ({bool forceRefresh = false}) async => 'ios-test-token',
        getCurrentUid: () => 'ios-user-1',
      );
      addTearDown(syncService.dispose);

      await syncService.setActiveUser('ios-user-1');

      // Queue a workout while iOS is offline.
      await local.enqueueWrite(
        ownerUid: 'ios-user-1',
        method: 'POST',
        payload: {
          'performedAtUtc': '2026-04-10T21:15:00Z',
          'programVersionId': null,
          'sets': [
            {
              'exerciseId': 'barbell-bench-press',
              'repetitions': 8,
              'loadKg': 80,
            },
          ],
        },
      );

      // Simulate transient failures exhausting the automatic retry budget.
      await emitIosConnectivity(true);
      for (
        var i = 0;
        i < 40 && syncService.state.retryExhaustedCount == 0;
        i++
      ) {
        await syncService.sync(ownerUid: 'ios-user-1');
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }

      expect(syncService.state.pendingCount, 1);
      expect(syncService.state.retryExhaustedCount, 1);
      expect(adapter.postedWorkouts, isEmpty);

      // Drop offline then reconnect on iOS: reconnect handler must reset
      // exhausted retries and drain the queue automatically without manual retry.
      await emitIosConnectivity(false);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      adapter.failNetwork = false;
      final drainedFuture = syncService.stateStream.firstWhere(
        (state) => state.syncedRevision > 0 && state.pendingCount == 0,
      );
      await emitIosConnectivity(true);

      final drainedState = await drainedFuture.timeout(
        const Duration(seconds: 3),
      );

      expect(adapter.postedWorkouts, hasLength(1));
      expect(drainedState.pendingCount, 0);
      expect(drainedState.retryExhaustedCount, 0);
      expect(await local.pendingWritesFor('ios-user-1'), isEmpty);
    });
  });

  group('iOS timezone & midnight date boundary', () {
    test('readDeviceTimezone reads IANA timezone on iOS, onboarding submits it, and 00:15 Istanbul groups on the Istanbul calendar day', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      const tzChannel = MethodChannel('com.gymtracker.app/device_timezone');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(tzChannel, (call) async {
        if (call.method == 'getTimeZone') return 'Europe/Istanbul';
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(tzChannel, null));

      final detectedTz = await readDeviceTimezone();
      expect(detectedTz, 'Europe/Istanbul');

      // First-time iOS user whose server profile starts with default UTC.
      final controller = OnboardingController(
        initialState: OnboardingState.fromInitialProfile(
          uid: 'ios-tz-user',
          initialProfile: const {
            'displayName': 'Efe',
            'displayTimezone': 'UTC',
          },
          fallbackDisplayName: 'Efe',
          currentTheme: ThemeMode.dark,
          localeCountryCode: 'TR',
        ),
        draftStore: OnboardingDraftStore(
          readRaw: (_) async => null,
          writeRaw: (_, _) async {},
          deleteRaw: (_) async {},
        ),
        profileRepository: _StubProfileRepository(),
        goalsPreferencesRepository: _StubGoalsRepository(),
        readDeviceTimezone: readDeviceTimezone,
        onThemePreview: (_) {},
        useFrameNavigationLock: false,
      );
      addTearDown(controller.dispose);

      await controller.syncDeviceTimezone();
      expect(controller.state.displayTimezone, 'Europe/Istanbul');
      expect(
        controller.state.toOnboardingPayload()['displayTimezone'],
        'Europe/Istanbul',
      );

      // Midnight date-boundary check: 21:15 UTC on Apr 10 is 00:15 Apr 11 in Istanbul.
      final performedAtUtc = DateTime.utc(2026, 4, 10, 21, 15);
      final istanbul = tz.getLocation(controller.state.displayTimezone);
      final localInIstanbul = tz.TZDateTime.from(performedAtUtc, istanbul);

      expect(performedAtUtc.day, 10); // Wrong day if left in UTC
      expect(localInIstanbul.year, 2026);
      expect(localInIstanbul.month, 4);
      expect(localInIstanbul.day, 11);
      expect(localInIstanbul.hour, 0);
      expect(localInIstanbul.minute, 15);
    });
  });

  group('iOS Runner static configuration invariants', () {
    test('Info.plist, Runner.entitlements, GoogleSignIn.xcconfig, and CI Firebase options declare required iOS integration keys', () {
      final infoPlist = File('ios/Runner/Info.plist').readAsStringSync();
      expect(infoPlist, contains('<key>GIDClientID</key>'));
      expect(infoPlist, contains(r'$(GOOGLE_IOS_CLIENT_ID)'));
      expect(infoPlist, contains('<key>CFBundleURLTypes</key>'));
      expect(infoPlist, contains(r'$(GOOGLE_REVERSED_CLIENT_ID)'));
      expect(infoPlist, contains('<key>UIBackgroundModes</key>'));
      expect(infoPlist, contains('<string>remote-notification</string>'));

      final entitlements = File('ios/Runner/Runner.entitlements')
          .readAsStringSync();
      expect(entitlements, contains('<key>aps-environment</key>'));

      final pbxproj = File('ios/Runner.xcodeproj/project.pbxproj')
          .readAsStringSync();
      expect(
        pbxproj,
        contains('CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements;'),
      );
      expect(pbxproj, contains('com.apple.Push'));

      final xcconfig = File('ios/Flutter/GoogleSignIn.xcconfig')
          .readAsStringSync();
      expect(xcconfig, contains('GOOGLE_IOS_CLIENT_ID='));
      expect(xcconfig, contains('GOOGLE_REVERSED_CLIENT_ID='));
      expect(xcconfig, contains('#include? "GoogleSignIn.local.xcconfig"'));

      final ciFirebase = File('tool/firebase/firebase_options.ci.dart')
          .readAsStringSync();
      expect(ciFirebase, contains('case TargetPlatform.iOS:'));
      expect(ciFirebase, contains('return ios;'));
      expect(ciFirebase, contains("iosBundleId: 'com.gymtracker.app'"));
    });
  });
}
