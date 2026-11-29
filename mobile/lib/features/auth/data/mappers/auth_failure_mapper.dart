import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../domain/failures/auth_failure.dart';

AuthFailure mapFirebaseAuthException(FirebaseAuthException error) =>
    AuthFailure(firebaseFailureTypeForCode(error.code));

AuthFailureType firebaseFailureTypeForCode(String code) => switch (code) {
  'invalid-email' => AuthFailureType.invalidEmail,
  'user-disabled' => AuthFailureType.userDisabled,
  'user-not-found' ||
  'wrong-password' ||
  'invalid-credential' => AuthFailureType.invalidCredentials,
  'email-already-in-use' => AuthFailureType.emailAlreadyInUse,
  'weak-password' => AuthFailureType.weakPassword,
  'operation-not-allowed' => AuthFailureType.operationNotAllowed,
  'network-request-failed' => AuthFailureType.network,
  'too-many-requests' => AuthFailureType.tooManyRequests,
  _ => AuthFailureType.signInFailed,
};

AuthFailure mapGoogleSignInException(GoogleSignInException error) =>
    AuthFailure(googleFailureTypeForCode(error.code));

AuthFailureType googleFailureTypeForCode(GoogleSignInExceptionCode code) =>
    switch (code) {
      GoogleSignInExceptionCode.canceled => AuthFailureType.cancelled,
      GoogleSignInExceptionCode.clientConfigurationError ||
      GoogleSignInExceptionCode.providerConfigurationError =>
        AuthFailureType.configuration,
      _ => AuthFailureType.googleSignInFailed,
    };

AuthFailure mapPlatformException(PlatformException _) =>
    const AuthFailure(AuthFailureType.googleSignInFailed);
