enum FriendStatus { incoming, outgoing, friend }

class ChatGroup {
  const ChatGroup(this.id, this.name, this.creatorUid, this.members);
  final String id;
  final String name;
  final String creatorUid;
  final Map<String, String> members;
}

class ChatMessage {
  const ChatMessage(
    this.id,
    this.senderUid,
    this.displayName,
    this.text,
    this.sentAt,
  );
  final int id;
  final String senderUid;
  final String displayName;
  final String text;
  final DateTime sentAt;
}

class FriendConnection {
  const FriendConnection(this.id, this.userUid, this.displayName, this.status);

  final String id;
  final String userUid;
  final String displayName;
  final FriendStatus status;
}

class WorkoutSharing {
  WorkoutSharing(this.enabled, this.shares, {bool? hasUnrevokedShares})
    : hasUnrevokedShares = hasUnrevokedShares ?? shares.isNotEmpty;

  final bool enabled;
  final List<WorkoutShareRecipient> shares;
  final bool hasUnrevokedShares;
}

class WorkoutShareRecipient {
  const WorkoutShareRecipient(this.id, this.recipientUid, this.displayName);

  final String id;
  final String recipientUid;
  final String displayName;
}

class SharedWorkout {
  const SharedWorkout({
    required this.id,
    required this.ownerName,
    required this.performedAt,
    required this.exerciseCount,
    required this.setCount,
    required this.totalRepetitions,
  });

  final String id;
  final String ownerName;
  final DateTime performedAt;
  final int exerciseCount;
  final int setCount;
  final int totalRepetitions;
}

String friendDisplayName(String name) =>
    name.trim().isEmpty ? 'GymVia user' : name;
