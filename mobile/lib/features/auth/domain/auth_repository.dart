import 'auth_models.dart';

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
