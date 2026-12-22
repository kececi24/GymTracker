import 'package:flutter/foundation.dart';

import '../../data/plan_timezone.dart';
import '../../domain/joint_workouts.dart';

/// Loads the user's joint-workout invitations and changes them.
class JointWorkoutsController extends ChangeNotifier {
  JointWorkoutsController(this._repository);

  final JointWorkoutRepository _repository;
  List<JointInvitation> _invitations = const [];
  bool _loadFailed = false;
  bool _saving = false;
  int _generation = 0;
  bool _disposed = false;

  bool get loadFailed => _loadFailed;
  bool get saving => _saving;

  /// People invited to one of the user's own sessions.
  List<JointInvitation> sentFor(String sessionId) => [
    for (final invitation in _invitations)
      if (invitation.isOrganizer && invitation.sessionId == sessionId)
        invitation,
  ];

  /// Invitations from other people that start on [date] in [timezone].
  List<JointInvitation> receivedOn(DateTime date, String timezone) => [
    for (final invitation in _invitations)
      if (!invitation.isOrganizer)
        if (planLocalNow(timezone, instant: invitation.startAtUtc)
            case DateTime(:final year, :final month, :final day)
            when year == date.year && month == date.month && day == date.day)
          invitation,
  ];

  /// Received sessions the user may still attend, for calendar markers.
  int plannedCountOn(DateTime date, String timezone) =>
      receivedOn(date, timezone)
          .where(
            (invitation) =>
                !invitation.isCancelled &&
                invitation.status != JointInvitationStatus.declined,
          )
          .length;

  /// Returns whether the invitations are now known to be up to date.
  Future<bool> refresh() async {
    if (_disposed) return false;
    final generation = ++_generation;
    try {
      final invitations = await _repository.invitations();
      if (_disposed || generation != _generation) return false;
      _invitations = invitations;
      _loadFailed = false;
    } catch (_) {
      if (_disposed || generation != _generation) return false;
      _loadFailed = true;
    }
    notifyListeners();
    return !_loadFailed;
  }

  /// Each action returns `null` on success or a message to show.
  Future<String?> invite(String sessionId, String inviteeUid) =>
      _run(() => _repository.invite(sessionId, inviteeUid));

  Future<String?> respond(JointInvitation invitation, {required bool accept}) =>
      _run(() => _repository.respond(invitation.id, accept: accept));

  Future<String?> cancelForEveryone(String sessionId) =>
      _run(() => _repository.cancelForEveryone(sessionId));

  Future<String?> _run(Future<void> Function() request) async {
    if (_disposed || _saving) return 'Another change is still being saved.';
    _saving = true;
    notifyListeners();
    String? error;
    try {
      await request();
    } on JointWorkoutRejected catch (rejection) {
      error = rejection.message;
    } catch (_) {
      error = 'Could not save the change. Check your connection.';
    }
    // The other person may have changed the invitation, so reload either way.
    await refresh();
    if (_disposed) return error;
    _saving = false;
    notifyListeners();
    return error;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
