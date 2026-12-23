import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/plan/data/api_joint_workout_repository.dart';
import 'package:gymtracker/features/plan/domain/joint_workouts.dart';
import 'package:gymtracker/features/plan/domain/plan_models.dart';
import 'package:gymtracker/features/plan/plan_providers.dart';
import 'package:gymtracker/features/plan/presentation/screens/plan_page.dart';
import 'package:gymtracker/features/profile/data/friend_sharing_repository.dart';
import 'package:gymtracker/features/profile/domain/friend_sharing_models.dart';

import 'support/test_harness.dart';

final _now = DateTime.utc(2026, 12, 20, 9);
final _start = DateTime.utc(2026, 12, 20, 18);
const _names = {'olivia': 'Olivia', 'ivan': 'Ivan', 'sam': 'Sam'};

class _Invitation {
  _Invitation(this.id, this.sessionId, this.invitee);

  final String id;
  final String sessionId;
  final String invitee;
  JointInvitationStatus status = JointInvitationStatus.pending;
}

/// Olivia owns every session. Follows the rules in `docs/API_Reference.md`.
class _JointServer {
  final Map<String, DateTime?> cancelledAt = {};
  final Set<String> completed = {};
  final List<_Invitation> invitations = [];
  final List<String> ordinaryCancels = [];
  bool loseNextResponse = false;
  bool offline = false;

  /// Holds invitation loads until completed.
  Completer<void>? stalled;

  void addSession(String id) => cancelledAt[id] = null;

  _Invitation invite(String session, String invitee) {
    final existing = invitations.where(
      (item) => item.sessionId == session && item.invitee == invitee,
    );
    if (existing.isNotEmpty) return existing.first;
    final created = _Invitation(
      'invite-${invitations.length + 1}',
      session,
      invitee,
    );
    invitations.add(created);
    return created;
  }
}

class _JointAccount implements JointWorkoutRepository {
  _JointAccount(this.server, this.uid);

  final _JointServer server;
  final String uid;

  void _reach() {
    if (server.offline) throw StateError('offline');
  }

  void _respondToCaller() {
    if (server.loseNextResponse) {
      server.loseNextResponse = false;
      throw StateError('response lost');
    }
  }

  @override
  Future<List<JointInvitation>> invitations() async {
    _reach();
    await server.stalled?.future;
    return [
      for (final item in server.invitations)
        if (uid == 'olivia' || item.invitee == uid)
          JointInvitation(
            id: item.id,
            sessionId: item.sessionId,
            participantUid: uid == 'olivia' ? item.invitee : 'olivia',
            participantName: _names[uid == 'olivia' ? item.invitee : 'olivia']!,
            isOrganizer: uid == 'olivia',
            status: item.status,
            startAtUtc: _start,
            programName: 'Leg Day',
            isCancelled: server.cancelledAt[item.sessionId] != null,
            isCompleted: server.completed.contains(item.sessionId),
          ),
    ];
  }

  @override
  Future<void> invite(String sessionId, String inviteeUid) async {
    _reach();
    server.invite(sessionId, inviteeUid);
    _respondToCaller();
  }

  @override
  Future<void> respond(String invitationId, {required bool accept}) async {
    _reach();
    final item = server.invitations.singleWhere((i) => i.id == invitationId);
    if (server.cancelledAt[item.sessionId] != null) {
      throw const JointWorkoutRejected(
        'A cancelled shared session cannot accept a new response.',
      );
    }
    item.status = accept
        ? JointInvitationStatus.accepted
        : JointInvitationStatus.declined;
  }

  @override
  Future<void> cancelForEveryone(String sessionId) async {
    _reach();
    server.cancelledAt[sessionId] = _now;
  }
}

class _PlanAccount extends FakePlanRepository {
  _PlanAccount(this.server, this.uid);

  final _JointServer server;
  final String uid;
  int reminderRegistrations = 0;

  @override
  Future<List<ScheduledSession>> sessions(DateTime from, DateTime to) async => [
    if (uid == 'olivia')
      for (final MapEntry(:key, :value) in server.cancelledAt.entries)
        ScheduledSession(
          id: key,
          localStart: _start,
          cancelledAtUtc: value,
          completedWorkoutId: server.completed.contains(key) ? 'done' : null,
        ),
  ];

  @override
  Future<void> cancel(String id) async {
    server.ordinaryCancels.add(id);
    server.cancelledAt[id] = _now;
  }

  @override
  Future<bool> registerReminders() async {
    reminderRegistrations++;
    return true;
  }
}

class _Friends extends FriendSharingRepository {
  _Friends(this.connections) : super(Dio());

  final List<FriendConnection> connections;

  @override
  Future<List<FriendConnection>> friends() async => connections;
}

const _oliviasFriends = [
  FriendConnection('1', 'ivan', 'Ivan', FriendStatus.friend),
  FriendConnection('2', 'sam', 'Sam', FriendStatus.friend),
  FriendConnection('3', 'stranger', 'Requester', FriendStatus.incoming),
];

Future<_PlanAccount> _openPlan(
  WidgetTester tester,
  _JointServer server,
  String uid, {
  List<FriendConnection> friends = _oliviasFriends,
  PlanPreferences preferences = const PlanPreferences(),
  double textScale = 1,
}) async {
  final plan = _PlanAccount(server, uid);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        planRepositoryProvider.overrideWithValue(plan),
        jointWorkoutRepositoryProvider.overrideWithValue(
          _JointAccount(server, uid),
        ),
        friendSharingRepositoryProvider.overrideWithValue(_Friends(friends)),
        planLocalNowProvider.overrideWithValue((_) => _now),
        planPreferencesLoaderProvider.overrideWithValue(
          () async => preferences,
        ),
      ],
      child: MaterialApp(
        theme: buildGymTheme(Brightness.dark),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: PlanPage(onStart: (_, _) {}),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return plan;
}

/// Scrolls the frontmost list until a lazily built [finder] appears.
Future<void> _show(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      150,
      scrollable: find
          .byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                axisDirectionToAxis(widget.axisDirection) == Axis.vertical,
          )
          .last,
    );
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await _show(tester, finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _inviteFriend(WidgetTester tester, String uid) async {
  await _tap(tester, _key('joint-invite-session'));
  await _tap(tester, _key('joint-invite-friend-$uid'));
}

void main() {
  testWidgets(
    'two accounts invite, accept, see status, and cancel for everyone',
    (tester) async {
      final server = _JointServer()..addSession('session');

      await _openPlan(tester, server, 'olivia');
      await _tap(tester, _key('joint-invite-session'));
      expect(find.text('Requester'), findsNothing);
      await _tap(tester, _key('joint-invite-friend-ivan'));
      expect(find.text('Invitation sent to Ivan.'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
      expect(server.invitations, hasLength(1));

      final ivan = await _openPlan(tester, server, 'ivan');
      expect(find.text('With Olivia · 6:00 PM'), findsOneWidget);
      expect(find.text('Leg Day'), findsOneWidget);
      expect(find.text('RECOVERY DAY'), findsNothing);
      expect(_key('joint-cancel-invite-1'), findsNothing);
      await _tap(tester, _key('joint-accept-invite-1'));
      expect(find.text('Accepted'), findsOneWidget);
      expect(find.textContaining('Your log stays separate'), findsOneWidget);
      expect(ivan.reminderRegistrations, 1);

      await _openPlan(tester, server, 'olivia');
      expect(find.text('Accepted'), findsOneWidget);

      await _openPlan(tester, server, 'ivan');
      await _tap(tester, _key('joint-cancel-invite-1'));
      expect(find.text('Cancel for everyone?'), findsOneWidget);
      expect(
        find.textContaining('Olivia and anyone else invited'),
        findsOneWidget,
      );
      await _tap(tester, _key('plan-cancel-session-confirm'));
      expect(find.text('Cancelled'), findsOneWidget);
      expect(_key('joint-cancel-invite-1'), findsNothing);

      await _openPlan(tester, server, 'olivia');
      await _show(tester, find.text('Cancelled'));
      expect(_key('joint-invite-session'), findsNothing);
    },
  );

  testWidgets('declining needs no reminder and offers no cancellation', (
    tester,
  ) async {
    final server = _JointServer()
      ..addSession('session')
      ..invite('session', 'ivan');
    final ivan = await _openPlan(tester, server, 'ivan');
    await _tap(tester, _key('joint-decline-invite-1'));
    expect(find.text('Declined'), findsOneWidget);
    expect(_key('joint-cancel-invite-1'), findsNothing);
    expect(ivan.reminderRegistrations, 0);
  });

  testWidgets('accepting with reminders off does not register the device', (
    tester,
  ) async {
    final server = _JointServer()
      ..addSession('session')
      ..invite('session', 'ivan');
    final ivan = await _openPlan(
      tester,
      server,
      'ivan',
      preferences: const PlanPreferences(remindersEnabled: false),
    );
    await _tap(tester, _key('joint-accept-invite-1'));
    expect(find.text('Accepted'), findsOneWidget);
    expect(ivan.reminderRegistrations, 0);
  });

  testWidgets('a lost invite response can be retried without a duplicate', (
    tester,
  ) async {
    final server = _JointServer()
      ..addSession('session')
      ..loseNextResponse = true;
    await _openPlan(tester, server, 'olivia');
    await _inviteFriend(tester, 'ivan');
    expect(find.textContaining('Could not save the change'), findsOneWidget);
    await _tap(tester, _key('joint-invite-friend-ivan'));
    expect(server.invitations, hasLength(1));
    expect(find.text('Invitation sent to Ivan.'), findsOneWidget);

    await _tap(tester, _key('joint-invite-session'));
    final invited = tester.widget<ListTile>(_key('joint-invite-friend-ivan'));
    expect(invited.enabled, isFalse);
  });

  testWidgets('organizer cancels a shared session for the invited people', (
    tester,
  ) async {
    final server = _JointServer()..addSession('session');
    server.invite('session', 'ivan');
    server.invite('session', 'sam').status = JointInvitationStatus.declined;
    await _openPlan(tester, server, 'olivia');
    await _tap(tester, find.byTooltip('Manage session'));
    await _tap(tester, find.text('Cancel session'));
    expect(find.textContaining('cancelled for Ivan.'), findsOneWidget);
    await _tap(tester, _key('plan-cancel-session-confirm'));
    expect(server.cancelledAt['session'], isNotNull);
    expect(server.ordinaryCancels, isEmpty);
  });

  testWidgets('a session without invitations keeps ordinary cancellation', (
    tester,
  ) async {
    final server = _JointServer()..addSession('session');
    await _openPlan(tester, server, 'olivia');
    await _tap(tester, find.byTooltip('Manage session'));
    await _tap(tester, find.text('Cancel session'));
    expect(find.text('Cancel workout?'), findsOneWidget);
    expect(find.textContaining('could not check'), findsNothing);
    await _tap(tester, _key('plan-cancel-session-confirm'));
    expect(server.ordinaryCancels, ['session']);
  });

  testWidgets('cancelling warns about others when invitations are unknown', (
    tester,
  ) async {
    final server = _JointServer()..addSession('session');
    server.invite('session', 'ivan').status = JointInvitationStatus.accepted;
    server.offline = true;
    await _openPlan(tester, server, 'olivia');

    Future<void> openCancel() async {
      await _tap(tester, find.byTooltip('Manage session'));
      await _tap(tester, find.text('Cancel session'));
    }

    await openCancel();
    expect(find.text('Cancel workout?'), findsOneWidget);
    expect(
      find.textContaining('it will be cancelled for them too'),
      findsOneWidget,
    );
    await _tap(tester, _key('plan-cancel-session-keep'));
    expect(server.cancelledAt['session'], isNull);

    // A load that never finishes gives the same warning after a short wait.
    server
      ..offline = false
      ..stalled = Completer<void>();
    await tester.tap(find.byTooltip('Manage session'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel session'));
    await tester.pumpAndSettle();
    expect(find.text('Cancel workout?'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('it will be cancelled for them too'),
      findsOneWidget,
    );
    await _tap(tester, _key('plan-cancel-session-keep'));
    server.stalled = null;

    // Once the invitations load, the dialog names the people affected.
    await openCancel();
    expect(find.text('Cancel for everyone?'), findsOneWidget);
    expect(find.textContaining('cancelled for Ivan.'), findsOneWidget);
    await _tap(tester, _key('plan-cancel-session-confirm'));
    expect(server.cancelledAt['session'], isNotNull);
    expect(server.ordinaryCancels, isEmpty);
  });

  testWidgets('a stale answer shows the reason and the current state', (
    tester,
  ) async {
    final server = _JointServer()
      ..addSession('session')
      ..invite('session', 'ivan');
    await _openPlan(tester, server, 'ivan');
    server.cancelledAt['session'] = _now;
    await _tap(tester, _key('joint-accept-invite-1'));
    expect(find.textContaining('cancelled shared session'), findsOneWidget);
    expect(find.text('Cancelled'), findsOneWidget);
    expect(_key('joint-accept-invite-1'), findsNothing);
  });

  testWidgets('a finished session cannot be shared or cancelled', (
    tester,
  ) async {
    final server = _JointServer()
      ..addSession('session')
      ..completed.add('session');
    server.invite('session', 'ivan').status = JointInvitationStatus.accepted;
    await _openPlan(tester, server, 'ivan');
    expect(find.text('Finished by Olivia'), findsOneWidget);
    expect(_key('joint-cancel-invite-1'), findsNothing);
    await _openPlan(tester, server, 'olivia');
    expect(_key('joint-invite-session'), findsNothing);
  });

  testWidgets('the calendar still works when joint workouts fail to load', (
    tester,
  ) async {
    final server = _JointServer()
      ..addSession('session')
      ..offline = true;
    await _openPlan(tester, server, 'olivia');
    expect(find.text('START WORKOUT'), findsOneWidget);
    await _show(
      tester,
      find.textContaining('Joint workouts could not be updated'),
    );
  });

  testWidgets('month view shows invitations, and no friends is explained', (
    tester,
  ) async {
    final server = _JointServer()
      ..addSession('session')
      ..invite('session', 'ivan');
    await _openPlan(tester, server, 'ivan');
    await _tap(tester, find.byKey(const Key('plan-open-calendar')));
    await _show(tester, _key('joint-invitation-invite-1'));

    await _openPlan(tester, server, 'olivia', friends: const []);
    await _tap(tester, find.byKey(const Key('plan-open-calendar')));
    await _tap(tester, _key('joint-invite-session'));
    expect(
      find.textContaining('Add a friend from your profile'),
      findsOneWidget,
    );
  });

  testWidgets('cards and invite sheet fit a small phone at 200% text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    final server = _JointServer()
      ..addSession('session')
      ..invite('session', 'ivan');
    await _openPlan(tester, server, 'ivan', textScale: 2);
    await _show(tester, _key('joint-accept-invite-1'));
    expect(
      tester.getSize(_key('joint-accept-invite-1')).height,
      greaterThanOrEqualTo(48),
    );
    await _tap(tester, _key('joint-accept-invite-1'));
    expect(tester.takeException(), isNull);
    await _openPlan(tester, server, 'olivia', textScale: 2);
    await _tap(tester, _key('joint-invite-session'));
    expect(find.byKey(const Key('joint-invite-sheet')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('API repository follows the documented contract', () async {
    final adapter = _RecordingAdapter();
    final repository = ApiJointWorkoutRepository(
      Dio(BaseOptions(baseUrl: 'http://test.local'))
        ..httpClientAdapter = adapter,
      getAuthToken: () async => 'token',
    );
    final invitation = (await repository.invitations()).single;
    expect(invitation.isOrganizer, isFalse);
    expect(invitation.participantName, 'Olivia');
    expect(invitation.startAtUtc, DateTime.utc(2026, 12, 20, 18));
    expect(invitation.canCancel, isTrue);

    await repository.invite('s1', 'ivan');
    await repository.respond('i1', accept: false);
    adapter.status = 409;
    await expectLater(
      repository.cancelForEveryone('s1'),
      throwsA(
        isA<JointWorkoutRejected>().having(
          (error) => error.message,
          'message',
          'Refused.',
        ),
      ),
    );
    expect(adapter.requests, [
      'GET /api/joint-workout-invitations null',
      'POST /api/scheduled-sessions/s1/invitations {inviteeUid: ivan}',
      'PUT /api/joint-workout-invitations/i1/response {decision: declined}',
      'DELETE /api/joint-workouts/s1 null',
    ]);
  });
}

class _RecordingAdapter implements HttpClientAdapter {
  final List<String> requests = [];
  int status = 200;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add('${options.method} ${options.path} ${options.data}');
    final Object body = status == 409
        ? {'error': 'Refused.'}
        : options.method == 'GET'
        ? [
            {
              'id': 'i1',
              'sessionId': 's1',
              'participantUid': 'olivia',
              'role': 'invitee',
              'status': 'accepted',
              'startAtUtc': '2026-12-20T18:00:00+00:00',
              'displayTimezone': 'UTC',
              'cancelledAtUtc': null,
              'createdAtUtc': '2026-12-19T18:00:00+00:00',
              'respondedAtUtc': '2026-12-19T19:00:00+00:00',
              'participantDisplayName': 'Olivia',
              'programName': null,
              'isCompleted': false,
            },
          ]
        : <String, Object?>{};
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
