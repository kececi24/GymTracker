import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../domain/failures/auth_failure.dart';
import '../mappers/auth_failure_mapper.dart';

abstract interface class AuthDataSource {
  Stream<User?> authStateChanges();

  Future<User?> signInWithEmail({
    required String email,
    required String password,
  });

  Future<User?> registerWithEmail({
    required String displayName,
    required String email,
    required String password,
  });

  Future<User?> signInWithGoogle();

  Future<void> signOut();
}

class FirebaseAuthDataSource implements AuthDataSource {
  FirebaseAuthDataSource(this._firebaseAuth, this._googleSignIn);

  final FirebaseAuth _firebaseAuth;
  final GoogleSignIn _googleSignIn;
  Future<void>? _googleInitialization;

  @override
  Stream<User?> authStateChanges() => _firebaseAuth.authStateChanges();

  @override
  Future<User?> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _firebaseAuth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return credential.user;
    } on FirebaseAuthException catch (error) {
      throw mapFirebaseAuthException(error);
    }
  }

  @override
  Future<User?> registerWithEmail({
    required String displayName,
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _firebaseAuth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      final name = displayName.trim();

      if (user != null && name.isNotEmpty) {
        try {
          await user.updateDisplayName(name);
        } on FirebaseAuthException {
          // Account creation remains successful if optional profile sync fails.
        }
      }

      return user;
    } on FirebaseAuthException catch (error) {
      throw mapFirebaseAuthException(error);
    }
  }

  @override
  Future<User?> signInWithGoogle() async {
    if (!_googleSignIn.supportsAuthenticate()) {
      throw const AuthFailure(AuthFailureType.unsupportedPlatform);
    }

    try {
      await (_googleInitialization ??= _googleSignIn.initialize());
      final googleUser = await _googleSignIn.authenticate();
      final idToken = googleUser.authentication.idToken;

      if (idToken == null || idToken.isEmpty) {
        throw const AuthFailure(AuthFailureType.missingIdToken);
      }

      final credential = GoogleAuthProvider.credential(idToken: idToken);
      final userCredential = await _firebaseAuth.signInWithCredential(
        credential,
      );
      return userCredential.user;
    } on GoogleSignInException catch (error) {
      throw mapGoogleSignInException(error);
    } on FirebaseAuthException catch (error) {
      throw mapFirebaseAuthException(error);
    } on PlatformException catch (error) {
      throw mapPlatformException(error);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await (_googleInitialization ??= _googleSignIn.initialize());
      await _googleSignIn.signOut();
    } catch (_) {
      // Google cleanup is best-effort; Firebase remains authoritative locally.
    }
    await _firebaseAuth.signOut();
  }
}
