import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/features/auth/data/firebase_auth_repository.dart';
import 'package:gymtracker/features/auth/domain/auth_models.dart';

import 'support/test_harness.dart';

class _RecordingHttpAdapter implements HttpClientAdapter {
  final List<String> paths = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    paths.add(options.path);
    return ResponseBody.fromString(
      '{"sent":true,"alreadyVerified":false}',
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _FakeUser extends Fake implements User {
  _FakeUser({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.emailVerified,
  });

  @override
  final String uid;

  @override
  final String? email;

  @override
  String? displayName;

  @override
  final bool emailVerified;

  @override
  List<UserInfo> get providerData => const [];

  final List<String?> updatedDisplayNames = [];

  @override
  Future<void> updateDisplayName(String? displayName) async {
    updatedDisplayNames.add(displayName);
    this.displayName = displayName;
  }

  @override
  Future<String?> getIdToken([bool forceRefresh = false]) async =>
      'fake-id-token';
}

class _FakeUserCredential extends Fake implements UserCredential {
  _FakeUserCredential(this.user);

  @override
  final User? user;
}

class _StoredAccount {
  _StoredAccount({required this.user, required this.password});

  final _FakeUser user;
  final String? password;
}

class _FakeFirebaseAuth extends Fake implements FirebaseAuth {
  _FakeFirebaseAuth({
    Map<String, _StoredAccount>? existingAccounts,
    this.signInErrorCode,
  }) : _accounts = {
         if (existingAccounts != null)
           for (final entry in existingAccounts.entries)
             entry.key.toLowerCase(): entry.value,
       };

  final Map<String, _StoredAccount> _accounts;
  final String? signInErrorCode;

  _FakeUser? _currentUser;
  int createCalls = 0;
  int signInCalls = 0;

  @override
  User? get currentUser => _currentUser;

  @override
  Stream<User?> userChanges() => Stream<User?>.value(_currentUser);

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    createCalls += 1;
    final key = email.trim().toLowerCase();
    if (_accounts.containsKey(key)) {
      throw FirebaseAuthException(code: 'email-already-in-use');
    }
    final user = _FakeUser(
      uid: 'new-$key',
      email: email.trim(),
      displayName: null,
      emailVerified: false,
    );
    _accounts[key] = _StoredAccount(user: user, password: password);
    _currentUser = user;
    return _FakeUserCredential(user);
  }

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    signInCalls += 1;
    if (signInErrorCode != null) {
      throw FirebaseAuthException(code: signInErrorCode!);
    }
    final key = email.trim().toLowerCase();
    final stored = _accounts[key];
    if (stored == null || stored.password != password) {
      throw FirebaseAuthException(code: 'invalid-credential');
    }
    _currentUser = stored.user;
    return _FakeUserCredential(stored.user);
  }
}

void main() {
  FirebaseAuthRepository buildRepository({
    required _FakeFirebaseAuth auth,
    required _RecordingHttpAdapter adapter,
  }) {
    final dio = Dio()..httpClientAdapter = adapter;
    return FirebaseAuthRepository(apiClient: dio, auth: auth);
  }

  group('FirebaseAuthRepository.registerWithEmail', () {
    test(
      'creates a new account, updates display name, and requests verification',
      () async {
        final auth = _FakeFirebaseAuth();
        final adapter = _RecordingHttpAdapter();
        final repository = buildRepository(auth: auth, adapter: adapter);

        final user = await repository.registerWithEmail(
          displayName: 'Efe',
          email: 'new@example.com',
          password: 'secret123',
        );

        expect(auth.createCalls, 1);
        expect(auth.signInCalls, 0);
        expect(user.isNewUser, isTrue);
        expect(user.displayName, 'Efe');
        expect(user.email, 'new@example.com');
        expect(user.emailVerified, isFalse);
        expect(adapter.paths, ['/api/auth/verification-email']);
      },
    );

    test('signs in existing account when password matches without changing name or resending verification', () async {
      final existing = _FakeUser(
        uid: 'existing-uid',
        email: 'efe@example.com',
        displayName: 'Original Name',
        emailVerified: true,
      );
      final auth = _FakeFirebaseAuth(
        existingAccounts: {
          'efe@example.com': _StoredAccount(
            user: existing,
            password: 'secret123',
          ),
        },
      );
      final adapter = _RecordingHttpAdapter();
      final repository = buildRepository(auth: auth, adapter: adapter);

      final user = await repository.registerWithEmail(
        displayName: 'Different Typed Name',
        email: '  efe@example.com  ',
        password: 'secret123',
      );

      expect(auth.createCalls, 1);
      expect(auth.signInCalls, 1);
      expect(user.uid, 'existing-uid');
      expect(user.displayName, 'Original Name');
      expect(user.isNewUser, isFalse);
      expect(user.emailVerified, isTrue);
      expect(existing.updatedDisplayNames, isEmpty);
      expect(adapter.paths, isEmpty);
    });

    test('throws account-exists error when existing email uses a different password or Google-only', () async {
      final existing = _FakeUser(
        uid: 'existing-uid',
        email: 'efe@example.com',
        displayName: 'Original Name',
        emailVerified: true,
      );
      final auth = _FakeFirebaseAuth(
        existingAccounts: {
          'efe@example.com': _StoredAccount(
            user: existing,
            password: 'correct-password',
          ),
        },
      );
      final adapter = _RecordingHttpAdapter();
      final repository = buildRepository(auth: auth, adapter: adapter);

      await expectLater(
        () => repository.registerWithEmail(
          displayName: 'Other Name',
          email: 'efe@example.com',
          password: 'wrong-password',
        ),
        throwsA(
          isA<AuthFailure>().having(
            (error) => error.message,
            'message',
            'An account already exists for this email.',
          ),
        ),
      );

      expect(auth.createCalls, 1);
      expect(auth.signInCalls, 1);
      expect(existing.updatedDisplayNames, isEmpty);
      expect(adapter.paths, isEmpty);
    });

    test('surfaces specific Firebase errors during fallback sign-in (e.g. disabled or rate-limited)', () async {
      final existing = _FakeUser(
        uid: 'existing-uid',
        email: 'efe@example.com',
        displayName: 'Original Name',
        emailVerified: true,
      );
      final auth = _FakeFirebaseAuth(
        existingAccounts: {
          'efe@example.com': _StoredAccount(
            user: existing,
            password: 'secret123',
          ),
        },
        signInErrorCode: 'too-many-requests',
      );
      final adapter = _RecordingHttpAdapter();
      final repository = buildRepository(auth: auth, adapter: adapter);

      await expectLater(
        () => repository.registerWithEmail(
          displayName: 'Other Name',
          email: 'efe@example.com',
          password: 'secret123',
        ),
        throwsA(
          isA<AuthFailure>().having(
            (error) => error.message,
            'message',
            'Too many attempts. Please try again later.',
          ),
        ),
      );
    });
  });

  group('Create Account screen existing-account fallback UI flow', () {
    Future<void> submitCreateAccount(
      WidgetTester tester, {
      required FirebaseAuthRepository repository,
      required String name,
      required String email,
      required String password,
    }) async {
      await tester.pumpWidget(buildTestApp(repository: repository));
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byKey(const ValueKey('entry-create-account')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('auth-display-name')),
        name,
      );
      await tester.enterText(find.byKey(const ValueKey('auth-email')), email);
      await tester.enterText(
        find.byKey(const ValueKey('auth-password')),
        password,
      );

      final submit = find.byKey(const ValueKey('auth-submit'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    testWidgets(
      'existing verified account with matching password enters app shell and skips onboarding',
      (tester) async {
        final existing = _FakeUser(
          uid: 'existing-uid',
          email: 'efe@example.com',
          displayName: 'Original Name',
          emailVerified: true,
        );
        final auth = _FakeFirebaseAuth(
          existingAccounts: {
            'efe@example.com': _StoredAccount(
              user: existing,
              password: 'secret123',
            ),
          },
        );
        final adapter = _RecordingHttpAdapter();
        final repository = buildRepository(auth: auth, adapter: adapter);

        await submitCreateAccount(
          tester,
          repository: repository,
          name: 'New Typed Name',
          email: 'efe@example.com',
          password: 'secret123',
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('app-shell')), findsOneWidget);
        expect(find.byKey(const ValueKey('onboarding-flow')), findsNothing);
        expect(
          find.byKey(const ValueKey('email-verification-screen')),
          findsNothing,
        );
        expect(existing.displayName, 'Original Name');
        expect(existing.updatedDisplayNames, isEmpty);
        expect(adapter.paths, isEmpty);
      },
    );

    testWidgets(
      'existing unverified account with matching password opens verification screen without resending',
      (tester) async {
        final existing = _FakeUser(
          uid: 'existing-uid',
          email: 'efe@example.com',
          displayName: 'Original Name',
          emailVerified: false,
        );
        final auth = _FakeFirebaseAuth(
          existingAccounts: {
            'efe@example.com': _StoredAccount(
              user: existing,
              password: 'secret123',
            ),
          },
        );
        final adapter = _RecordingHttpAdapter();
        final repository = buildRepository(auth: auth, adapter: adapter);

        await submitCreateAccount(
          tester,
          repository: repository,
          name: 'New Typed Name',
          email: 'efe@example.com',
          password: 'secret123',
        );

        expect(
          find.byKey(const ValueKey('email-verification-screen')),
          findsOneWidget,
        );
        expect(existing.displayName, 'Original Name');
        expect(existing.updatedDisplayNames, isEmpty);
        expect(adapter.paths, isEmpty);
      },
    );

    testWidgets(
      'existing account with wrong password stays on Create Account and shows error',
      (tester) async {
        final existing = _FakeUser(
          uid: 'existing-uid',
          email: 'efe@example.com',
          displayName: 'Original Name',
          emailVerified: true,
        );
        final auth = _FakeFirebaseAuth(
          existingAccounts: {
            'efe@example.com': _StoredAccount(
              user: existing,
              password: 'correct-password',
            ),
          },
        );
        final adapter = _RecordingHttpAdapter();
        final repository = buildRepository(auth: auth, adapter: adapter);

        await submitCreateAccount(
          tester,
          repository: repository,
          name: 'New Typed Name',
          email: 'efe@example.com',
          password: 'wrong-password',
        );

        expect(find.byKey(const ValueKey('auth-screen')), findsOneWidget);
        expect(
          find.text('An account already exists for this email.'),
          findsOneWidget,
        );
        expect(existing.updatedDisplayNames, isEmpty);
        expect(adapter.paths, isEmpty);
      },
    );

    testWidgets(
      'brand-new email follows the normal registration and verification flow',
      (tester) async {
        final auth = _FakeFirebaseAuth();
        final adapter = _RecordingHttpAdapter();
        final repository = buildRepository(auth: auth, adapter: adapter);

        await submitCreateAccount(
          tester,
          repository: repository,
          name: 'Fresh Athlete',
          email: 'fresh@example.com',
          password: 'secret123',
        );

        expect(
          find.byKey(const ValueKey('email-verification-screen')),
          findsOneWidget,
        );
        expect(auth.currentUser?.displayName, 'Fresh Athlete');
        expect(adapter.paths, ['/api/auth/verification-email']);
      },
    );
  });
}
