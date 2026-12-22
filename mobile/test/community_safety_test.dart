import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/features/auth/presentation/controllers/auth_controller.dart';
import 'package:gymtracker/features/profile/data/community_safety_repository.dart';
import 'package:gymtracker/features/profile/presentation/widgets/community_safety.dart';

class _SignedIn extends AuthController {
  @override
  AuthState build() =>
      const AuthState(status: AuthStatus.signedIn, uid: 'alice');
}

class _Safety extends CommunitySafetyRepository {
  _Safety() : super(Dio());
  final accepted = <String>{};
  final blocked = <String>{};

  @override
  Future<({String version, bool accepted})> terms(String uid) async =>
      (version: 'test-v1', accepted: accepted.contains(uid));
  @override
  Future<void> accept(String uid, String version) async {
    expect(version, 'test-v1');
    accepted.add(uid);
  }

  @override
  Future<void> block(String uid, String target) async {
    expect(uid, 'alice');
    blocked.add(target);
  }

  @override
  Future<void> unblock(String uid, String target) async {
    expect(uid, 'alice');
    blocked.remove(target);
  }

  @override
  Future<List<({String uid, String name})>> blockedUsers(String uid) async => [
    for (final target in blocked) (uid: target, name: 'Bob'),
  ];
}

void main() {
  testWidgets('Posting requires explicit agreement and refusal stays private', (
    tester,
  ) async {
    final repo = _Safety();
    final outcomes = <bool>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(_SignedIn.new),
          communitySafetyProvider.overrideWithValue(repo),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () async => outcomes.add(
                  await ensureCommunityTerms(context, ref, 'alice'),
                ),
                child: const Text('Post'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Post'));
    await tester.pumpAndSettle();
    expect(find.text('Community Guidelines'), findsOneWidget);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(outcomes, [false]);
    expect(repo.accepted, isEmpty);
    await tester.tap(find.text('Post'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agree and continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Post'));
    await tester.pumpAndSettle();
    expect(outcomes, [false, true, true]);
    expect(repo.accepted, {'alice'});
  });

  testWidgets(
    'Block confirmation and own blocked list manage a durable block',
    (tester) async {
      final repo = _Safety();
      var refreshed = 0;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider.overrideWith(_SignedIn.new),
            communitySafetyProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => Column(
                  children: [
                    TextButton(
                      onPressed: () => confirmBlockUser(
                        context,
                        ref,
                        uid: 'alice',
                        targetUid: 'bob',
                        displayName: 'Bob',
                      ),
                      child: const Text('Block Bob'),
                    ),
                    BlockedUsersButton(
                      uid: 'alice',
                      onChanged: () => refreshed++,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Block Bob'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(repo.blocked, isEmpty);
      await tester.tap(find.text('Block Bob'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Block'));
      await tester.pumpAndSettle();
      expect(repo.blocked, {'bob'});
      await tester.tap(find.text('Blocked users'));
      await tester.pumpAndSettle();
      expect(find.text('Bob'), findsOneWidget);
      await tester.tap(find.text('Unblock'));
      await tester.pumpAndSettle();
      expect(find.text('No blocked users.'), findsOneWidget);
      expect(repo.blocked, isEmpty);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(refreshed, 1);
    },
  );
}
