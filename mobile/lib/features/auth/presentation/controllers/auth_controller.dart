import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/notifications/device_push_service.dart';
import '../../../../core/sync/workout_sync_service.dart';
import '../../auth_providers.dart';
import '../../domain/auth_models.dart';

enum AuthStatus { unknown, signedOut, authenticating, signedIn }

@immutable
class AuthState {
  const AuthState({
    this.status = AuthStatus.signedOut,
    this.uid,
    this.email,
    this.displayName,
    this.isNewAccount = false,
    this.emailVerified = true,
    this.requiresPasswordForDeletion = true,
    this.errorMessage,
  });

  final AuthStatus status;
  final String? uid;
  final String? email;
  final String? displayName;
  final bool isNewAccount;
  final bool emailVerified;
  final bool requiresPasswordForDeletion;
  final String? errorMessage;

  bool get isSignedIn => status == AuthStatus.signedIn;
  bool get isBusy => status == AuthStatus.authenticating;
  bool get isInitializing => status == AuthStatus.unknown;
  bool get requiresEmailVerification => isSignedIn && !emailVerified;
}

class AuthController extends Notifier<AuthState> {
  String? _lastSyncedUid;
  String? _deletedUid;
  bool _actionInFlight = false;

  @override
  AuthState build() {
    final repository = ref.watch(authRepositoryProvider);
    final subscription = repository.authStateChanges().listen(
      (user) {
        if (!_actionInFlight) {
          _applyUser(user);
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        if (!_actionInFlight) {
          _handleUserSession(null);
          state = const AuthState(
            errorMessage:
                'Could not restore your session. Please sign in again.',
          );
        }
      },
    );
    ref.onDispose(subscription.cancel);
    return const AuthState(status: AuthStatus.unknown);
  }

  Future<bool> signIn({required String email, required String password}) {
    return _run(
      () => ref
          .read(authRepositoryProvider)
          .signInWithEmail(email: email, password: password),
    );
  }

  Future<bool> register({
    required String displayName,
    required String email,
    required String password,
  }) {
    return _run(
      () => ref
          .read(authRepositoryProvider)
          .registerWithEmail(
            displayName: displayName,
            email: email,
            password: password,
          ),
    );
  }

  Future<bool> signInWithGoogle() {
    return _run(() => ref.read(authRepositoryProvider).signInWithGoogle());
  }

  Future<bool> checkEmailVerified() async {
    final uid = state.uid;
    final reloaded = await ref.read(authRepositoryProvider).reloadCurrentUser();
    if (_actionInFlight || state.uid != uid) {
      return false;
    }
    if (reloaded == null || reloaded.emailVerified) {
      _applyUser(reloaded);
      return state.isSignedIn;
    }
    return false;
  }

  Future<void> resendEmailVerification() {
    return ref.read(authRepositoryProvider).sendEmailVerification();
  }

  /// Defers repository events while credentials or the session are changing.
  bool beginSessionTransition() {
    if (_actionInFlight) {
      return false;
    }
    _actionInFlight = true;
    return true;
  }

  /// Reconciles the session after a coordinated account operation.
  void finishSessionTransition({bool signedOut = false, String? deletedUid}) {
    _actionInFlight = false;
    _deletedUid = deletedUid ?? _deletedUid;
    _applyUser(signedOut ? null : ref.read(authRepositoryProvider).currentUser);
  }

  void markOnboardingCompleted() {
    if (!state.isNewAccount) {
      return;
    }
    state = AuthState(
      status: state.status,
      uid: state.uid,
      email: state.email,
      displayName: state.displayName,
      emailVerified: state.emailVerified,
      requiresPasswordForDeletion: state.requiresPasswordForDeletion,
      errorMessage: state.errorMessage,
    );
  }

  Future<bool> _run(Future<AuthUser> Function() action) async {
    if (!beginSessionTransition()) {
      return false;
    }
    state = const AuthState(status: AuthStatus.authenticating);
    try {
      _applyUser(await action());
      return state.isSignedIn;
    } on AuthCancelled {
      state = const AuthState();
      return false;
    } on AuthFailure catch (error) {
      state = AuthState(errorMessage: error.message);
      return false;
    } catch (_) {
      state = const AuthState(
        errorMessage: 'Something went wrong. Please try again.',
      );
      return false;
    } finally {
      _actionInFlight = false;
    }
  }

  void _applyUser(AuthUser? user) {
    if (user != null && user.uid == _deletedUid) {
      // The server may have erased this account while the SDK session persists.
      user = null;
    }
    state = user == null
        ? const AuthState()
        : AuthState(
            status: AuthStatus.signedIn,
            uid: user.uid,
            email: user.email,
            displayName: user.displayName,
            isNewAccount:
                user.isNewUser || (state.uid == user.uid && state.isNewAccount),
            emailVerified: user.emailVerified,
            requiresPasswordForDeletion: user.requiresPasswordForDeletion,
          );
    _handleUserSession(user);
  }

  void _handleUserSession(AuthUser? user) {
    final uid = user != null && user.emailVerified ? user.uid : null;
    unawaited(ref.read(workoutSyncServiceProvider).setActiveUser(uid));
    if (_lastSyncedUid != uid) {
      _lastSyncedUid = uid;
      if (uid != null) {
        unawaited(ref.read(devicePushServiceProvider).syncIfAuthorized());
      }
    }
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);
