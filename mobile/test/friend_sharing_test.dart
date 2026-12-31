import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/features/auth/domain/auth_models.dart';
import 'package:gymtracker/features/moderation/data/moderation_repository.dart';
import 'package:gymtracker/features/profile/data/community_safety_repository.dart';
import 'package:gymtracker/features/profile/domain/goals_preferences_models.dart';
import 'package:gymtracker/features/profile/data/goals_preferences_repository.dart';
import 'package:gymtracker/features/progress/domain/progress_models.dart';
import 'package:gymtracker/features/profile/data/friend_sharing_repository.dart';
import 'package:gymtracker/features/profile/domain/friend_sharing_models.dart';

import 'support/progress_studio_navigation.dart';
import 'support/test_harness.dart';

void main() {
  Future<void> pumpAccount(
    WidgetTester tester,
    _FriendSharingServer server,
    String uid, {
    List<WorkoutHistory>? history,
    ModerationRepository? moderationRepository,
  }) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      buildTestApp(
        repository: _SignedInAccount(uid),
        communitySafetyRepository: _AcceptedCommunitySafetyRepository(),
        moderationRepository: moderationRepository,
        friendSharingRepository: _AccountFriendSharingRepository(server, uid),
        goalsPreferencesRepository: _AccountPreferencesRepository(server, uid),
        progressRepository: FakeProgressRepository(
          progress: ProgressData(
            weeks: const [],
            muscles: const [],
            metrics: const [],
            history:
                history ??
                [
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

  testWidgets('Friends tab opens chat and clears history after removal', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final server = _FriendSharingServer()
      ..setPrefs(
        'bob',
        const UserPreferences(friendRequestsPromptAnswered: true),
      );
    await pumpAccount(tester, server, 'bob');
    await tester.tap(find.byKey(const Key('dashboard-nav-Friends')));
    await tester.pumpAndSettle();
    for (final label in ['Group chats', 'Runners']) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    expect(find.text('Ready?'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Yes!');
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    expect(find.text('Yes!'), findsOneWidget);
    server.removed = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Ready?'), findsNothing);
    expect(find.text('This group is no longer available.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Group chat reports one message or its author by ID', (
    tester,
  ) async {
    final requests = <RequestOptions>[];
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (request, handler) {
            requests.add(request);
            handler.resolve(
              Response(
                requestOptions: request,
                statusCode: 201,
                data: {'id': 'r1'},
              ),
            );
          },
        ),
      );
    addTearDown(dio.close);
    final server = _FriendSharingServer()
      ..setPrefs(
        'bob',
        const UserPreferences(friendRequestsPromptAnswered: true),
      );
    await pumpAccount(
      tester,
      server,
      'bob',
      moderationRepository: ModerationRepository(
        dio,
        tokenProvider: (uid) async => uid == 'bob' ? 'test-token' : null,
      ),
    );
    await tester.tap(find.byKey(const Key('dashboard-nav-Friends')));
    await tester.pumpAndSettle();
    for (final label in ['Group chats', 'Runners']) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    expect(find.text('Ready?'), findsOneWidget);
    for (final label in ['Report message', 'Report user']) {
      await tester.tap(find.byKey(const ValueKey('group-message-actions-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('moderation-report-reason')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Spam or scam').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('submit-moderation-report')));
      await tester.pumpAndSettle();
      expect(find.text('Report submitted for review.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    }

    expect(requests.map((request) => request.path), [
      '/api/moderation/reports',
      '/api/moderation/reports',
    ]);
    expect(requests.map((request) => request.data), [
      {
        'targetType': 'groupMessage',
        'targetId': '1',
        'groupId': 'one',
        'reason': 'spam',
      },
      {
        'targetType': 'user',
        'targetId': 'alice',
        'groupId': 'one',
        'reason': 'spam',
      },
    ]);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  Future<void> openFriends(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('dashboard-nav-Profile')));
    await tester.pumpAndSettle();
    final link = find.byKey(const ValueKey('profile-open-friends'));
    await tester.scrollUntilVisible(link.hitTestable(), 200);
    await tester.pumpAndSettle();
    await tester.tap(link);
    await tester.pumpAndSettle();
  }

  Future<void> openWorkoutShare(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('dashboard-nav-Progress')));
    await tester.pumpAndSettle();
    await openProgressHistory(tester);
    final date = find.text('2026-12-05');
    await tester.scrollUntilVisible(date.hitTestable(), 200);
    await tester.pumpAndSettle();
    await tester.tap(date);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('workout-share-button')));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'first opening of Friends & Sharing handles accept, decline, save failure retry, repeat open, toggle off, and account switching',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final server = _FriendSharingServer();

      // 1. Alice opens Friends & Sharing for the first time -> sees explanation.
      await pumpAccount(tester, server, 'alice');
      await openFriends(tester);
      expect(find.text('Allow incoming friend requests?'), findsOneWidget);

      // Save failure leaves requests off and offers retry.
      server.failPrefUpdate = true;
      await tester.tap(find.byKey(const Key('friend-prompt-enable')));
      await tester.pumpAndSettle();
      expect(server.prefsFor('alice').allowFriendRequests, isFalse);
      expect(server.prefsFor('alice').friendRequestsPromptAnswered, isFalse);
      expect(find.textContaining('Could not save'), findsOneWidget);

      // Retry succeeds and opens screen with incoming requests enabled.
      server.failPrefUpdate = false;
      await tester.tap(find.byKey(const Key('friend-prompt-enable')));
      await tester.pumpAndSettle();
      expect(find.text('Allow incoming friend requests?'), findsNothing);
      expect(server.prefsFor('alice').allowFriendRequests, isTrue);
      expect(server.prefsFor('alice').friendRequestsPromptAnswered, isTrue);
      expect(find.text('Incoming friend requests are on'), findsOneWidget);

      // Turning requests off works later from the screen.
      await tester.tap(find.byKey(const Key('friends-disable-requests')));
      await tester.pumpAndSettle();
      expect(server.prefsFor('alice').allowFriendRequests, isFalse);
      expect(find.text('Incoming friend requests are off'), findsOneWidget);
      expect(find.byKey(const Key('friends-enable-requests')), findsOneWidget);

      // Repeat opening as Alice does NOT show the first-visit explanation again.
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('profile-open-friends')));
      await tester.pumpAndSettle();
      expect(find.text('Allow incoming friend requests?'), findsNothing);
      expect(find.text('Incoming friend requests are off'), findsOneWidget);

      // 2. Account switch to Bob -> Bob has not answered yet, so explanation appears.
      await pumpAccount(tester, server, 'bob');
      await openFriends(tester);
      expect(find.text('Allow incoming friend requests?'), findsOneWidget);

      // Bob declines ("Not now") -> opens screen with incoming requests off & persists answered.
      await tester.tap(find.byKey(const Key('friend-prompt-not-now')));
      await tester.pumpAndSettle();
      expect(find.text('Allow incoming friend requests?'), findsNothing);
      expect(server.prefsFor('bob').allowFriendRequests, isFalse);
      expect(server.prefsFor('bob').friendRequestsPromptAnswered, isTrue);
      expect(find.text('Incoming friend requests are off'), findsOneWidget);

      // Bob can re-enable directly from the screen control.
      await tester.tap(find.byKey(const Key('friends-enable-requests')));
      await tester.pumpAndSettle();
      expect(server.prefsFor('bob').allowFriendRequests, isTrue);
      expect(find.text('Incoming friend requests are on'), findsOneWidget);

      // Repeat opening as Bob does not re-prompt.
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('profile-open-friends')));
      await tester.pumpAndSettle();
      expect(find.text('Allow incoming friend requests?'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'workout sharing explanation, dont-show-again, cancel, failures, pause and resume confirmation never auto-share',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final server = _FriendSharingServer()
        ..friends = true
        ..setPrefs(
          'alice',
          const UserPreferences(
            allowFriendRequests: false,
            allowWorkoutSharing: false,
            friendRequestsPromptAnswered: true,
            workoutSharingPromptDismissed: false,
          ),
        );

      await pumpAccount(tester, server, 'alice');
      await openWorkoutShare(tester);

      // Explanation appears on Share; declining leaves workout private and creates no share.
      expect(find.text('Share a workout summary?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('sharing-keep-private')));
      await tester.pumpAndSettle();
      expect(server.shared, isFalse);
      expect(server.prefsFor('alice').allowWorkoutSharing, isFalse);
      expect(server.prefsFor('alice').workoutSharingPromptDismissed, isFalse);

      // Open Share again, check "Don't show this explanation again", and simulate preference-save failure.
      await tester.tap(find.byKey(const Key('workout-share-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sharing-dont-show-again')));
      await tester.pumpAndSettle();
      server.failPrefUpdate = true;
      await tester.tap(find.byKey(const Key('sharing-continue')));
      await tester.pumpAndSettle();
      expect(server.shared, isFalse);
      expect(server.prefsFor('alice').allowWorkoutSharing, isFalse);
      expect(find.textContaining('Could not'), findsOneWidget);

      // Retry Continue -> enables sharing & persists dismissal, but STILL creates NO share automatically!
      server.failPrefUpdate = false;
      await tester.tap(find.byKey(const Key('sharing-continue')));
      await tester.pumpAndSettle();
      expect(server.prefsFor('alice').allowWorkoutSharing, isTrue);
      expect(server.prefsFor('alice').workoutSharingPromptDismissed, isTrue);
      expect(server.shared, isFalse);
      expect(find.text('Share workout summary'), findsOneWidget);

      // Closing without picking a friend creates no share.
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(server.shared, isFalse);

      // Re-opening Share skips the explanation (remembered for Alice), still requires recipient + confirm.
      await tester.tap(find.byKey(const Key('workout-share-button')));
      await tester.pumpAndSettle();
      expect(find.text('Share a workout summary?'), findsNothing);
      expect(find.text('Share workout summary'), findsOneWidget);

      // Share failure leaves workout private.
      await tester.tap(find.text('Choose a friend'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bob').last);
      await tester.pumpAndSettle();
      server.failShare = true;
      await tester.tap(find.text('Share summary'));
      await tester.pumpAndSettle();
      expect(server.shared, isFalse);
      expect(find.textContaining('Could not'), findsOneWidget);

      // Retry succeeds and shares explicitly with Bob.
      server.failShare = false;
      await tester.tap(find.text('Share summary'));
      await tester.pumpAndSettle();
      expect(server.shared, isTrue);
      expect(find.byTooltip('Revoke access for Bob'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      // Switch to Bob -> Bob's workoutSharingPromptDismissed is isolated (still false).
      await pumpAccount(tester, server, 'bob');
      await openWorkoutShare(tester);
      expect(find.text('Share a workout summary?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('sharing-keep-private')));
      await tester.pumpAndSettle();

      // Switch back to Alice -> test Pause sharing and Resume confirmation in Friends & Sharing.
      await pumpAccount(tester, server, 'alice');
      await openFriends(tester);
      final friendsScrollable = find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.byKey(const Key('friends-pause-sharing')),
        200,
        scrollable: friendsScrollable,
      );
      await tester.ensureVisible(
        find.byKey(const Key('friends-pause-sharing')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('friends-pause-sharing')));
      await tester.pumpAndSettle();
      expect(server.prefsFor('alice').allowWorkoutSharing, isFalse);
      expect(find.byKey(const Key('friends-resume-sharing')), findsOneWidget);

      // Tapping Resume requires confirmation; Keep paused leaves sharing paused.
      await tester.tap(find.byKey(const Key('friends-resume-sharing')));
      await tester.pumpAndSettle();
      expect(find.text('Resume workout sharing?'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.textContaining('unrevoked'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Keep paused'));
      await tester.pumpAndSettle();
      expect(server.prefsFor('alice').allowWorkoutSharing, isFalse);

      // Confirming Resume restores sharing.
      await tester.tap(find.byKey(const Key('friends-resume-sharing')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-resume-sharing')));
      await tester.pumpAndSettle();
      expect(server.prefsFor('alice').allowWorkoutSharing, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('two accounts can connect, share, read and revoke in the app', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final server = _FriendSharingServer();

    // Bob enables incoming requests first via the point-of-use explanation.
    await pumpAccount(tester, server, 'bob');
    await openFriends(tester);
    await tester.tap(find.byKey(const Key('friend-prompt-enable')));
    await tester.pumpAndSettle();

    // Alice declines incoming requests ("Not now") — sending outgoing requests still works!
    await pumpAccount(tester, server, 'alice');
    await openFriends(tester);
    await tester.tap(find.byKey(const Key('friend-prompt-not-now')));
    await tester.pumpAndSettle();
    expect(find.text('Your friend code'), findsOneWidget);
    await tester.tap(find.text('Add friend'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'bob');
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Send request'),
          )
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.text('Send request'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(server.pending, isTrue);
    final friendsScrollable = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('Sent requests'),
      200,
      scrollable: friendsScrollable,
    );
    expect(find.text('Sent requests'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Bob'),
      100,
      scrollable: friendsScrollable,
    );
    expect(find.text('Bob'), findsOneWidget);

    // Bob accepts Alice's request.
    await pumpAccount(tester, server, 'bob');
    await openFriends(tester);
    await tester.scrollUntilVisible(
      find.text('Accept'),
      200,
      scrollable: friendsScrollable,
    );
    await tester.ensureVisible(find.text('Accept'));
    await tester.pumpAndSettle();
    expect(find.text('Request inbox'), findsOneWidget);
    expect(find.text('Alice'), findsOneWidget);
    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();
    expect(find.text('No incoming requests.'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byTooltip('Remove Alice'),
      200,
      scrollable: friendsScrollable,
    );
    expect(find.byTooltip('Remove Alice'), findsOneWidget);

    // Alice taps Share -> continues through explanation -> selects Bob -> confirms Share summary.
    await pumpAccount(tester, server, 'alice');
    await openWorkoutShare(tester);
    expect(find.text('Share a workout summary?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('sharing-continue')));
    await tester.pumpAndSettle();
    expect(find.text('Share workout summary'), findsOneWidget);
    await tester.tap(find.text('Choose a friend'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bob').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share summary'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Revoke access for Bob'), findsOneWidget);

    // Bob reads the shared workout summary even after turning incoming requests off.
    await pumpAccount(tester, server, 'bob');
    await openFriends(tester);
    await tester.tap(find.byKey(const Key('friends-disable-requests')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Shared with you'),
      200,
      scrollable: friendsScrollable,
    );
    final received = find.widgetWithText(ListTile, 'Alice').last;
    await tester.scrollUntilVisible(
      received,
      200,
      scrollable: friendsScrollable,
    );
    await tester.ensureVisible(received);
    await tester.pumpAndSettle();
    await tester.tap(received);
    await tester.pumpAndSettle();
    expect(find.text('Exercises: 1'), findsOneWidget);
    expect(find.text('Repetitions: 10'), findsOneWidget);
    expect(server.readCount, 1);

    // Alice revokes access.
    await pumpAccount(tester, server, 'alice');
    await openWorkoutShare(tester);
    await tester.tap(find.byKey(const Key('sharing-continue')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Revoke access for Bob'));
    await tester.pumpAndSettle();
    expect(find.text('Revoke access for Bob?'), findsOneWidget);
    await tester.tap(find.text('Revoke access'));
    await tester.pumpAndSettle();
    expect(find.text('You haven’t shared this workout.'), findsOneWidget);

    // Bob sees no shared workout summaries.
    await pumpAccount(tester, server, 'bob');
    await openFriends(tester);
    await tester.scrollUntilVisible(
      find.text('No workout summaries shared with you.'),
      200,
      scrollable: friendsScrollable,
    );
    expect(find.text('No workout summaries shared with you.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('readWorkoutSharing parses hasUnrevokedShares with fallback', () {
    final accountWide = readWorkoutSharing({
      'sharingEnabled': false,
      'shares': <Map<String, dynamic>>[],
      'hasUnrevokedShares': true,
    });
    expect(accountWide.enabled, isFalse);
    expect(accountWide.shares, isEmpty);
    expect(accountWide.hasUnrevokedShares, isTrue);

    final legacyEmpty = readWorkoutSharing({
      'sharingEnabled': false,
      'shares': <Map<String, dynamic>>[],
    });
    expect(legacyEmpty.hasUnrevokedShares, isFalse);

    final legacyWithShare = readWorkoutSharing({
      'sharingEnabled': false,
      'shares': [
        {'id': 's1', 'recipientUid': 'bob', 'displayName': 'Bob'},
      ],
    });
    expect(legacyWithShare.hasUnrevokedShares, isTrue);
  });

  testWidgets(
    'WorkoutSharingDialog confirms resuming when another workout has unrevoked shares',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final server = _FriendSharingServer()
        ..friends = true
        ..shared = false
        ..hasOtherUnrevokedShares = true
        ..setPrefs(
          'alice',
          const UserPreferences(
            allowFriendRequests: false,
            allowWorkoutSharing: false,
            friendRequestsPromptAnswered: true,
            workoutSharingPromptDismissed: false,
          ),
        );

      await pumpAccount(tester, server, 'alice');
      await openWorkoutShare(tester);

      // Explanation appears with paused/unrevoked shares notice despite 0 shares on this workout.
      expect(find.text('Share a workout summary?'), findsOneWidget);
      expect(
        find.textContaining('previously unrevoked shares'),
        findsOneWidget,
      );

      // Tapping Continue prompts the confirmation dialog before re-enabling sharing.
      await tester.tap(find.byKey(const Key('sharing-continue')));
      await tester.pumpAndSettle();
      expect(find.text('Resume workout sharing?'), findsOneWidget);
      expect(server.prefsFor('alice').allowWorkoutSharing, isFalse);

      // Choosing Keep paused leaves sharing paused.
      await tester.tap(find.text('Keep paused'));
      await tester.pumpAndSettle();
      expect(find.text('Resume workout sharing?'), findsNothing);
      expect(server.prefsFor('alice').allowWorkoutSharing, isFalse);

      // Confirming Resume enables sharing and advances without auto-sharing.
      await tester.tap(find.byKey(const Key('sharing-continue')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-resume-sharing')));
      await tester.pumpAndSettle();
      expect(server.prefsFor('alice').allowWorkoutSharing, isTrue);
      expect(server.shared, isFalse);
      expect(find.text('Share workout summary'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'FriendsScreen action buttons meet 48dp minimum touch target height',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final server = _FriendSharingServer()
        ..pending = true
        ..setPrefs(
          'bob',
          const UserPreferences(
            allowFriendRequests: true,
            allowWorkoutSharing: true,
            friendRequestsPromptAnswered: true,
            workoutSharingPromptDismissed: true,
          ),
        );

      await pumpAccount(tester, server, 'bob');
      await openFriends(tester);

      final friendsScrollable = find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first;

      Future<void> expectMinHeight48(Finder finder) async {
        await tester.scrollUntilVisible(
          finder,
          200,
          scrollable: friendsScrollable,
        );
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        final size = tester.getSize(finder);
        expect(size.height, greaterThanOrEqualTo(48));
        expect(size.width, greaterThanOrEqualTo(48));
      }

      final addFriendButton = find.ancestor(
        of: find.text('Add friend'),
        matching: find.byWidgetPredicate((w) => w is FilledButton),
      );
      await expectMinHeight48(addFriendButton);
      await expectMinHeight48(
        find.byKey(const Key('friends-disable-requests')),
      );
      await expectMinHeight48(find.byKey(const Key('friends-pause-sharing')));
      await expectMinHeight48(find.widgetWithText(FilledButton, 'Accept'));
      await expectMinHeight48(find.widgetWithText(OutlinedButton, 'Reject'));

      // Verify bottom sheet buttons and friend code TextField maxLength.
      await tester.scrollUntilVisible(
        addFriendButton,
        -200,
        scrollable: friendsScrollable,
      );
      await tester.ensureVisible(addFriendButton);
      await tester.pumpAndSettle();
      await tester.tap(addFriendButton);
      await tester.pumpAndSettle();

      expect(tester.widget<TextField>(find.byType(TextField)).maxLength, 128);
      expect(
        tester.getSize(find.widgetWithText(OutlinedButton, 'Cancel')).height,
        greaterThanOrEqualTo(48),
      );
      expect(
        tester
            .getSize(find.widgetWithText(FilledButton, 'Send request'))
            .height,
        greaterThanOrEqualTo(48),
      );
      expect(tester.takeException(), isNull);
    },
  );
}

class _SignedInAccount extends FakeAuthRepository {
  _SignedInAccount(this.uid);

  final String uid;

  @override
  AuthUser get currentUser => AuthUser(uid: uid, email: '$uid@example.com');

  @override
  Stream<AuthUser?> authStateChanges() => Stream.value(currentUser);
}

class _FriendSharingServer {
  bool removed = false;
  final messages = [ChatMessage(1, 'alice', 'Alice', 'Ready?', DateTime(2026))];
  bool pending = false;
  bool friends = false;
  bool shared = false;
  bool hasOtherUnrevokedShares = false;
  int readCount = 0;
  bool failPrefUpdate = false;
  bool failShare = false;
  final Map<String, UserPreferences> _prefsByUid = {};

  UserPreferences prefsFor(String uid) =>
      _prefsByUid[uid] ?? const UserPreferences();

  void setPrefs(String uid, UserPreferences prefs) {
    _prefsByUid[uid] = prefs;
  }
}

class _AccountPreferencesRepository extends GoalsPreferencesRepository {
  _AccountPreferencesRepository(this.server, this.uid) : super(Dio());

  final _FriendSharingServer server;
  final String uid;

  @override
  Future<UserPreferences> loadPreferences() async => server.prefsFor(uid);

  @override
  Future<UserPreferences> updatePreferences(Map<String, Object?> patch) async {
    if (server.failPrefUpdate) {
      throw StateError('Failed to save preferences');
    }
    final next = server
        .prefsFor(uid)
        .copyWith(
          allowFriendRequests: patch['allowFriendRequests'] as bool?,
          allowWorkoutSharing: patch['allowWorkoutSharing'] as bool?,
          friendRequestsPromptAnswered:
              patch['friendRequestsPromptAnswered'] as bool?,
          workoutSharingPromptDismissed:
              patch['workoutSharingPromptDismissed'] as bool?,
        );
    server.setPrefs(uid, next);
    return next;
  }
}

class _AcceptedCommunitySafetyRepository extends CommunitySafetyRepository {
  _AcceptedCommunitySafetyRepository() : super(Dio());

  @override
  Future<({String version, bool accepted})> terms(String uid) async =>
      (version: '2026-12-22', accepted: true);
}

class _AccountFriendSharingRepository extends FriendSharingRepository {
  @override
  Future<List<ChatGroup>> groups(String uid) async => [
    const ChatGroup('one', 'Runners', 'alice', {
      'alice': 'Alice',
      'bob': 'Bob',
    }),
  ];

  @override
  Future<List<ChatMessage>> messages(
    String uid,
    String group, {
    int? before,
    int? after,
  }) async {
    if (server.removed) {
      final request = RequestOptions(path: '/messages');
      throw DioException(
        requestOptions: request,
        response: Response(requestOptions: request, statusCode: 404),
      );
    }
    return server.messages
        .where((message) => message.id > (after ?? 0))
        .toList();
  }

  @override
  Future<void> sendMessage(String uid, String group, String text) async {
    server.messages.add(ChatMessage(2, uid, 'Bob', text, DateTime(2026)));
  }

  _AccountFriendSharingRepository(this.server, this.uid) : super(Dio());

  final _FriendSharingServer server;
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
    final status = server.friends
        ? FriendStatus.friend
        : alice
        ? FriendStatus.outgoing
        : FriendStatus.incoming;
    return [
      if (server.pending || server.friends)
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
    if (!server.prefsFor(friendCode).allowFriendRequests) {
      throw StateError('Recipient does not accept friend requests');
    }
    server.pending = true;
  }

  @override
  Future<void> respond(String id, {required bool accept}) async {
    server.pending = false;
    server.friends = accept;
  }

  @override
  Future<WorkoutSharing> workoutSharing(String workoutId) async {
    final enabled = server.prefsFor(uid).allowWorkoutSharing;
    final shares = [if (uid == 'alice' && server.shared) _recipient];
    return WorkoutSharing(
      enabled,
      shares,
      hasUnrevokedShares:
          shares.isNotEmpty ||
          (uid == 'alice' && server.hasOtherUnrevokedShares),
    );
  }

  @override
  Future<void> shareWorkout(String workoutId, String recipientUid) async {
    if (server.failShare) {
      throw StateError('Share request failed');
    }
    if (!server.prefsFor(uid).allowWorkoutSharing) {
      throw StateError('Sharing disabled');
    }
    server.shared = true;
  }

  @override
  Future<void> revokeShare(String workoutId, String shareId) async {
    server.shared = false;
  }

  @override
  Future<List<SharedWorkout>> receivedWorkouts() async => [
    if (uid == 'bob' &&
        server.shared &&
        server.prefsFor('alice').allowWorkoutSharing)
      _summary,
  ];

  @override
  Future<SharedWorkout> receivedWorkout(String shareId) async {
    if (!(uid == 'bob' &&
        server.shared &&
        server.prefsFor('alice').allowWorkoutSharing)) {
      throw StateError('Unavailable');
    }
    server.readCount++;
    return _summary;
  }
}
