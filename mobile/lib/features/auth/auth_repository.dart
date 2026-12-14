import 'package:dio/dio.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../core/api/api_client.dart';

@immutable
class AuthUser {
  const AuthUser({
    required this.uid,
    this.email,
    this.displayName,
    this.isNewUser = false,
    this.emailVerified = true,
    this.hasPasswordProvider = true,
    this.hasGoogleProvider = false,
  });

  final String uid;
  final String? email;
  final String? displayName;
  final bool isNewUser;
  final bool emailVerified;
  final bool hasPasswordProvider;
  final bool hasGoogleProvider;
}

/// A user-facing authentication error.
class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Thrown when the user dismisses an external sign-in prompt.
class AuthCancelled implements Exception {
  const AuthCancelled();
}

abstract interface class AuthRepository {
  AuthUser? get currentUser;

  Stream<AuthUser?> authStateChanges();

  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  });

  Future<AuthUser> registerWithEmail({
    required String displayName,
    required String email,
    required String password,
  });

  Future<AuthUser> signInWithGoogle();

  Future<void> sendEmailVerification();

  Future<AuthUser?> reloadCurrentUser();

  Future<DateTime> sendPasswordResetEmail({required String email});

  Future<String> reauthenticateWithPassword({required String password});

  Future<String> reauthenticateWithGoogle();

  Future<void> signOut();
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => FirebaseAuthRepository(apiClient: ref.watch(apiClientProvider)),
);

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({required this.apiClient});

  final Dio apiClient;

  FirebaseAuth get _auth => FirebaseAuth.instance;

  Future<void>? _googleInitialization;

  @override
  AuthUser? get currentUser => _toAuthUser(_auth.currentUser);

  /// Uses [FirebaseAuth.userChanges] so [User.reload] emits updated email
  /// verification status immediately, matching Unible's auth stream.
  @override
  Stream<AuthUser?> authStateChanges() => _auth.userChanges().map(_toAuthUser);

  @override
  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return _requireUser(credential.user);
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(_messageForFirebaseError(error));
    }
  }

  @override
  Future<AuthUser> registerWithEmail({
    required String displayName,
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = _requireFirebaseUser(credential.user);
      final name = displayName.trim();

      if (name.isNotEmpty) {
        try {
          await user.updateDisplayName(name);
        } on FirebaseAuthException {
          // The account is usable even if the profile name could not be saved.
        }
      }

      if (!user.emailVerified) {
        try {
          await _requestVerificationEmailFromApi(user);
        } catch (_) {
          // The user lands on the verification screen and can resend the email.
        }
      }

      return AuthUser(
        uid: user.uid,
        email: user.email,
        displayName: name.isEmpty ? _displayNameFromEmail(user.email) : name,
        isNewUser: true,
        emailVerified: user.emailVerified,
      );
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(_messageForFirebaseError(error));
    }
  }

  @override
  Future<AuthUser> signInWithGoogle() async {
    final googleSignIn = GoogleSignIn.instance;

    if (!googleSignIn.supportsAuthenticate()) {
      throw const AuthFailure(
        'Google sign-in is only available in the Android and iOS apps.',
      );
    }

    try {
      await (_googleInitialization ??= googleSignIn.initialize());

      final googleUser = await googleSignIn.authenticate();
      final idToken = googleUser.authentication.idToken;

      if (idToken == null || idToken.isEmpty) {
        throw const AuthFailure(
          'Google did not return an ID token. Check the SHA fingerprints '
          'registered for the Android app in Firebase.',
        );
      }

      final credential = GoogleAuthProvider.credential(idToken: idToken);
      final userCredential = await _auth.signInWithCredential(credential);
      return _requireUser(
        userCredential.user,
        isNewUser: userCredential.additionalUserInfo?.isNewUser ?? false,
      );
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) {
        throw const AuthCancelled();
      }
      throw AuthFailure(_messageForGoogleError(error));
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(_messageForFirebaseError(error));
    } on PlatformException catch (error) {
      throw AuthFailure(
        error.message ?? 'Google sign-in failed. Please try again.',
      );
    }
  }

  @override
  Future<void> sendEmailVerification() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AuthFailure('Please sign in to verify your email.');
    }
    await _requestVerificationEmailFromApi(user);
  }

  @override
  Future<AuthUser?> reloadCurrentUser() async {
    final user = _auth.currentUser;
    if (user == null) {
      return null;
    }
    try {
      await user.reload();
      final fresh = _auth.currentUser;
      // Force-refresh the ID token once verified so JWT email_verified claims
      // update immediately across backend calls, matching Unible.
      if (fresh != null && fresh.emailVerified) {
        await fresh.getIdToken(true);
      }
      return _toAuthUser(_auth.currentUser);
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(_messageForFirebaseError(error));
    }
  }

  @override
  Future<DateTime> sendPasswordResetEmail({required String email}) async {
    final headers = <String, String>{};
    final appCheckToken = await _tryGetAppCheckToken();
    if (appCheckToken != null && appCheckToken.isNotEmpty) {
      headers['X-Firebase-AppCheck'] = appCheckToken;
    }

    try {
      final response = await apiClient.post<Map<String, dynamic>>(
        '/api/auth/password-reset',
        data: {'email': email.trim()},
        options: Options(
          headers: headers,
          receiveTimeout: const Duration(seconds: 15),
        ),
      );
      final data = response.data;
      if (data is! Map<String, dynamic>) {
        throw const AuthFailure(
          'Could not send password reset email. Please try again.',
        );
      }
      final serverNow = data['server_now_ms'];
      final nextAllowedAt = data['next_allowed_at_ms'];
      if (serverNow is! num || nextAllowedAt is! num) {
        throw const AuthFailure(
          'Could not send password reset email. Please try again.',
        );
      }
      final remainingMs = (nextAllowedAt.toInt() - serverNow.toInt()).clamp(
        0,
        3600000,
      );
      return DateTime.now().add(Duration(milliseconds: remainingMs));
    } on DioException catch (error) {
      throw AuthFailure(_messageForApiError(error));
    }
  }

  Future<void> _requestVerificationEmailFromApi(User user) async {
    try {
      final idToken = await user.getIdToken();
      if (idToken == null || idToken.isEmpty) {
        throw const AuthFailure('Please sign in to verify your email.');
      }

      final headers = <String, String>{'Authorization': 'Bearer $idToken'};
      final appCheckToken = await _tryGetAppCheckToken();
      if (appCheckToken != null && appCheckToken.isNotEmpty) {
        headers['X-Firebase-AppCheck'] = appCheckToken;
      }

      await apiClient.post<Map<String, dynamic>>(
        '/api/auth/verification-email',
        options: Options(
          headers: headers,
          receiveTimeout: const Duration(seconds: 15),
        ),
      );
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(_messageForFirebaseError(error));
    } on DioException catch (error) {
      throw AuthFailure(_messageForApiError(error));
    }
  }

  Future<String?> _tryGetAppCheckToken() async {
    try {
      return await FirebaseAppCheck.instance.getToken();
    } catch (_) {
      return null;
    }
  }

  static String _messageForApiError(DioException error) {
    final status = error.response?.statusCode;
    final data = error.response?.data;
    final serverMessage = data is Map ? data['error'] : null;
    final hasServerMessage =
        serverMessage is String && serverMessage.trim().isNotEmpty;
    if (status == null) {
      return 'Check your connection and try again.';
    }
    return switch (status) {
      400 => hasServerMessage ? serverMessage : 'Enter a valid email address.',
      401 => 'Authentication failed. Please sign in again.',
      412 => 'Email verification is unavailable for this account.',
      429 => 'Too many attempts. Please try again later.',
      503 => hasServerMessage ? serverMessage : 'Email service is temporarily unavailable. Please try again later.',
      _ =>
        hasServerMessage
            ? serverMessage
            : 'Something went wrong. Please try again.',
    };
  }

  @override
  Future<String> reauthenticateWithPassword({required String password}) async {
    final user = _auth.currentUser;
    final email = user?.email?.trim();
    if (user == null || email == null || email.isEmpty) {
      throw const AuthFailure('Sign in again before deleting your account.');
    }
    if (password.isEmpty) {
      throw const AuthFailure('Enter your password to continue.');
    }

    try {
      final credential = EmailAuthProvider.credential(
        email: email,
        password: password,
      );
      await user.reauthenticateWithCredential(credential);
      final token = await user.getIdToken(true);
      if (token == null || token.trim().isEmpty) {
        throw const AuthFailure(
          'Could not refresh your session. Please try again.',
        );
      }
      return token;
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(_messageForFirebaseError(error));
    } on AuthFailure {
      rethrow;
    } catch (_) {
      throw const AuthFailure(
        'Password verification failed. Please try again.',
      );
    }
  }

  @override
  Future<String> reauthenticateWithGoogle() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AuthFailure('Sign in again before deleting your account.');
    }

    try {
      await (_googleInitialization ??= GoogleSignIn.instance.initialize());
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const AuthFailure(
          'Google sign-in did not return an identity token.',
        );
      }
      final credential = GoogleAuthProvider.credential(idToken: idToken);
      await user.reauthenticateWithCredential(credential);
      final token = await user.getIdToken(true);
      if (token == null || token.trim().isEmpty) {
        throw const AuthFailure(
          'Could not refresh your session. Please try again.',
        );
      }
      return token;
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled ||
          error.code == GoogleSignInExceptionCode.interrupted) {
        throw const AuthCancelled();
      }
      throw AuthFailure(_messageForGoogleError(error));
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(_messageForFirebaseError(error));
    } on AuthCancelled {
      rethrow;
    } on AuthFailure {
      rethrow;
    } catch (_) {
      throw const AuthFailure('Google verification failed. Please try again.');
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await (_googleInitialization ??= GoogleSignIn.instance.initialize());
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Clearing the Google session is best-effort. Always end the Firebase
      // session so the user is signed out locally.
    }
    await _auth.signOut();
  }

  User _requireFirebaseUser(User? user) {
    if (user == null) {
      throw const AuthFailure('Sign-in failed. Please try again.');
    }
    return user;
  }

  AuthUser _requireUser(User? user, {bool isNewUser = false}) {
    final authUser = _toAuthUser(user, isNewUser: isNewUser);
    if (authUser == null) {
      throw const AuthFailure('Sign-in failed. Please try again.');
    }
    return authUser;
  }

  AuthUser? _toAuthUser(User? user, {bool isNewUser = false}) {
    if (user == null) {
      return null;
    }

    final name = user.displayName?.trim();
    final providerIds = user.providerData
        .map((info) => info.providerId)
        .toSet();
    final hasPassword = providerIds.isEmpty || providerIds.contains('password');
    final hasGoogle = providerIds.contains('google.com');
    final isPasswordOnly =
        providerIds.isEmpty || providerIds.every((id) => id == 'password');
    return AuthUser(
      uid: user.uid,
      email: user.email,
      displayName: name == null || name.isEmpty
          ? _displayNameFromEmail(user.email)
          : name,
      isNewUser: isNewUser,
      emailVerified: user.emailVerified || !isPasswordOnly,
      hasPasswordProvider: hasPassword,
      hasGoogleProvider: hasGoogle,
    );
  }

  static String _displayNameFromEmail(String? email) {
    final localPart = (email ?? '')
        .trim()
        .split('@')
        .first
        .replaceAll(RegExp(r'[._-]+'), ' ')
        .trim();

    if (localPart.isEmpty) {
      return 'Athlete';
    }

    return localPart
        .split(' ')
        .where((word) => word.isNotEmpty)
        .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
        .join(' ');
  }

  static String _messageForFirebaseError(FirebaseAuthException error) {
    return switch (error.code) {
      'invalid-email' => 'That email address looks invalid.',
      'user-disabled' => 'This account has been disabled.',
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' => 'Incorrect email or password.',
      'requires-recent-login' =>
        'Please re-verify your credentials before deleting your account.',
      'user-mismatch' =>
        'The verified account does not match your signed-in account.',
      'email-already-in-use' => 'An account already exists for this email.',
      'weak-password' => 'Choose a password with at least 6 characters.',
      'operation-not-allowed' =>
        'This sign-in method is not enabled in Firebase.',
      'network-request-failed' => 'Check your connection and try again.',
      'too-many-requests' => 'Too many attempts. Please try again later.',
      _ => 'Sign-in failed. Please try again.',
    };
  }

  static String _messageForGoogleError(GoogleSignInException error) {
    if (error.code == GoogleSignInExceptionCode.clientConfigurationError ||
        error.code == GoogleSignInExceptionCode.providerConfigurationError) {
      return 'Google sign-in is not configured correctly. Check the Firebase '
          'Google provider and the Android SHA fingerprints.';
    }
    return error.description ?? 'Google sign-in failed. Please try again.';
  }
}
