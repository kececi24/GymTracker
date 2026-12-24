import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import '../storage/local_workout_repository.dart';
import 'connectivity_monitor.dart';

enum WorkoutSyncStatus { idle, syncing, offline, error }

@immutable
class WorkoutSyncState {
  const WorkoutSyncState({
    this.status = WorkoutSyncStatus.idle,
    this.isOnline = true,
    this.pendingCount = 0,
    this.retryExhaustedCount = 0,
    this.lastSyncedAt,
    this.lastError,
    this.syncedRevision = 0,
    this.activeUid,
  });

  final WorkoutSyncStatus status;
  final bool isOnline;
  final int pendingCount;
  final int retryExhaustedCount;
  final DateTime? lastSyncedAt;
  final String? lastError;
  final int syncedRevision;
  final String? activeUid;

  bool get isSyncing => status == WorkoutSyncStatus.syncing;
  bool get hasPending => pendingCount > 0;

  WorkoutSyncState copyWith({
    WorkoutSyncStatus? status,
    bool? isOnline,
    int? pendingCount,
    int? retryExhaustedCount,
    DateTime? lastSyncedAt,
    String? lastError,
    bool clearLastError = false,
    int? syncedRevision,
    String? activeUid,
    bool clearActiveUid = false,
  }) => WorkoutSyncState(
    status: status ?? this.status,
    isOnline: isOnline ?? this.isOnline,
    pendingCount: pendingCount ?? this.pendingCount,
    retryExhaustedCount: retryExhaustedCount ?? this.retryExhaustedCount,
    lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    lastError: clearLastError ? null : (lastError ?? this.lastError),
    syncedRevision: syncedRevision ?? this.syncedRevision,
    activeUid: clearActiveUid ? null : (activeUid ?? this.activeUid),
  );
}

@immutable
class SyncRunResult {
  const SyncRunResult({
    this.attempted = 0,
    this.succeeded = 0,
    this.failed = 0,
    this.remaining = 0,
    this.skippedOffline = false,
    this.retryExhausted = false,
    this.lastError,
  });

  final int attempted;
  final int succeeded;
  final int failed;
  final int remaining;
  final bool skippedOffline;
  final bool retryExhausted;
  final String? lastError;
}

class _PendingRerun {
  _PendingRerun({
    required this.ownerUid,
    required this.manual,
    required this.resetTransientRetries,
  });

  String ownerUid;
  bool manual;
  bool resetTransientRetries;
  final Completer<SyncRunResult> completer = Completer<SyncRunResult>();
}

class _AuthUnavailableException implements Exception {
  const _AuthUnavailableException();
}

/// Manages ordered, idempotent replay of queued workout writes (`POST` and
/// `PUT`) with connectivity monitoring, reconnection replay, single-flight
/// serialization, and bounded transient retries.
class WorkoutSyncService {
  WorkoutSyncService({
    required this.client,
    required this.local,
    required this.connectivityMonitor,
    this.maxAutoRetries = defaultMaxAutoRetries,
    this.retryDelays = defaultRetryDelays,
    Future<String?> Function({bool forceRefresh})? getAuthToken,
    String? Function()? getCurrentUid,
    DateTime Function()? now,
  }) : _getAuthToken = getAuthToken ?? _defaultGetAuthToken,
       _getCurrentUid = getCurrentUid ?? _defaultGetCurrentUid,
       _now = now ?? DateTime.now {
    _connectivitySubscription = connectivityMonitor.onConnectivityChanged
        .listen(_handleConnectivityChanged, onError: (Object _) {});
  }

  static const int defaultMaxAutoRetries = 5;
  static const List<Duration> defaultRetryDelays = [
    Duration(seconds: 2),
    Duration(seconds: 4),
    Duration(seconds: 8),
    Duration(seconds: 16),
  ];

  final Dio client;
  final LocalWorkoutRepository local;
  final ConnectivityMonitor connectivityMonitor;
  final int maxAutoRetries;
  final List<Duration> retryDelays;
  final Future<String?> Function({bool forceRefresh}) _getAuthToken;
  final String? Function() _getCurrentUid;
  final DateTime Function() _now;

  final StreamController<WorkoutSyncState> _stateController =
      StreamController<WorkoutSyncState>.broadcast();

  WorkoutSyncState _state = const WorkoutSyncState();
  StreamSubscription<bool>? _connectivitySubscription;
  Timer? _retryTimer;
  Future<SyncRunResult>? _inFlightSync;
  _PendingRerun? _pendingRerun;
  String? _activeUid;
  bool _isOnline = true;
  bool _disposed = false;

  WorkoutSyncState get state => _state;
  Stream<WorkoutSyncState> get stateStream => _stateController.stream;

  void _emit(WorkoutSyncState next) {
    if (_disposed) return;
    _state = next;
    _stateController.add(next);
  }

  /// Updates the active signed-in user. On sign-in or app restart, loads the
  /// user's persisted queue count and triggers ordered replay. On sign-out,
  /// cancels any scheduled retry timer and resets in-memory sync state.
  Future<void> setActiveUser(String? uid) async {
    if (_disposed) return;
    final normalized = uid?.trim();
    final nextUid = (normalized == null || normalized.isEmpty)
        ? null
        : normalized;

    if (nextUid == _activeUid) {
      if (nextUid != null) {
        await refreshPendingState(ownerUid: nextUid);
      }
      return;
    }

    _cancelRetryTimer();
    _activeUid = nextUid;

    if (nextUid == null) {
      _emit(
        WorkoutSyncState(
          status: WorkoutSyncStatus.idle,
          isOnline: _isOnline,
          syncedRevision: _state.syncedRevision,
        ),
      );
      return;
    }

    _emit(
      _state.copyWith(
        activeUid: nextUid,
        status: WorkoutSyncStatus.idle,
        clearLastError: true,
      ),
    );
    await refreshPendingState(ownerUid: nextUid);
    unawaited(sync(ownerUid: nextUid));
  }

  /// Called when the application returns to the foreground.
  Future<SyncRunResult> onAppResumed() async {
    if (_disposed) return const SyncRunResult();
    final owner = _activeUid ?? _getCurrentUid();
    if (owner == null || owner.trim().isEmpty) {
      return const SyncRunResult();
    }
    final wasOffline = !_isOnline;
    final online = await connectivityMonitor.isOnline();
    _isOnline = online;
    if (!online) {
      await refreshPendingState(ownerUid: owner);
      return SyncRunResult(
        remaining: _state.pendingCount,
        skippedOffline: true,
      );
    }
    return sync(ownerUid: owner, resetTransientRetries: wasOffline);
  }

  /// Refreshes pending/exhausted counts from the local SQLite queue without
  /// issuing network requests.
  Future<void> refreshPendingState({String? ownerUid}) async {
    if (_disposed) return;
    final owner = ownerUid ?? _activeUid ?? _getCurrentUid();
    if (owner == null || owner.trim().isEmpty) return;
    final pending = await local.pendingWritesFor(owner);
    if (_disposed || (_activeUid != null && _activeUid != owner)) return;

    final exhaustedCount = _countExhausted(pending);
    final headError = pending.isEmpty ? null : pending.first.lastError;
    final status = _state.isSyncing
        ? WorkoutSyncStatus.syncing
        : !_isOnline && pending.isNotEmpty
        ? WorkoutSyncStatus.offline
        : pending.isEmpty
        ? WorkoutSyncStatus.idle
        : headError != null
        ? WorkoutSyncStatus.error
        : WorkoutSyncStatus.idle;

    _emit(
      _state.copyWith(
        activeUid: owner,
        isOnline: _isOnline,
        status: status,
        pendingCount: pending.length,
        retryExhaustedCount: exhaustedCount,
        lastError: headError,
        clearLastError: headError == null,
      ),
    );
  }

  void _handleConnectivityChanged(bool online) {
    if (_disposed) return;
    final wasOffline = !_isOnline;
    _isOnline = online;

    if (!online) {
      _cancelRetryTimer();
      _emit(
        _state.copyWith(
          isOnline: false,
          status: _state.pendingCount > 0
              ? WorkoutSyncStatus.offline
              : WorkoutSyncStatus.idle,
        ),
      );
      return;
    }

    _emit(
      _state.copyWith(
        isOnline: true,
        status: _state.status == WorkoutSyncStatus.offline
            ? WorkoutSyncStatus.idle
            : _state.status,
      ),
    );

    final owner = _activeUid ?? _getCurrentUid();
    if (owner != null && owner.trim().isNotEmpty) {
      unawaited(sync(ownerUid: owner, resetTransientRetries: wasOffline));
    }
  }

  /// Replays queued workout writes for [ownerUid] in strict FIFO order.
  ///
  /// Concurrent calls are serialized so operations are never sent out of order.
  /// When [manual] is `true`, the automatic retry cap is bypassed for this run
  /// so the user can explicitly retry failed items. When [resetTransientRetries]
  /// is `true` (e.g., on an offline-to-online reconnect transition), retry
  /// counts for transient failures are reset to give the new connection a fresh
  /// bounded retry window.
  Future<SyncRunResult> sync({
    String? ownerUid,
    bool manual = false,
    bool resetTransientRetries = false,
  }) {
    if (_disposed) return Future.value(const SyncRunResult());
    final owner = ownerUid ?? _activeUid ?? _getCurrentUid();
    if (owner == null || owner.trim().isEmpty) {
      return Future.value(const SyncRunResult());
    }

    if (_inFlightSync != null) {
      final pending = _pendingRerun;
      if (pending != null) {
        pending.ownerUid = owner;
        pending.manual = pending.manual || manual;
        pending.resetTransientRetries =
            pending.resetTransientRetries || resetTransientRetries;
        return pending.completer.future;
      }
      final created = _PendingRerun(
        ownerUid: owner,
        manual: manual,
        resetTransientRetries: resetTransientRetries,
      );
      _pendingRerun = created;
      return created.completer.future;
    }

    final future = _executeSync(
      owner,
      manual: manual,
      resetTransientRetries: resetTransientRetries,
    );
    _inFlightSync = future;
    future.whenComplete(() {
      _inFlightSync = null;
      final next = _pendingRerun;
      _pendingRerun = null;
      if (next == null) return;
      if (_disposed) {
        next.completer.complete(const SyncRunResult());
        return;
      }
      unawaited(
        sync(
              ownerUid: next.ownerUid,
              manual: next.manual,
              resetTransientRetries: next.resetTransientRetries,
            )
            .then(next.completer.complete)
            .catchError(next.completer.completeError),
      );
    });
    return future;
  }

  Future<SyncRunResult> _executeSync(
    String owner, {
    required bool manual,
    required bool resetTransientRetries,
  }) async {
    _cancelRetryTimer();

    var pending = await local.pendingWritesFor(owner);
    if (_disposed || (_activeUid != null && _activeUid != owner)) {
      return const SyncRunResult();
    }

    if (pending.isEmpty) {
      _emit(
        _state.copyWith(
          activeUid: owner,
          isOnline: _isOnline,
          status: WorkoutSyncStatus.idle,
          pendingCount: 0,
          retryExhaustedCount: 0,
          clearLastError: true,
        ),
      );
      return const SyncRunResult();
    }

    if (resetTransientRetries) {
      final retryableIds = pending
          .where(
            (op) => op.attemptCount > 0 && !isPermanentErrorText(op.lastError),
          )
          .map((op) => op.operationId)
          .toList();
      if (retryableIds.isNotEmpty) {
        await local.resetAttempts(ownerUid: owner, operationIds: retryableIds);
        pending = await local.pendingWritesFor(owner);
      }
    }

    if (!manual) {
      final online = await connectivityMonitor.isOnline();
      _isOnline = online;
      if (!online) {
        _emit(
          _state.copyWith(
            activeUid: owner,
            isOnline: false,
            status: WorkoutSyncStatus.offline,
            pendingCount: pending.length,
            retryExhaustedCount: _countExhausted(pending),
            lastError: pending.first.lastError,
            clearLastError: pending.first.lastError == null,
          ),
        );
        return SyncRunResult(remaining: pending.length, skippedOffline: true);
      }
    }

    _emit(
      _state.copyWith(
        activeUid: owner,
        isOnline: _isOnline,
        status: WorkoutSyncStatus.syncing,
        pendingCount: pending.length,
        retryExhaustedCount: _countExhausted(pending),
      ),
    );

    var attempted = 0;
    var succeeded = 0;
    var failed = 0;
    var retryExhausted = false;
    String? lastError;
    int? scheduleBackoffAttempt;

    final batch = Queue.of(pending);
    while (batch.isNotEmpty) {
      final operation = batch.removeFirst();
      if (_disposed || (_activeUid != null && _activeUid != owner)) {
        break;
      }

      if (!manual && isPermanentErrorText(operation.lastError)) {
        retryExhausted = true;
        lastError = operation.lastError;
        break;
      }

      if (!manual && operation.attemptCount >= maxAutoRetries) {
        retryExhausted = true;
        lastError = operation.lastError;
        break;
      }

      attempted++;
      try {
        final createdId = await _sendOperation(operation);
        if (_disposed || (_activeUid != null && _activeUid != owner)) {
          break;
        }
        if (createdId != null) {
          final changed = await local.acknowledgeCreate(operation, createdId);
          if (changed > 0) {
            batch
              ..clear()
              ..addAll(await local.pendingWritesFor(owner));
          }
        } else {
          await local.deleteQueuedWrite(
            ownerUid: owner,
            operationId: operation.operationId,
          );
        }
        succeeded++;
      } on DioException catch (error) {
        failed++;
        final transient = isTransientDioError(error);
        final errorText = formatDioError(error);
        lastError = errorText;
        await local.recordFailedAttempt(
          ownerUid: owner,
          operationId: operation.operationId,
          error: errorText,
        );
        final nextAttempts = operation.attemptCount + 1;
        if (!transient || nextAttempts >= maxAutoRetries) {
          retryExhausted = true;
        } else if (!manual) {
          scheduleBackoffAttempt = nextAttempts;
        }
        break;
      } on _AuthUnavailableException {
        failed++;
        const errorText = 'Sign in required to sync';
        lastError = errorText;
        await local.recordFailedAttempt(
          ownerUid: owner,
          operationId: operation.operationId,
          error: errorText,
        );
        final nextAttempts = operation.attemptCount + 1;
        if (nextAttempts >= maxAutoRetries) {
          retryExhausted = true;
        } else if (!manual) {
          scheduleBackoffAttempt = nextAttempts;
        }
        break;
      } catch (_) {
        failed++;
        const errorText = 'Connection unavailable';
        lastError = errorText;
        await local.recordFailedAttempt(
          ownerUid: owner,
          operationId: operation.operationId,
          error: errorText,
        );
        final nextAttempts = operation.attemptCount + 1;
        if (nextAttempts >= maxAutoRetries) {
          retryExhausted = true;
        } else if (!manual) {
          scheduleBackoffAttempt = nextAttempts;
        }
        break;
      }
    }

    if (_disposed || (_activeUid != null && _activeUid != owner)) {
      return SyncRunResult(
        attempted: attempted,
        succeeded: succeeded,
        failed: failed,
      );
    }

    if (succeeded > 0) {
      _isOnline = true;
    }

    final remaining = await local.pendingWritesFor(owner);
    final exhaustedCount = _countExhausted(remaining);
    final nextRevision = succeeded > 0
        ? _state.syncedRevision + 1
        : _state.syncedRevision;
    final nextLastSyncedAt = succeeded > 0
        ? _now().toUtc()
        : _state.lastSyncedAt;

    final nextStatus = !_isOnline && remaining.isNotEmpty
        ? WorkoutSyncStatus.offline
        : remaining.isEmpty
        ? WorkoutSyncStatus.idle
        : (lastError != null || exhaustedCount > 0)
        ? WorkoutSyncStatus.error
        : WorkoutSyncStatus.idle;

    _emit(
      _state.copyWith(
        activeUid: owner,
        isOnline: _isOnline,
        status: nextStatus,
        pendingCount: remaining.length,
        retryExhaustedCount: exhaustedCount,
        lastSyncedAt: nextLastSyncedAt,
        lastError: remaining.isEmpty
            ? null
            : (lastError ?? remaining.first.lastError),
        clearLastError: remaining.isEmpty,
        syncedRevision: nextRevision,
      ),
    );

    if (scheduleBackoffAttempt != null &&
        remaining.isNotEmpty &&
        _isOnline &&
        retryDelays.isNotEmpty) {
      _scheduleRetry(owner, scheduleBackoffAttempt);
    }

    return SyncRunResult(
      attempted: attempted,
      succeeded: succeeded,
      failed: failed,
      remaining: remaining.length,
      retryExhausted: retryExhausted || exhaustedCount > 0,
      lastError: remaining.isEmpty
          ? null
          : (lastError ?? remaining.first.lastError),
    );
  }

  Future<String?> _sendOperation(QueuedWorkoutOperation operation) async {
    final token = await _getAuthToken(forceRefresh: false);
    if (token == null || token.isEmpty) {
      throw const _AuthUnavailableException();
    }

    try {
      return await _dispatchRequest(operation, token);
    } on DioException catch (error) {
      if (error.response?.statusCode != 401) rethrow;
      final refreshed = await _getAuthToken(forceRefresh: true);
      if (refreshed == null || refreshed.isEmpty) rethrow;
      return _dispatchRequest(operation, refreshed);
    }
  }

  Future<String?> _dispatchRequest(
    QueuedWorkoutOperation operation,
    String token,
  ) async {
    if (_disposed || _getCurrentUid() != operation.ownerUid) {
      throw const _AuthUnavailableException();
    }
    final options = Options(headers: {'Authorization': 'Bearer $token'});
    if (operation.method == 'POST') {
      final response = await client.post<Map<String, dynamic>>(
        '/api/workouts',
        data: operation.payload,
        options: options,
      );
      final id = response.data?['id'];
      if (id is! String || id.isEmpty) {
        throw const FormatException('Created workout ID missing.');
      }
      return id;
    }

    final target = operation.workoutId;
    if (target == null || target.trim().isEmpty) {
      throw StateError('Missing workout ID for queued write.');
    }
    final path = '/api/workouts/${Uri.encodeComponent(target)}';
    switch (operation.method) {
      case 'PUT':
        await client.put<Map<String, dynamic>>(
          path,
          data: operation.payload,
          options: options,
        );
      case 'DELETE':
        await client.delete<void>(
          path,
          data: operation.payload,
          options: options,
        );
      default:
        throw StateError(
          'Unsupported queued workout write: ${operation.method}',
        );
    }
    return null;
  }

  void _scheduleRetry(String owner, int failedAttemptCount) {
    _cancelRetryTimer();
    final delayIndex = math.min(
      math.max(0, failedAttemptCount - 1),
      retryDelays.length - 1,
    );
    _retryTimer = Timer(retryDelays[delayIndex], () {
      _retryTimer = null;
      if (_disposed || !_isOnline) return;
      if (_activeUid != null && _activeUid != owner) return;
      unawaited(sync(ownerUid: owner));
    });
  }

  void _cancelRetryTimer() {
    _retryTimer?.cancel();
    _retryTimer = null;
  }

  int _countExhausted(List<QueuedWorkoutOperation> pending) => pending
      .where(
        (op) =>
            op.attemptCount >= maxAutoRetries ||
            isPermanentErrorText(op.lastError),
      )
      .length;

  static bool isTransientDioError(DioException error) {
    final statusCode = error.response?.statusCode;
    if (statusCode == null) return true;
    return statusCode == 401 ||
        statusCode == 408 ||
        statusCode == 429 ||
        statusCode >= 500;
  }

  static bool isPermanentErrorText(String? errorText) {
    if (errorText == null) return false;
    final match = RegExp(r'\b(400|403|404|409|422)\b').firstMatch(errorText);
    return match != null;
  }

  static String formatDioError(DioException error) {
    final statusCode = error.response?.statusCode;
    if (statusCode != null) {
      return 'HTTP $statusCode';
    }
    return switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout => 'Request timed out',
      _ => 'Connection unavailable',
    };
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _cancelRetryTimer();
    final sub = _connectivitySubscription;
    _connectivitySubscription = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    unawaited(_stateController.close());
  }

  static Future<String?> _defaultGetAuthToken({bool forceRefresh = false}) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return Future.value(null);
    return user.getIdToken(forceRefresh);
  }

  static String? _defaultGetCurrentUid() =>
      FirebaseAuth.instance.currentUser?.uid;
}

final workoutSyncServiceProvider = Provider<WorkoutSyncService>((ref) {
  final service = WorkoutSyncService(
    client: ref.watch(apiClientProvider),
    local: ref.watch(localWorkoutRepositoryProvider),
    connectivityMonitor: ref.watch(connectivityMonitorProvider),
  );
  ref.onDispose(service.dispose);
  return service;
});

class WorkoutSyncStateNotifier extends Notifier<WorkoutSyncState> {
  @override
  WorkoutSyncState build() {
    final service = ref.watch(workoutSyncServiceProvider);
    final subscription = service.stateStream.listen((next) {
      state = next;
    });
    ref.onDispose(subscription.cancel);
    return service.state;
  }
}

final workoutSyncStateProvider =
    NotifierProvider<WorkoutSyncStateNotifier, WorkoutSyncState>(
      WorkoutSyncStateNotifier.new,
    );
