import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/features/auth/auth_repository.dart';
import 'package:gymtracker/features/history/progress_repository.dart';
import 'package:gymtracker/features/profile/friend_sharing_repository.dart';

import 'support/test_harness.dart';

void main() {
  testWidgets('two accounts can connect, share, read and revoke in the app', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final server = _FriendSharingFixture();

    Future<void> useAccount(String uid) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        buildTestApp(
          repository: _SignedInAccount(uid),
          friendSharingRepository: _AccountRepository(server, uid),
          progressRepository: FakeProgressRepository(
            progress: ProgressData(
              weeks: const [],
              muscles: const [],
              metrics: const [],
              history: [
                WorkoutHistory(DateTime(2026, 12, 5, 12), const [
                  WorkoutHistorySet('push-up', 10, null),
                ], id: 'workout-one'),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> openFriends() async {
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      final link = find.byKey(const ValueKey('profile-open-friends'));
      await tester.scrollUntilVisible(link.hitTestable(), 200);
      await tester.pumpAndSettle();
      await tester.tap(link);
      await tester.pumpAndSettle();
    }

    Future<void> openWorkoutSharing() async {
      await tester.tap(find.text('Progress'));
      await tester.pumpAndSettle();
      final date = find.text('2026-12-05');
      await tester.scrollUntilVisible(date.hitTestable(), 200);
      await tester.pumpAndSettle();
      await tester.tap(date);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sharing'));
      await tester.pumpAndSettle();
    }

    await useAccount('alice');
    await openFriends();
    expect(find.text('Your friend code'), findsOneWidget);
    await tester.tap(find.text('Add friend'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'bob');
    await tester.tap(find.text('Send request'));
    await tester.pumpAndSettle();
    expect(find.text('Sent requests'), findsOneWidget);
    expect(find.text('Bob'), findsOneWidget);

    await useAccount('bob');
    await openFriends();
    expect(find.text('Request inbox'), findsOneWidget);
    expect(find.text('Alice'), findsOneWidget);
    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();
    expect(find.text('No incoming requests.'), findsOneWidget);
    expect(find.byTooltip('Remove Alice'), findsOneWidget);

    await useAccount('alice');
    await openWorkoutSharing();
    expect(find.text('Share workout summary'), findsOneWidget);
    await tester.tap(find.text('Choose a friend'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bob').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share summary'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Revoke access for Bob'), findsOneWidget);

    await useAccount('bob');
    await openFriends();
    final received = find.widgetWithText(ListTile, 'Alice').last;
    await tester.ensureVisible(received);
    await tester.pumpAndSettle();
    await tester.tap(received);
    await tester.pumpAndSettle();
    expect(find.text('Exercises: 1'), findsOneWidget);
    expect(find.text('Repetitions: 10'), findsOneWidget);
    expect(server.readCount, 1);

    await useAccount('alice');
    await openWorkoutSharing();
    await tester.tap(find.byTooltip('Revoke access for Bob'));
    await tester.pumpAndSettle();
    expect(find.text('Revoke access for Bob?'), findsOneWidget);
    await tester.tap(find.text('Revoke access'));
    await tester.pumpAndSettle();
    expect(find.text('You haven’t shared this workout.'), findsOneWidget);

    await useAccount('bob');
    await openFriends();
    expect(find.text('No workout summaries shared with you.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _SignedInAccount extends FakeAuthRepository {
  _SignedInAccount(this.uid);

  final String uid;

  @override
  AuthUser get currentUser => AuthUser(uid: uid, email: '$uid@example.com');

  @override
  Stream<AuthUser?> authStateChanges() => Stream.value(currentUser);
}

class _FriendSharingFixture {
  bool pending = false;
  bool friends = false;
  bool shared = false;
  int readCount = 0;
}

class _AccountRepository extends FriendSharingRepository {
  _AccountRepository(this.fixture, this.uid) : super(Dio());

  final _FriendSharingFixture fixture;
  final String uid;
  static const _recipient = WorkoutShareRecipient('share-one', 'bob', 'Bob');

  static final _summary = SharedWorkout(
    id: 'share-one',
    ownerName: 'Alice',
    performedAt: DateTime(2026, 12, 5, 12),
    exerciseCount: 1,
    setCount: 1,
    totalRepetitions: 10,
  );

  @override
  Future<List<FriendConnection>> friends() async {
    final alice = uid == 'alice';
    final status = fixture.friends
        ? FriendStatus.friend
        : alice
        ? FriendStatus.outgoing
        : FriendStatus.incoming;
    return [
      if (fixture.pending || fixture.friends)
        FriendConnection(
          'connection-one',
          alice ? 'bob' : 'alice',
          alice ? 'Bob' : 'Alice',
          status,
        ),
    ];
  }

  @override
  Future<void> sendRequest(String friendCode) async {
    expect((uid, friendCode), ('alice', 'bob'));
    fixture.pending = true;
  }

  @override
  Future<void> respond(String id, {required bool accept}) async {
    expect((uid, id, accept), ('bob', 'connection-one', true));
    fixture.pending = false;
    fixture.friends = true;
  }

  @override
  Future<WorkoutSharing> workoutSharing(String workoutId) async {
    expect((uid, workoutId), ('alice', 'workout-one'));
    return WorkoutSharing(true, [if (fixture.shared) _recipient]);
  }

  @override
  Future<void> shareWorkout(String workoutId, String recipientUid) async {
    expect((uid, workoutId, recipientUid), ('alice', 'workout-one', 'bob'));
    fixture.shared = true;
  }

  @override
  Future<void> revokeShare(String workoutId, String shareId) async {
    expect((uid, workoutId, shareId), ('alice', 'workout-one', 'share-one'));
    fixture.shared = false;
  }

  @override
  Future<List<SharedWorkout>> receivedWorkouts() async => [
    if (uid == 'bob' && fixture.shared) _summary,
  ];

  @override
  Future<SharedWorkout> receivedWorkout(String shareId) async {
    expect((uid, shareId, fixture.shared), ('bob', 'share-one', true));
    fixture.readCount++;
    return _summary;
  }
}
