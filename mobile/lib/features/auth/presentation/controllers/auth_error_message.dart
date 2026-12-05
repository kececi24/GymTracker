import '../../domain/failures/auth_failure.dart';

String messageForAuthFailure(AuthFailureType type) => switch (type) {
  AuthFailureType.invalidEmail => 'That email address looks invalid.',
  AuthFailureType.userDisabled => 'This account has been disabled.',
  AuthFailureType.invalidCredentials => 'Incorrect email or password.',
  AuthFailureType.emailAlreadyInUse =>
    'An account already exists for this email.',
  AuthFailureType.weakPassword =>
    'Choose a password with at least 6 characters.',
  AuthFailureType.operationNotAllowed =>
    'This sign-in method is not enabled in Firebase.',
  AuthFailureType.network => 'Check your connection and try again.',
  AuthFailureType.tooManyRequests =>
    'Too many attempts. Please try again later.',
  AuthFailureType.unsupportedPlatform =>
    'Google sign-in is only available in the Android and iOS apps.',
  AuthFailureType.missingIdToken =>
    'Google did not return an ID token. Check the SHA fingerprints '
        'registered for the Android app in Firebase.',
  AuthFailureType.configuration =>
    'Google sign-in is not configured correctly. Check the Firebase '
        'Google provider and the Android SHA fingerprints.',
  AuthFailureType.signInFailed => 'Sign-in failed. Please try again.',
  AuthFailureType.googleSignInFailed =>
    'Google sign-in failed. Please try again.',
  AuthFailureType.cancelled ||
  AuthFailureType.unknown => 'Something went wrong. Please try again.',
};
