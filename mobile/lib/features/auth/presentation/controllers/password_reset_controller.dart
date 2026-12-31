import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth_providers.dart';
import '../../domain/auth_models.dart';

@immutable
class PasswordResetState {
  const PasswordResetState({
    this.loading = false,
    this.errorMessage,
    this.cooldownSeconds = 0,
    this.resentSuccess = false,
  });

  final bool loading;
  final String? errorMessage;
  final int cooldownSeconds;
  final bool resentSuccess;

  bool get canSend => !loading && cooldownSeconds <= 0;

  PasswordResetState copyWith({
    bool? loading,
    String? errorMessage,
    bool clearError = false,
    int? cooldownSeconds,
    bool? resentSuccess,
  }) {
    return PasswordResetState(
      loading: loading ?? this.loading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      cooldownSeconds: cooldownSeconds ?? this.cooldownSeconds,
      resentSuccess: resentSuccess ?? this.resentSuccess,
    );
  }
}

final passwordResetClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

class PasswordResetController extends Notifier<PasswordResetState> {
  PasswordResetController(this._rawEmail);

  final String _rawEmail;
  late final String _email = _rawEmail.trim().toLowerCase();
  Timer? _timer;
  Timer? _successTimer;
  bool _disposed = false;

  @override
  PasswordResetState build() {
    ref.onDispose(() {
      _disposed = true;
      _timer?.cancel();
      _successTimer?.cancel();
    });

    final store = ref.read(passwordResetCooldownStoreProvider);
    final cachedDeadline = store.deadlineFor(_email);
    final initialSeconds = _secondsUntil(cachedDeadline);
    if (initialSeconds > 0 && cachedDeadline != null) {
      Future<void>.microtask(() => _startCountdown(cachedDeadline));
    } else {
      unawaited(_hydratePersistedDeadline(store.hydrate()));
    }

    return PasswordResetState(cooldownSeconds: initialSeconds);
  }

  Future<void> _hydratePersistedDeadline(Future<void> hydration) async {
    await hydration;
    if (_disposed) {
      return;
    }
    final deadline = ref
        .read(passwordResetCooldownStoreProvider)
        .deadlineFor(_email);
    if (deadline != null && _secondsUntil(deadline) > 0) {
      _startCountdown(deadline);
    }
  }

  int _secondsUntil(DateTime? deadline) {
    if (deadline == null) {
      return 0;
    }
    final now = ref.read(passwordResetClockProvider)();
    final milliseconds = deadline.difference(now).inMilliseconds;
    if (milliseconds <= 0) {
      return 0;
    }
    return (milliseconds / 1000).ceil();
  }

  void _startCountdown(DateTime deadline) {
    if (_disposed) {
      return;
    }
    _timer?.cancel();
    final initial = _secondsUntil(deadline);
    state = state.copyWith(cooldownSeconds: initial);
    if (initial <= 0) {
      return;
    }
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_disposed) {
        timer.cancel();
        return;
      }
      final remaining = _secondsUntil(deadline);
      state = state.copyWith(cooldownSeconds: remaining);
      if (remaining <= 0) {
        timer.cancel();
      }
    });
  }

  void clearError() {
    if (state.errorMessage == null) {
      return;
    }
    state = state.copyWith(clearError: true);
  }

  Future<bool> send({bool showResentSuccess = false}) async {
    if (_email.isEmpty) {
      state = state.copyWith(errorMessage: 'Enter your email address.');
      return false;
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email)) {
      state = state.copyWith(errorMessage: 'Enter a valid email address.');
      return false;
    }
    if (!state.canSend) {
      return false;
    }

    state = state.copyWith(
      loading: true,
      clearError: true,
      resentSuccess: false,
    );

    try {
      final deadline = await ref
          .read(authRepositoryProvider)
          .sendPasswordResetEmail(email: _email);
      await ref.read(passwordResetCooldownStoreProvider).save(_email, deadline);
      if (_disposed) {
        return true;
      }
      state = state.copyWith(loading: false, resentSuccess: showResentSuccess);
      _startCountdown(deadline);
      if (showResentSuccess) {
        _successTimer?.cancel();
        _successTimer = Timer(const Duration(seconds: 3), () {
          if (!_disposed) {
            state = state.copyWith(resentSuccess: false);
          }
        });
      }
      return true;
    } on AuthFailure catch (error) {
      if (!_disposed) {
        state = state.copyWith(loading: false, errorMessage: error.message);
      }
      return false;
    } catch (_) {
      if (!_disposed) {
        state = state.copyWith(
          loading: false,
          errorMessage:
              'Could not send password reset email. Please try again.',
        );
      }
      return false;
    }
  }
}

final passwordResetControllerProvider = NotifierProvider.autoDispose
    .family<PasswordResetController, PasswordResetState, String>(
      PasswordResetController.new,
    );

String formatCooldownLabel(int cooldownSeconds) {
  final total = cooldownSeconds < 0 ? 0 : cooldownSeconds;
  final minutes = total ~/ 60;
  final seconds = (total % 60).toString().padLeft(2, '0');
  return 'Resend in $minutes:$seconds';
}
