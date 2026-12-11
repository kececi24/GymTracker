import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/notifications/device_push_service.dart';
import '../../core/storage/local_workout_repository.dart';
import '../../core/sync/workout_sync_service.dart';
import '../onboarding/data/onboarding_draft_store.dart';
import 'auth_repository.dart';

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
    this.errorMessage,
  });

  final AuthStatus status;
  final String? uid;
  final String? email;
  final String? displayName;
  final bool isNewAccount;
  final bool emailVerified;
  final String? errorMessage;

  bool get isSignedIn => status == AuthStatus.signedIn;
  bool get isBusy => status == AuthStatus.authenticating;
  bool get isInitializing => status == AuthStatus.unknown;
  bool get requiresEmailVerification => isSignedIn && !emailVerified;
}

class AuthController extends Notifier<AuthState> {
  String? _lastSyncedUid;
  bool _actionInFlight = false;

  @override
  AuthState build() {
    final repository = ref.watch(authRepositoryProvider);
    final subscription = repository.authStateChanges().listen(
      (user) {
        if (_actionInFlight) {
          return;
        }
        state = _stateFor(user);
        _handleUserSession(user);
      },
      onError: (Object error, StackTrace stackTrace) {
        _lastSyncedUid = null;
        unawaited(ref.read(workoutSyncServiceProvider).setActiveUser(null));
        state = const AuthState(
          errorMessage: 'Could not restore your session. Please sign in again.',
        );
      },
    );

    ref.onDispose(subscription.cancel);
    return const AuthState(status: AuthStatus.unknown);
  }

  void _handleUserSession(AuthUser? user) {
    if (user == null || !user.emailVerified) {
      unawaited(ref.read(workoutSyncServiceProvider).setActiveUser(null));
      _lastSyncedUid = null;
      return;
    }
    unawaited(ref.read(workoutSyncServiceProvider).setActiveUser(user.uid));
    if (_lastSyncedUid == user.uid) {
      return;
    }
    _lastSyncedUid = user.uid;
    unawaited(ref.read(devicePushServiceProvider).syncIfAuthorized());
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
    final reloaded = await ref.read(authRepositoryProvider).reloadCurrentUser();
    if (reloaded == null) {
      _lastSyncedUid = null;
      state = const AuthState();
      return false;
    }

    if (reloaded.emailVerified) {
      final updatedUser = AuthUser(
        uid: reloaded.uid,
        email: reloaded.email,
        displayName: reloaded.displayName,
        isNewUser: state.isNewAccount,
        emailVerified: true,
      );
      state = _stateFor(updatedUser);
      _handleUserSession(updatedUser);
      return true;
    }

    return false;
  }

  Future<void> resendEmailVerification() {
    return ref.read(authRepositoryProvider).sendEmailVerification();
  }

  Future<DateTime> sendPasswordResetEmail({required String email}) {
    return ref
        .read(authRepositoryProvider)
        .sendPasswordResetEmail(email: email);
  }

  Future<bool> signOut() async {
    final previous = state;
    try {
      final uid =
          previous.uid ?? ref.read(authRepositoryProvider).currentUser?.uid;
      await ref.read(workoutSyncServiceProvider).setActiveUser(null);
      await ref.read(devicePushServiceProvider).unregisterOnSignOut();
      if (uid != null) {
        await ref.read(localWorkoutRepositoryProvider).clearAccountData(uid);
        await ref.read(onboardingDraftStoreProvider).clear(uid);
      }
      await ref.read(authRepositoryProvider).signOut();
      _lastSyncedUid = null;
      state = const AuthState();
      return true;
    } catch (_) {
      state = AuthState(
        status: previous.status,
        uid: previous.uid,
        email: previous.email,
        displayName: previous.displayName,
        isNewAccount: previous.isNewAccount,
        emailVerified: previous.emailVerified,
        errorMessage: 'Sign-out failed. Please try again.',
      );
      return false;
    }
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
      isNewAccount: false,
      emailVerified: state.emailVerified,
      errorMessage: state.errorMessage,
    );
  }

  Future<bool> _run(Future<AuthUser> Function() action) async {
    _actionInFlight = true;
    state = const AuthState(status: AuthStatus.authenticating);

    try {
      final user = await action();
      _actionInFlight = false;
      state = _stateFor(user);
      _handleUserSession(user);
      return true;
    } on AuthCancelled {
      _actionInFlight = false;
      state = const AuthState();
      return false;
    } on AuthFailure catch (error) {
      _actionInFlight = false;
      state = AuthState(errorMessage: error.message);
      return false;
    } catch (_) {
      _actionInFlight = false;
      state = const AuthState(
        errorMessage: 'Something went wrong. Please try again.',
      );
      return false;
    }
  }

  static AuthState _stateFor(AuthUser? user) {
    if (user == null) {
      return const AuthState();
    }

    return AuthState(
      status: AuthStatus.signedIn,
      uid: user.uid,
      email: user.email,
      displayName: user.displayName,
      isNewAccount: user.isNewUser,
      emailVerified: user.emailVerified,
    );
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);
