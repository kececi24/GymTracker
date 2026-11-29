enum AuthStatus { unknown, signedOut, authenticating, signedIn }

class AuthState {
  const AuthState({
    this.status = AuthStatus.signedOut,
    this.uid,
    this.email,
    this.displayName,
    this.errorMessage,
  });

  final AuthStatus status;
  final String? uid;
  final String? email;
  final String? displayName;
  final String? errorMessage;

  bool get isSignedIn => status == AuthStatus.signedIn;
  bool get isBusy => status == AuthStatus.authenticating;
  bool get isInitializing => status == AuthStatus.unknown;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthState &&
          status == other.status &&
          uid == other.uid &&
          email == other.email &&
          displayName == other.displayName &&
          errorMessage == other.errorMessage;

  @override
  int get hashCode =>
      Object.hash(status, uid, email, displayName, errorMessage);
}
