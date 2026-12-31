import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Abstraction over platform network connectivity state so client sync and
/// reconnection behavior can be tested deterministically without native plugins.
abstract interface class ConnectivityMonitor {
  /// Broadcast stream emitting `true` when network connectivity becomes
  /// available and `false` when connectivity is lost.
  Stream<bool> get onConnectivityChanged;

  /// Returns whether network connectivity is currently available.
  Future<bool> isOnline();

  void dispose();
}

class PlatformConnectivityMonitor implements ConnectivityMonitor {
  PlatformConnectivityMonitor({
    EventChannel? eventChannel,
    MethodChannel? methodChannel,
    bool? usePlatformChannels,
  }) : _eventChannel =
           eventChannel ??
           const EventChannel('com.gymtracker.app/connectivity'),
       _methodChannel =
           methodChannel ??
           const MethodChannel('com.gymtracker.app/connectivity_status'),
       _usePlatformChannels =
           usePlatformChannels ??
           (!kIsWeb &&
               (defaultTargetPlatform == TargetPlatform.android ||
                   defaultTargetPlatform == TargetPlatform.iOS)) {
    _startListening();
  }

  final EventChannel _eventChannel;
  final MethodChannel _methodChannel;
  final bool _usePlatformChannels;

  final StreamController<bool> _controller = StreamController<bool>.broadcast();
  StreamSubscription<dynamic>? _subscription;
  bool? _lastKnownOnline;
  bool _disposed = false;

  @override
  Stream<bool> get onConnectivityChanged => _controller.stream;

  void _startListening() {
    if (!_usePlatformChannels) return;
    try {
      _subscription = _eventChannel.receiveBroadcastStream().listen(
        (dynamic event) {
          if (_disposed || event is! bool) return;
          if (_lastKnownOnline == event) return;
          _lastKnownOnline = event;
          _controller.add(event);
        },
        onError: (Object _) {
          // Ignore platform channel errors and fall back to explicit checks.
        },
      );
    } on MissingPluginException {
      // Unsupported platform or unit test environment without native channel.
    } on PlatformException {
      // Fall back to explicit status checks.
    }
  }

  @override
  Future<bool> isOnline() async {
    if (!_usePlatformChannels) {
      return _lastKnownOnline ?? true;
    }
    try {
      final result = await _methodChannel.invokeMethod<bool>('isOnline');
      if (result != null) {
        _lastKnownOnline = result;
        return result;
      }
    } on MissingPluginException {
      // Unsupported platform or test environment without native handler.
    } on PlatformException {
      // Fall back to last known connectivity state.
    }
    return _lastKnownOnline ?? true;
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    final sub = _subscription;
    _subscription = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    unawaited(_controller.close());
  }
}

final connectivityMonitorProvider = Provider<ConnectivityMonitor>((ref) {
  final monitor = PlatformConnectivityMonitor();
  ref.onDispose(monitor.dispose);
  return monitor;
});
