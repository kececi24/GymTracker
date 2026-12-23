enum JointInvitationStatus { pending, accepted, declined }

/// One invitation to a shared session, described from the signed-in side.
class JointInvitation {
  const JointInvitation({
    required this.id,
    required this.sessionId,
    required this.participantUid,
    required this.participantName,
    required this.isOrganizer,
    required this.status,
    required this.startAtUtc,
    this.programName,
    this.isCancelled = false,
    this.isCompleted = false,
  });

  final String id;
  final String sessionId;

  /// The other person: the invitee for an organizer, else the organizer.
  final String participantUid;
  final String participantName;

  /// Whether the signed-in user owns the session.
  final bool isOrganizer;
  final JointInvitationStatus status;
  final DateTime startAtUtc;
  final String? programName;
  final bool isCancelled;
  final bool isCompleted;

  bool get isOpen => !isCancelled && !isCompleted;
  bool get canRespond =>
      isOpen && !isOrganizer && status == JointInvitationStatus.pending;

  /// Only the organizer and accepted invitees may cancel a shared session.
  bool get canCancel =>
      isOpen && (isOrganizer || status == JointInvitationStatus.accepted);

  String get statusLabel {
    if (isCancelled) return 'Cancelled';
    return switch (status) {
      JointInvitationStatus.pending => 'Pending',
      JointInvitationStatus.accepted => 'Accepted',
      JointInvitationStatus.declined => 'Declined',
    };
  }
}

/// The server refused a joint-workout request and explained why.
class JointWorkoutRejected implements Exception {
  const JointWorkoutRejected(this.message);

  final String message;
}

abstract interface class JointWorkoutRepository {
  /// Invitations the user sent or received.
  Future<List<JointInvitation>> invitations();

  /// Safe to repeat: the server keeps one invitation per session and person.
  Future<void> invite(String sessionId, String inviteeUid);
  Future<void> respond(String invitationId, {required bool accept});
  Future<void> cancelForEveryone(String sessionId);
}
