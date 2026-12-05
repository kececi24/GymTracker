enum AuthFailureType {
  cancelled,
  invalidEmail,
  userDisabled,
  invalidCredentials,
  emailAlreadyInUse,
  weakPassword,
  operationNotAllowed,
  network,
  tooManyRequests,
  unsupportedPlatform,
  missingIdToken,
  configuration,
  signInFailed,
  googleSignInFailed,
  unknown,
}

class AuthFailure implements Exception {
  const AuthFailure(this.type);

  final AuthFailureType type;

  @override
  String toString() => 'AuthFailure($type)';
}
