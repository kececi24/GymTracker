import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth_dependencies.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/failures/auth_failure.dart';
import '../state/auth_state.dart';
import 'auth_error_message.dart';

class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    final repository = ref.watch(authRepositoryProvider);
    final subscription = repository.authStateChanges().listen(
      (user) => state = _stateFor(user),
      onError: (Object error, StackTrace stackTrace) {
        state = const AuthState(
          errorMessage: 'Could not restore your session. Please sign in again.',
        );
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

  Future<bool> signOut() async {
    if (state.isBusy) return false;

    final previous = state;
    try {
      await ref.read(authRepositoryProvider).signOut();
      state = const AuthState();
      return true;
    } catch (_) {
      state = AuthState(
        status: previous.status,
        uid: previous.uid,
        email: previous.email,
        displayName: previous.displayName,
        errorMessage: 'Sign-out failed. Please try again.',
      );
      return false;
    }
  }

  Future<bool> _run(Future<AuthUser> Function() action) async {
    if (state.isBusy) return false;

    state = const AuthState(status: AuthStatus.authenticating);

    try {
      final user = await action();
      state = _stateFor(user);
      return true;
    } on AuthFailure catch (error) {
      if (error.type == AuthFailureType.cancelled) {
        state = const AuthState();
      } else {
        state = AuthState(errorMessage: messageForAuthFailure(error.type));
      }
      return false;
    } catch (_) {
      state = const AuthState(
        errorMessage: 'Something went wrong. Please try again.',
      );
      return false;
    }
  }

  static AuthState _stateFor(AuthUser? user) {
    if (user == null) return const AuthState();

    return AuthState(
      status: AuthStatus.signedIn,
      uid: user.uid,
      email: user.email,
      displayName: user.displayName,
    );
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);
