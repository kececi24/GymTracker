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

  bool get requiresPasswordForDeletion =>
      hasPasswordProvider || !hasGoogleProvider;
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
