import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/features/auth/auth_dependencies.dart';
import 'package:gymtracker/features/auth/domain/entities/auth_user.dart';
import 'package:gymtracker/features/auth/domain/failures/auth_failure.dart';
import 'package:gymtracker/features/auth/domain/repositories/auth_repository.dart';
import 'package:gymtracker/features/auth/presentation/controllers/auth_controller.dart';
import 'package:gymtracker/features/auth/presentation/state/auth_state.dart';

typedef _EmailHandler =
    Future<AuthUser> Function({
      required String email,
      required String password,
    });

typedef _RegisterHandler =
    Future<AuthUser> Function({
      required String displayName,
      required String email,
      required String password,
    });

void main() {
  const user = AuthUser(
    uid: 'user-1',
    email: 'athlete@example.com',
    displayName: 'Athlete',
  );

  late _StubAuthRepository repository;
  late ProviderContainer container;

  setUp(() {
    repository = _StubAuthRepository();
    container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(() async {
      container.dispose();
      await repository.dispose();
    });
  });

  AuthController controller() =>
      container.read(authControllerProvider.notifier);

  AuthState state() => container.read(authControllerProvider);

  test('restores signed-in and signed-out session states from the stream', () {
    controller();
    expect(state().status, AuthStatus.unknown);

    repository.emit(user);
    expect(state().status, AuthStatus.signedIn);
    expect(state().uid, user.uid);

    repository.emit(null);
    expect(state(), const AuthState());
  });

  test('reports session restoration stream failures', () {
    controller();
    repository.emitError(StateError('stream failed'));

    expect(state().status, AuthStatus.signedOut);
    expect(
      state().errorMessage,
      'Could not restore your session. Please sign in again.',
    );
  });

  test('sign in transitions through busy state and returns the user', () async {
    final completer = Completer<AuthUser>();
    repository.signInHandler = ({required email, required password}) {
      expect(email, 'athlete@example.com');
      expect(password, 'secret123');
      return completer.future;
    };

    final result = controller().signIn(
      email: 'athlete@example.com',
      password: 'secret123',
    );
    expect(state().status, AuthStatus.authenticating);

    completer.complete(user);
    expect(await result, isTrue);
    expect(state().status, AuthStatus.signedIn);
    expect(state().displayName, 'Athlete');
  });

  test('rejects duplicate authentication submissions while busy', () async {
    final completer = Completer<AuthUser>();
    repository.signInHandler = ({required email, required password}) {
      return completer.future;
    };

    final first = controller().signIn(email: 'a@b.com', password: 'secret');
    final second = controller().signIn(email: 'a@b.com', password: 'secret');

    expect(await second, isFalse);
    expect(repository.signInCalls, 1);
    completer.complete(user);
    expect(await first, isTrue);
  });

  test('maps typed repository failures to existing UI messages', () async {
    repository.signInHandler = ({required email, required password}) {
      throw const AuthFailure(AuthFailureType.invalidCredentials);
    };

    expect(
      await controller().signIn(email: 'a@b.com', password: 'incorrect'),
      isFalse,
    );
    expect(state().status, AuthStatus.signedOut);
    expect(state().errorMessage, 'Incorrect email or password.');
  });

  test('treats Google cancellation as signed out without an error', () async {
    repository.googleHandler = () {
      throw const AuthFailure(AuthFailureType.cancelled);
    };

    expect(await controller().signInWithGoogle(), isFalse);
    expect(state(), const AuthState());
  });

  test('maps unexpected exceptions to the generic message', () async {
    repository.registerHandler =
        ({required displayName, required email, required password}) {
          throw StateError('unexpected');
        };

    expect(
      await controller().register(
        displayName: 'Athlete',
        email: 'athlete@example.com',
        password: 'secret123',
      ),
      isFalse,
    );
    expect(state().errorMessage, 'Something went wrong. Please try again.');
  });

  test('preserves the signed-in identity when sign out fails', () async {
    controller();
    repository.emit(user);
    repository.signOutHandler = () => throw StateError('sign out failed');

    expect(await controller().signOut(), isFalse);
    expect(state().status, AuthStatus.signedIn);
    expect(state().uid, user.uid);
    expect(state().errorMessage, 'Sign-out failed. Please try again.');
  });
}

class _StubAuthRepository implements AuthRepository {
  final _authStates = StreamController<AuthUser?>.broadcast(sync: true);

  late _EmailHandler signInHandler =
      ({required String email, required String password}) async =>
          AuthUser(uid: 'email-user', email: email);

  late _RegisterHandler registerHandler =
      ({
        required String displayName,
        required String email,
        required String password,
      }) async => AuthUser(
        uid: 'registered-user',
        email: email,
        displayName: displayName,
      );

  late Future<AuthUser> Function() googleHandler = () async =>
      const AuthUser(uid: 'google-user', email: 'google@example.com');

  late Future<void> Function() signOutHandler = () async {};

  int signInCalls = 0;

  @override
  Stream<AuthUser?> authStateChanges() => _authStates.stream;

  void emit(AuthUser? user) => _authStates.add(user);

  void emitError(Object error) => _authStates.addError(error);

  @override
  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  }) {
    signInCalls += 1;
    return signInHandler(email: email, password: password);
  }

  @override
  Future<AuthUser> registerWithEmail({
    required String displayName,
    required String email,
    required String password,
  }) => registerHandler(
    displayName: displayName,
    email: email,
    password: password,
  );

  @override
  Future<AuthUser> signInWithGoogle() => googleHandler();

  @override
  Future<void> signOut() => signOutHandler();

  Future<void> dispose() => _authStates.close();
}
