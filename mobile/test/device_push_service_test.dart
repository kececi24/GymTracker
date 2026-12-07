import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/notifications/device_push_service.dart';

class _RecordedRequest {
  _RecordedRequest(this.method, this.path, this.data, this.headers);

  final String method;
  final String path;
  final Object? data;
  final Map<String, dynamic> headers;
}

class _FakeHttpAdapter implements HttpClientAdapter {
  final List<_RecordedRequest> requests = [];
  bool remindersAvailable = true;
  bool failDelete = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(
      _RecordedRequest(
        options.method,
        options.path,
        options.data,
        Map<String, dynamic>.from(options.headers),
      ),
    );

    if (options.path == '/api/devices/reminders/available') {
      return ResponseBody.fromString(
        jsonEncode({'available': remindersAvailable}),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }

    if (options.method == 'DELETE' && failDelete) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'offline',
      );
    }

    return ResponseBody.fromString('', 204);
  }

  @override
  void close({bool force = false}) {}
}

class _FakePushGateway implements DevicePushGateway {
  _FakePushGateway({
    this.supported = true,
    this.authorizationStatus = AuthorizationStatus.notDetermined,
    this.requestedPermissionStatus = AuthorizationStatus.authorized,
    this.tokenOnRegister = 'fcm-token-1',
  });

  bool supported;
  AuthorizationStatus authorizationStatus;
  AuthorizationStatus requestedPermissionStatus;
  String? tokenOnRegister;

  int requestPermissionCalls = 0;
  int registerCalls = 0;
  int unregisterCalls = 0;

  final StreamController<String> _registeredController =
      StreamController<String>.broadcast();

  void emitToken(String token) => _registeredController.add(token);

  Future<void> close() => _registeredController.close();

  @override
  Future<bool> isSupported() async => supported;

  @override
  Future<AuthorizationStatus> getAuthorizationStatus() async =>
      authorizationStatus;

  @override
  Future<AuthorizationStatus> requestPermission() async {
    requestPermissionCalls++;
    authorizationStatus = requestedPermissionStatus;
    return requestedPermissionStatus;
  }

  @override
  Stream<String> get onRegistered => _registeredController.stream;

  @override
  Future<void> register() async {
    registerCalls++;
    final token = tokenOnRegister;
    if (token != null) {
      scheduleMicrotask(() => _registeredController.add(token));
    }
  }

  @override
  Future<void> unregister() async {
    unregisterCalls++;
  }
}

void main() {
  test('DeviceIdStore generates and reuses a persisted UUID v4', () async {
    String? persisted;
    final store = DeviceIdStore(
      readPersisted: () async => persisted,
      writePersisted: (id) async => persisted = id,
    );

    expect(await store.readIfExists(), isNull);
    final first = await store.getOrCreate();
    expect(persisted, first);
    expect(
      RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      ).hasMatch(first),
      isTrue,
    );

    final reloaded = DeviceIdStore(
      readPersisted: () async => persisted,
      writePersisted: (id) async => persisted = id,
    );
    expect(await reloaded.readIfExists(), first);
    expect(await reloaded.getOrCreate(), first);
  });

  test(
    'registerReminders uses PUT /api/devices/{deviceId} with platform and token',
    () async {
      final adapter = _FakeHttpAdapter();
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080'))
        ..httpClientAdapter = adapter;
      final gateway = _FakePushGateway(tokenOnRegister: 'fcm-abc-123');
      addTearDown(gateway.close);

      const deviceId = '11111111-2222-4333-8444-555555555555';
      final store = DeviceIdStore(
        readPersisted: () async => deviceId,
        writePersisted: (_) async {},
      );
      final service = DevicePushService(
        client: dio,
        deviceIdStore: store,
        gateway: gateway,
        getAuthToken: () async => 'firebase-jwt',
        platform: 'android',
      );
      addTearDown(service.dispose);

      final registered = await service.registerReminders();
      expect(registered, isTrue);
      expect(gateway.requestPermissionCalls, 1);

      final putRequests = adapter.requests
          .where((r) => r.method == 'PUT')
          .toList();
      expect(putRequests, isNotEmpty);
      expect(putRequests.first.path, '/api/devices/$deviceId');
      expect(putRequests.first.data, {
        'token': 'fcm-abc-123',
        'platform': 'android',
      });
      expect(putRequests.first.headers['Authorization'], 'Bearer firebase-jwt');

      final deniedGateway = _FakePushGateway(
        supported: true,
        requestedPermissionStatus: AuthorizationStatus.denied,
      );
      addTearDown(deniedGateway.close);
      final deniedService = DevicePushService(
        client: dio,
        deviceIdStore: store,
        gateway: deniedGateway,
        getAuthToken: () async => 'firebase-jwt',
        platform: 'android',
      );
      addTearDown(deniedService.dispose);
      expect(await deniedService.registerReminders(), isFalse);

      final unsupportedGateway = _FakePushGateway(supported: false);
      addTearDown(unsupportedGateway.close);
      final unsupportedService = DevicePushService(
        client: dio,
        deviceIdStore: store,
        gateway: unsupportedGateway,
        getAuthToken: () async => 'firebase-jwt',
        platform: 'android',
      );
      addTearDown(unsupportedService.dispose);
      expect(await unsupportedService.registerReminders(), isFalse);
    },
  );

  test(
    'syncIfAuthorized does not prompt when unauthorized and syncs rotations when authorized',
    () async {
      final adapter = _FakeHttpAdapter();
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080'))
        ..httpClientAdapter = adapter;
      final gateway = _FakePushGateway(
        authorizationStatus: AuthorizationStatus.notDetermined,
        tokenOnRegister: 'fcm-launch-token',
      );
      addTearDown(gateway.close);

      const deviceId = 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee';
      final store = DeviceIdStore(
        readPersisted: () async => deviceId,
        writePersisted: (_) async {},
      );
      final service = DevicePushService(
        client: dio,
        deviceIdStore: store,
        gateway: gateway,
        getAuthToken: () async => 'firebase-jwt',
        platform: 'android',
      );
      addTearDown(service.dispose);

      // Not yet authorized -> should neither prompt nor call PUT.
      await service.syncIfAuthorized();
      expect(gateway.requestPermissionCalls, 0);
      expect(gateway.registerCalls, 0);
      expect(adapter.requests.where((r) => r.method == 'PUT'), isEmpty);

      // Already authorized -> syncs on launch and on subsequent token rotations.
      gateway.authorizationStatus = AuthorizationStatus.authorized;
      await service.syncIfAuthorized();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      gateway.emitToken('fcm-rotated-token');
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(gateway.requestPermissionCalls, 0);
      final putTokens = adapter.requests
          .where((r) => r.method == 'PUT')
          .map((r) => (r.data as Map<String, dynamic>)['token'])
          .toList();
      expect(putTokens, containsAll(['fcm-launch-token', 'fcm-rotated-token']));
    },
  );

  test(
    'unregisterOnSignOut calls DELETE /api/devices/{deviceId} with no body and never blocks offline',
    () async {
      final adapter = _FakeHttpAdapter();
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080'))
        ..httpClientAdapter = adapter;
      final gateway = _FakePushGateway();
      addTearDown(gateway.close);

      const deviceId = '99999999-8888-4777-8666-555555555555';
      final store = DeviceIdStore(
        readPersisted: () async => deviceId,
        writePersisted: (_) async {},
      );
      final service = DevicePushService(
        client: dio,
        deviceIdStore: store,
        gateway: gateway,
        getAuthToken: () async => 'firebase-jwt',
        platform: 'android',
      );
      addTearDown(service.dispose);

      await service.unregisterOnSignOut();
      final deleteRequests = adapter.requests
          .where((r) => r.method == 'DELETE')
          .toList();
      expect(deleteRequests, hasLength(1));
      expect(deleteRequests.single.path, '/api/devices/$deviceId');
      expect(deleteRequests.single.data, isNull);
      expect(gateway.unregisterCalls, 1);

      // Offline failure must not throw or block sign-out.
      adapter.failDelete = true;
      await expectLater(service.unregisterOnSignOut(), completes);
      expect(gateway.unregisterCalls, 2);
    },
  );
}
