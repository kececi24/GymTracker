import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../api/api_client.dart';

/// Persists a stable RFC 4122 v4 UUID for this app installation so device
/// registration (`PUT /api/devices/{deviceId}`) and sign-out unregistration
/// (`DELETE /api/devices/{deviceId}`) target the same resource across restarts.
class DeviceIdStore {
  DeviceIdStore({
    Future<String?> Function()? readPersisted,
    Future<void> Function(String id)? writePersisted,
    String Function()? generateId,
  }) : _readPersisted = readPersisted ?? _defaultRead,
       _writePersisted = writePersisted ?? _defaultWrite,
       _generateId = generateId ?? generateUuidV4;

  static final RegExp _uuidPattern = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  final Future<String?> Function() _readPersisted;
  final Future<void> Function(String id) _writePersisted;
  final String Function() _generateId;

  String? _cachedId;

  Future<String?> readIfExists() async {
    if (_cachedId != null) {
      return _cachedId;
    }
    try {
      final stored = (await _readPersisted())?.trim();
      if (stored != null && _uuidPattern.hasMatch(stored)) {
        _cachedId = stored;
        return stored;
      }
    } catch (_) {
      // Fall back to in-memory only when file storage is unavailable.
    }
    return null;
  }

  Future<String> getOrCreate() async {
    final existing = await readIfExists();
    if (existing != null) {
      return existing;
    }
    final created = _generateId();
    _cachedId = created;
    try {
      await _writePersisted(created);
    } catch (_) {
      // Keep the generated ID in memory even if disk persistence is unavailable.
    }
    return created;
  }

  static String generateUuidV4() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;

    String hex(int start, int end) => bytes
        .sublist(start, end)
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();

    return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
  }

  static Future<File?> _storageFile() async {
    if (kIsWeb) {
      return null;
    }
    final directory = await getApplicationSupportDirectory();
    return File(
      '${directory.path}${Platform.pathSeparator}gymtracker_device_id',
    );
  }

  static Future<String?> _defaultRead() async {
    final file = await _storageFile();
    if (file == null || !await file.exists()) {
      return null;
    }
    return file.readAsString();
  }

  static Future<void> _defaultWrite(String id) async {
    final file = await _storageFile();
    if (file == null) {
      return;
    }
    await file.writeAsString(id, flush: true);
  }
}

/// Thin abstraction over `FirebaseMessaging` so push lifecycle behavior can be
/// tested cleanly without initializing native Firebase plugins.
abstract interface class DevicePushGateway {
  Future<bool> isSupported();

  Future<AuthorizationStatus> getAuthorizationStatus();

  Future<AuthorizationStatus> requestPermission();

  Stream<String> get onRegistered;

  Future<void> register();

  Future<void> unregister();
}

class FirebaseDevicePushGateway implements DevicePushGateway {
  FirebaseDevicePushGateway();

  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  StreamController<String>? _registeredController;
  StreamSubscription<String>? _tokenRefreshSub;

  StreamController<String> _ensureController() {
    return _registeredController ??= StreamController<String>.broadcast(
      onListen: () {
        _tokenRefreshSub ??= _messaging.onTokenRefresh.listen(
          (token) {
            final controller = _registeredController;
            if (controller != null && !controller.isClosed) {
              controller.add(token);
            }
          },
          onError: (Object error, StackTrace stackTrace) {
            final controller = _registeredController;
            if (controller != null && !controller.isClosed) {
              controller.addError(error, stackTrace);
            }
          },
        );
      },
      onCancel: () {
        final sub = _tokenRefreshSub;
        _tokenRefreshSub = null;
        if (sub != null) {
          unawaited(sub.cancel());
        }
      },
    );
  }

  @override
  Future<bool> isSupported() => _messaging.isSupported();

  @override
  Future<AuthorizationStatus> getAuthorizationStatus() async {
    final settings = await _messaging.getNotificationSettings();
    return settings.authorizationStatus;
  }

  @override
  Future<AuthorizationStatus> requestPermission() async {
    final settings = await _messaging.requestPermission();
    return settings.authorizationStatus;
  }

  @override
  Stream<String> get onRegistered => _ensureController().stream;

  @override
  Future<void> register() async {
    final token = await _messaging.getToken();
    final trimmed = token?.trim() ?? '';
    final controller = _registeredController;
    if (trimmed.isNotEmpty && controller != null && !controller.isClosed) {
      controller.add(trimmed);
    }
  }

  @override
  Future<void> unregister() => _messaging.deleteToken();

  void dispose() {
    final sub = _tokenRefreshSub;
    _tokenRefreshSub = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    final controller = _registeredController;
    _registeredController = null;
    if (controller != null && !controller.isClosed) {
      unawaited(controller.close());
    }
  }
}

final deviceIdStoreProvider = Provider<DeviceIdStore>((ref) => DeviceIdStore());

final devicePushGatewayProvider = Provider<DevicePushGateway>((ref) {
  final gateway = FirebaseDevicePushGateway();
  ref.onDispose(gateway.dispose);
  return gateway;
});

final devicePushServiceProvider = Provider<DevicePushService>((ref) {
  final service = DevicePushService(
    client: ref.watch(apiClientProvider),
    deviceIdStore: ref.watch(deviceIdStoreProvider),
    gateway: ref.watch(devicePushGatewayProvider),
  );
  ref.onDispose(service.dispose);
  return service;
});

class DevicePushService {
  DevicePushService({
    required this.client,
    required this.deviceIdStore,
    required this.gateway,
    Future<String?> Function()? getAuthToken,
    String? platform,
  }) : _getAuthToken = getAuthToken ?? _defaultGetAuthToken,
       _platform = platform ?? _detectPlatform();

  final Dio client;
  final DeviceIdStore deviceIdStore;
  final DevicePushGateway gateway;
  final Future<String?> Function() _getAuthToken;
  final String _platform;

  StreamSubscription<void>? _registrationSubscription;
  Completer<void>? _pendingRegistration;
  Future<bool>? _registrationInFlight;

  Future<Options> _authOptions({Duration? timeout}) async {
    final token = await _getAuthToken();
    if (token == null || token.isEmpty) {
      throw StateError('Sign in to manage workout reminders.');
    }
    return Options(
      headers: {'Authorization': 'Bearer $token'},
      sendTimeout: timeout,
      receiveTimeout: timeout,
    );
  }

  Future<bool> _isReminderServiceAvailable() async {
    final availability = await client.get<Map<String, dynamic>>(
      '/api/devices/reminders/available',
      options: await _authOptions(timeout: const Duration(seconds: 5)),
    );
    return availability.data?['available'] == true;
  }

  bool _isAuthorized(AuthorizationStatus status) =>
      status == AuthorizationStatus.authorized ||
      status == AuthorizationStatus.provisional;

  void _ensureRegistrationListener() {
    _registrationSubscription ??= gateway.onRegistered
        .where((token) => token.trim().isNotEmpty)
        .asyncMap(upsertDeviceToken)
        .listen(
          (_) {
            final pending = _pendingRegistration;
            if (pending != null && !pending.isCompleted) pending.complete();
          },
          onError: (Object error, StackTrace stackTrace) {
            final pending = _pendingRegistration;
            if (pending != null && !pending.isCompleted) {
              pending.completeError(error, stackTrace);
            }
            // Startup refreshes are best-effort when there is no pending request.
          },
        );
  }

  /// Explicitly requests notification permission and registers this device.
  Future<bool> registerReminders() =>
      _registrationInFlight ??= _registerReminders().whenComplete(() {
        _registrationInFlight = null;
      });

  Future<bool> _registerReminders() async {
    if (!await _isReminderServiceAvailable()) {
      return false;
    }
    if (!await gateway.isSupported()) {
      return false;
    }
    final status = await gateway.requestPermission();
    if (!_isAuthorized(status)) {
      return false;
    }
    final pending = Completer<void>();
    _pendingRegistration = pending;
    try {
      _ensureRegistrationListener();
      await Future.wait<void>([
        pending.future,
        Future<void>.sync(gateway.register),
      ], eagerError: true).timeout(const Duration(seconds: 15));
      return true;
    } finally {
      _pendingRegistration = null;
    }
  }

  /// Best-effort sync called on app launch and sign-in.
  ///
  /// Only refreshes the device registration if notification permission is
  /// already granted (never shows an unsolicited permission dialog) and listens
  /// to `onRegistered` so token rotations stay synced with the backend.
  Future<void> syncIfAuthorized() async {
    try {
      final authToken = await _getAuthToken();
      if (authToken == null || authToken.isEmpty) {
        return;
      }
      if (!await gateway.isSupported()) {
        return;
      }
      final status = await gateway.getAuthorizationStatus();
      if (!_isAuthorized(status)) {
        return;
      }
      if (!await _isReminderServiceAvailable()) {
        return;
      }
      _ensureRegistrationListener();
      await gateway.register();
    } catch (_) {
      // Best-effort startup sync; never interrupt launch or sign-in when offline.
    }
  }

  Future<void> upsertDeviceToken(String token) async {
    final deviceId = await deviceIdStore.getOrCreate();
    await client.put<void>(
      '/api/devices/$deviceId',
      data: {'token': token, 'platform': _platform},
      options: await _authOptions(),
    );
  }

  /// Best-effort unregistration called immediately before clearing the Firebase
  /// auth session on sign-out. Never throws or blocks sign-out when offline.
  Future<void> unregisterOnSignOut() async {
    final subscription = _registrationSubscription;
    _registrationSubscription = null;
    if (subscription != null) {
      unawaited(subscription.cancel());
    }

    try {
      final deviceId = await deviceIdStore.readIfExists();
      if (deviceId != null) {
        final authToken = await _getAuthToken();
        if (authToken != null && authToken.isEmpty == false) {
          await client.delete<void>(
            '/api/devices/$deviceId',
            options: Options(
              headers: {'Authorization': 'Bearer $authToken'},
              sendTimeout: const Duration(seconds: 5),
              receiveTimeout: const Duration(seconds: 5),
            ),
          );
        }
      }
    } catch (_) {
      // Best-effort: sign-out must always proceed even when offline.
    }

    try {
      if (await gateway.isSupported()) {
        await gateway.unregister();
      }
    } catch (_) {
      // Best-effort local FCM unregistration.
    }
  }

  void dispose() {
    final subscription = _registrationSubscription;
    _registrationSubscription = null;
    if (subscription != null) {
      unawaited(subscription.cancel());
    }
  }

  static Future<String?> _defaultGetAuthToken() async {
    return FirebaseAuth.instance.currentUser?.getIdToken();
  }

  static String _detectPlatform() {
    if (kIsWeb) {
      return 'web';
    }
    return switch (defaultTargetPlatform) {
      TargetPlatform.iOS => 'ios',
      _ => 'android',
    };
  }
}
