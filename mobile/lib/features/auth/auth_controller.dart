import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/notifications/device_push_service.dart';
import '../../core/storage/local_workout_repository.dart';
import '../../core/sync/workout_sync_service.dart';
import '../history/collage_export_io.dart'
    if (dart.library.html) '../history/collage_export_web.dart';
import '../onboarding/data/onboarding_draft_store.dart';
import '../coach/data/coach_repository.dart';
import '../profile/data/profile_repository.dart';
import '../profile/domain/account_deletion_receipt.dart';
import 'auth_repository.dart';
import 'password_reset_cooldown_store.dart';

final savedCollageCleanerProvider = Provider<Future<void> Function()>(
  (ref) => deleteSavedCollage,
);

enum AuthStatus { unknown, signedOut, authenticating, signedIn }

@immutable
class AccountDeletionResult {
  const AccountDeletionResult({
    this.receipt,
    this.errorMessage,
    this.cancelled = false,
  });

  final AccountDeletionReceipt? receipt;
  final String? errorMessage;
  final bool cancelled;

  bool get succeeded => receipt != null;
}

@immutable
class AuthState {
  const AuthState({
    this.status = AuthStatus.signedOut,
    this.uid,
    this.email,
    this.displayName,
    this.isNewAccount = false,
    this.emailVerified = true,
    this.hasPasswordProvider = true,
    this.hasGoogleProvider = false,
    this.errorMessage,
    this.accountDeletedNotice = false,
  });

  final AuthStatus status;
  final String? uid;
  final String? email;
  final String? displayName;
  final bool isNewAccount;
  final bool emailVerified;
  final bool hasPasswordProvider;
  final bool hasGoogleProvider;
  final String? errorMessage;
  final bool accountDeletedNotice;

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
        hasPasswordProvider: reloaded.hasPasswordProvider,
        hasGoogleProvider: reloaded.hasGoogleProvider,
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
        await ref.read(coachLinkStoreProvider).clearAccountData(uid);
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
        hasPasswordProvider: previous.hasPasswordProvider,
        hasGoogleProvider: previous.hasGoogleProvider,
        errorMessage: 'Sign-out failed. Please try again.',
      );
      return false;
    }
  }

  /// Backend-driven account deletion:
  /// 1. Halts offline sync to prevent write races.
  /// 2. Re-authenticates with password (or Google for Google-only accounts) for a fresh token.
  /// 3. Calls DELETE /api/users/{uid} (backend erases Postgres + Firebase Auth + records legal audit log).
  /// 4. Wipes all local data (Drift, drafts, cooldown store, saved collage, image cache, FCM, auth session).
  Future<AccountDeletionResult> deleteAccount({String? password}) async {
    final previous = state;
    final authRepo = ref.read(authRepositoryProvider);
    final uid = previous.uid ?? authRepo.currentUser?.uid;
    if (uid == null || uid.trim().isEmpty) {
      return const AccountDeletionResult(
        errorMessage: 'Sign in again before deleting your account.',
      );
    }

    final usePassword =
        previous.hasPasswordProvider || !previous.hasGoogleProvider;

    _actionInFlight = true;
    await ref.read(workoutSyncServiceProvider).setActiveUser(null);

    try {
      final freshToken = usePassword
          ? await authRepo.reauthenticateWithPassword(password: password ?? '')
          : await authRepo.reauthenticateWithGoogle();

      final receipt = await ref
          .read(profileRepositoryProvider)
          .deleteAccount(uid: uid, idToken: freshToken);

      try {
        await ref.read(devicePushServiceProvider).unregisterOnSignOut();
      } catch (_) {
        // Best-effort cleanup; backend already erased device_tokens.
      }

      await ref.read(localWorkoutRepositoryProvider).clearAccountData(uid);
      await ref.read(onboardingDraftStoreProvider).clear(uid);
      await ref.read(coachLinkStoreProvider).clearAccountData(uid);
      await ref.read(passwordResetCooldownStoreProvider).clear();
      try {
        await ref.read(savedCollageCleanerProvider)();
      } catch (_) {
        // Best-effort cleanup of exported transformation collage.
      }
      try {
        PaintingBinding.instance.imageCache.clear();
        PaintingBinding.instance.imageCache.clearLiveImages();
      } catch (_) {
        // ImageCache may be uninitialized in headless unit tests.
      }

      try {
        await authRepo.signOut();
      } catch (_) {
        // Best-effort local session clear after server-side deletion.
      }

      _lastSyncedUid = null;
      _actionInFlight = false;
      state = const AuthState(
        status: AuthStatus.signedOut,
        accountDeletedNotice: true,
      );
      return AccountDeletionResult(receipt: receipt);
    } on AuthCancelled {
      _actionInFlight = false;
      if (previous.isSignedIn && previous.emailVerified) {
        unawaited(ref.read(workoutSyncServiceProvider).setActiveUser(uid));
      }
      return const AccountDeletionResult(cancelled: true);
    } on AuthFailure catch (error) {
      _actionInFlight = false;
      if (previous.isSignedIn && previous.emailVerified) {
        unawaited(ref.read(workoutSyncServiceProvider).setActiveUser(uid));
      }
      return AccountDeletionResult(errorMessage: error.message);
    } on DioException catch (error) {
      _actionInFlight = false;
      if (previous.isSignedIn && previous.emailVerified) {
        unawaited(ref.read(workoutSyncServiceProvider).setActiveUser(uid));
      }
      return AccountDeletionResult(errorMessage: _deletionApiError(error));
    } catch (_) {
      _actionInFlight = false;
      if (previous.isSignedIn && previous.emailVerified) {
        unawaited(ref.read(workoutSyncServiceProvider).setActiveUser(uid));
      }
      return const AccountDeletionResult(
        errorMessage: 'Account deletion failed. Please try again.',
      );
    }
  }

  void clearAccountDeletedNotice() {
    if (!state.accountDeletedNotice) {
      return;
    }
    state = AuthState(
      status: state.status,
      uid: state.uid,
      email: state.email,
      displayName: state.displayName,
      isNewAccount: state.isNewAccount,
      emailVerified: state.emailVerified,
      hasPasswordProvider: state.hasPasswordProvider,
      hasGoogleProvider: state.hasGoogleProvider,
      errorMessage: state.errorMessage,
    );
  }

  static String _deletionApiError(DioException error) {
    final data = error.response?.data;
    if (data is Map && data['error'] is String) {
      final message = (data['error'] as String).trim();
      if (message.isNotEmpty) {
        return message;
      }
    }
    return switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout ||
      DioExceptionType.connectionError =>
        'Could not reach the server. Check your connection and try again.',
      _ => 'Account deletion failed. Please try again.',
    };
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
      hasPasswordProvider: state.hasPasswordProvider,
      hasGoogleProvider: state.hasGoogleProvider,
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
      hasPasswordProvider: user.hasPasswordProvider,
      hasGoogleProvider: user.hasGoogleProvider,
    );
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);
