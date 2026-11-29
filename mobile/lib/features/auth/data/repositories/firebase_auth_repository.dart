import 'package:firebase_auth/firebase_auth.dart';

import '../../domain/entities/auth_user.dart';
import '../../domain/failures/auth_failure.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/firebase_auth_data_source.dart';

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this._dataSource);

  final AuthDataSource _dataSource;

  @override
  Stream<AuthUser?> authStateChanges() =>
      _dataSource.authStateChanges().map(_toAuthUser);

  @override
  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  }) async => _requireUser(
    await _dataSource.signInWithEmail(email: email, password: password),
  );

  @override
  Future<AuthUser> registerWithEmail({
    required String displayName,
    required String email,
    required String password,
  }) async {
    final user = await _dataSource.registerWithEmail(
      displayName: displayName,
      email: email,
      password: password,
    );
    return _requireUser(user, displayNameOverride: displayName.trim());
  }

  @override
  Future<AuthUser> signInWithGoogle() async =>
      _requireUser(await _dataSource.signInWithGoogle());

  @override
  Future<void> signOut() => _dataSource.signOut();

  AuthUser _requireUser(User? user, {String? displayNameOverride}) {
    final authUser = _toAuthUser(
      user,
      displayNameOverride: displayNameOverride,
    );
    if (authUser == null) {
      throw const AuthFailure(AuthFailureType.signInFailed);
    }
    return authUser;
  }

  AuthUser? _toAuthUser(User? user, {String? displayNameOverride}) {
    if (user == null) return null;

    final override = displayNameOverride?.trim();
    final firebaseName = user.displayName?.trim();
    final displayName = override != null && override.isNotEmpty
        ? override
        : firebaseName != null && firebaseName.isNotEmpty
        ? firebaseName
        : _displayNameFromEmail(user.email);

    return AuthUser(uid: user.uid, email: user.email, displayName: displayName);
  }

  static String _displayNameFromEmail(String? email) {
    final localPart = (email ?? '')
        .trim()
        .split('@')
        .first
        .replaceAll(RegExp(r'[._-]+'), ' ')
        .trim();

    if (localPart.isEmpty) return 'Athlete';

    return localPart
        .split(' ')
        .where((word) => word.isNotEmpty)
        .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
        .join(' ');
  }
}
