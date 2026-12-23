import 'package:flutter/foundation.dart';

import 'coach_purpose.dart';

typedef CoachReceiptSet = ({int reps, double? loadKg});
typedef CoachReceiptExercise = ({String name, List<CoachReceiptSet> sets});
typedef CoachProgramReceipt = ({
  String id,
  String name,
  List<String> exercises,
  DateTime savedAt,
});

DateTime coachWorkoutPerformedAt(DateTime date, DateTime now) {
  if (date.year == now.year && date.month == now.month && date.day == now.day) {
    return now;
  }
  return DateTime(date.year, date.month, date.day, 12);
}

@immutable
class CoachWorkoutReceipt {
  const CoachWorkoutReceipt({
    required this.operationId,
    required this.savedAt,
    required this.workoutDate,
    required this.exercises,
  });

  final String operationId;
  final DateTime savedAt;
  final DateTime workoutDate;
  final List<CoachReceiptExercise> exercises;

  factory CoachWorkoutReceipt.fromJson(Map<String, dynamic> json) =>
      CoachWorkoutReceipt(
        operationId: json['operationId'] as String,
        savedAt: DateTime.parse(json['savedAt'] as String),
        workoutDate: DateTime.parse(json['workoutDate'] as String),
        exercises: [
          for (final exercise in (json['exercises'] as List).cast<Map>())
            (
              name: exercise['name'] as String,
              sets: [
                for (final set in (exercise['sets'] as List).cast<Map>())
                  (
                    reps: set['reps'] as int,
                    loadKg: (set['loadKg'] as num?)?.toDouble(),
                  ),
              ],
            ),
        ],
      );

  Map<String, Object?> toJson() => {
    'operationId': operationId,
    'savedAt': savedAt.toUtc().toIso8601String(),
    'workoutDate': workoutDate.toIso8601String(),
    'exercises': [
      for (final exercise in exercises)
        {
          'name': exercise.name,
          'sets': [
            for (final set in exercise.sets)
              {'reps': set.reps, 'loadKg': set.loadKg},
          ],
        },
    ],
  };
}

@immutable
class CoachStatus {
  const CoachStatus({required this.available, required this.purposes});

  final bool available;
  final List<String> purposes;

  factory CoachStatus.fromJson(Map<String, dynamic> json) => CoachStatus(
    available: json['available'] == true,
    purposes: ((json['purposes'] as List?) ?? const [])
        .map((e) => e.toString())
        .toList(),
  );
}

@immutable
class CoachConversationSummary {
  const CoachConversationSummary({
    required this.id,
    required this.purpose,
    required this.createdAtUtc,
    required this.updatedAtUtc,
  });

  final String id;
  final String purpose;
  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;

  factory CoachConversationSummary.fromJson(Map<String, dynamic> json) =>
      CoachConversationSummary(
        id: json['id'] as String,
        purpose: json['purpose'] as String? ?? 'legacy',
        createdAtUtc:
            DateTime.tryParse(json['createdAtUtc'] as String? ?? '')?.toUtc() ??
            DateTime.now().toUtc(),
        updatedAtUtc:
            DateTime.tryParse(json['updatedAtUtc'] as String? ?? '')?.toUtc() ??
            DateTime.now().toUtc(),
      );
}

@immutable
class CoachMessageItem {
  const CoachMessageItem({
    this.id,
    required this.role,
    required this.text,
    required this.createdAtUtc,
    this.imageData,
    this.imageMimeType,
    this.program,
    this.workoutReceipt,
    this.programReceipt,
  });

  final String? id;
  final String role;
  final String text;
  final DateTime createdAtUtc;
  final String? imageData;
  final String? imageMimeType;
  final Map<String, dynamic>? program;
  final CoachWorkoutReceipt? workoutReceipt;
  final CoachProgramReceipt? programReceipt;

  factory CoachMessageItem.fromWorkoutReceipt(CoachWorkoutReceipt receipt) =>
      CoachMessageItem(
        role: 'assistant',
        text: 'Your workout was saved.',
        createdAtUtc: receipt.savedAt,
        workoutReceipt: receipt,
      );

  factory CoachMessageItem.fromProgramReceipt(CoachProgramReceipt receipt) =>
      CoachMessageItem(
        role: 'assistant',
        text: 'Workout saved to My Programs.',
        createdAtUtc: receipt.savedAt,
        programReceipt: receipt,
      );

  bool get isUser => role == 'user';

  factory CoachMessageItem.fromJson(Map<String, dynamic> json) =>
      CoachMessageItem(
        id: json['id'] as String?,
        role: json['role'] as String? ?? 'assistant',
        text: json['text'] as String? ?? '',
        createdAtUtc:
            DateTime.tryParse(json['createdAtUtc'] as String? ?? '')?.toUtc() ??
            DateTime.now().toUtc(),
        imageData: json['imageData'] as String?,
        imageMimeType: json['imageMimeType'] as String?,
        program: json['program'] as Map<String, dynamic>?,
      );
}

@immutable
class CoachConversationDetail {
  const CoachConversationDetail({
    required this.id,
    required this.purpose,
    required this.messages,
    this.pendingProgramDrafts,
  });

  final String id;
  final String purpose;
  final List<CoachMessageItem> messages;

  /// Null for servers that do not implement recoverable program drafts.
  final List<Map<String, dynamic>>? pendingProgramDrafts;

  factory CoachConversationDetail.fromJson(Map<String, dynamic> json) =>
      CoachConversationDetail(
        id: json['id'] as String,
        purpose: json['purpose'] as String? ?? 'legacy',
        pendingProgramDrafts: (json['pendingProgramDrafts'] as List?)
            ?.cast<Map<String, dynamic>>(),
        messages: ((json['messages'] as List?) ?? const [])
            .map(
              (item) => CoachMessageItem.fromJson(
                Map<String, dynamic>.from(item as Map),
              ),
            )
            .toList(),
      );
}

@immutable
class CoachPermissionState {
  const CoachPermissionState({
    required this.purpose,
    required this.status,
    required this.granted,
    this.updatedAtUtc,
  });

  final CoachPurpose purpose;
  final String status; // unset | granted | declined | revoked
  final bool granted;
  final DateTime? updatedAtUtc;

  bool get isUnset => status == 'unset';
  bool get isDeclinedOrRevoked => status == 'declined' || status == 'revoked';

  factory CoachPermissionState.fromJson(Map<String, dynamic> json) =>
      CoachPermissionState(
        purpose:
            CoachPurpose.tryParse(json['purpose'] as String?) ??
            CoachPurpose.logging,
        status: json['status'] as String? ?? 'unset',
        granted: json['granted'] == true,
        updatedAtUtc: DateTime.tryParse(json['updatedAtUtc'] as String? ?? '')
            ?.toUtc(),
      );
}

@immutable
class CoachSendResult {
  const CoachSendResult({
    required this.text,
    required this.createdAtUtc,
    required this.purpose,
    required this.limitedContext,
    required this.permissionStatus,
    this.assistantMessageId,
    this.program,
    this.programs = const [],
  });

  final String text;
  final DateTime createdAtUtc;
  final String purpose;
  final bool limitedContext;
  final String permissionStatus;
  final String? assistantMessageId;
  final Map<String, dynamic>? program;
  final List<Map<String, dynamic>> programs;

  factory CoachSendResult.fromJson(Map<String, dynamic> json) =>
      CoachSendResult(
        text: json['text'] as String? ?? '',
        createdAtUtc:
            DateTime.tryParse(json['createdAtUtc'] as String? ?? '')?.toUtc() ??
            DateTime.now().toUtc(),
        purpose: json['purpose'] as String? ?? 'legacy',
        limitedContext: json['limitedContext'] == true,
        permissionStatus: json['permissionStatus'] as String? ?? 'unset',
        assistantMessageId: json['assistantMessageId'] as String?,
        program: json['program'] as Map<String, dynamic>?,
        programs: (json['programs'] as List? ?? const [])
            .cast<Map<String, dynamic>>(),
      );
}

@immutable
class CoachExerciseCandidate {
  const CoachExerciseCandidate({
    required this.id,
    required this.name,
    required this.category,
    required this.primaryTargetId,
    required this.primaryTargetLabel,
    required this.isCustom,
  });

  final String id;
  final String name;
  final String category;
  final String primaryTargetId;
  final String primaryTargetLabel;
  final bool isCustom;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'category': category,
    'primaryTargetId': primaryTargetId,
    'primaryTargetLabel': primaryTargetLabel,
    'isCustom': isCustom,
  };

  factory CoachExerciseCandidate.fromJson(Map<String, dynamic> json) =>
      CoachExerciseCandidate(
        id: json['id'] as String,
        name: json['name'] as String,
        category: json['category'] as String? ?? 'Resistance',
        primaryTargetId: json['primaryTargetId'] as String? ?? 'full-body',
        primaryTargetLabel:
            json['primaryTargetLabel'] as String? ?? 'Full Body',
        isCustom: json['isCustom'] == true,
      );
}

@immutable
class CoachLoggingDraftExercise {
  const CoachLoggingDraftExercise({
    required this.exerciseId,
    required this.exerciseName,
    required this.rawExerciseName,
    required this.matched,
    required this.sets,
    required this.repetitions,
    required this.loadKg,
    required this.category,
    required this.primaryTargetId,
    required this.primaryTargetLabel,
    required this.regionKnown,
    required this.missingFields,
    required this.candidateMatches,
  });

  final String? exerciseId;
  final String exerciseName;
  final String rawExerciseName;
  final bool matched;
  final int? sets;
  final int? repetitions;
  final double? loadKg;
  final String category;
  final String? primaryTargetId;
  final String? primaryTargetLabel;
  final bool regionKnown;
  final List<String> missingFields;
  final List<CoachExerciseCandidate> candidateMatches;

  Map<String, dynamic> toJson() => {
    'exerciseId': exerciseId,
    'exerciseName': exerciseName,
    'rawExerciseName': rawExerciseName,
    'matched': matched,
    'sets': sets,
    'repetitions': repetitions,
    'loadKg': loadKg,
    'category': category,
    'primaryTargetId': primaryTargetId,
    'primaryTargetLabel': primaryTargetLabel,
    'regionKnown': regionKnown,
    'missingFields': missingFields,
    'candidateMatches': candidateMatches
        .map((candidate) => candidate.toJson())
        .toList(),
  };

  CoachLoggingDraftExercise copyWith({
    String? exerciseId,
    String? exerciseName,
    bool? matched,
    int? sets,
    int? repetitions,
    double? loadKg,
    bool clearLoad = false,
    String? category,
    String? primaryTargetId,
    String? primaryTargetLabel,
    bool? regionKnown,
    List<String>? missingFields,
  }) => CoachLoggingDraftExercise(
    exerciseId: exerciseId ?? this.exerciseId,
    exerciseName: exerciseName ?? this.exerciseName,
    rawExerciseName: rawExerciseName,
    matched: matched ?? this.matched,
    sets: sets ?? this.sets,
    repetitions: repetitions ?? this.repetitions,
    loadKg: clearLoad ? null : (loadKg ?? this.loadKg),
    category: category ?? this.category,
    primaryTargetId: primaryTargetId ?? this.primaryTargetId,
    primaryTargetLabel: primaryTargetLabel ?? this.primaryTargetLabel,
    regionKnown: regionKnown ?? this.regionKnown,
    missingFields: missingFields ?? this.missingFields,
    candidateMatches: candidateMatches,
  );

  factory CoachLoggingDraftExercise.fromJson(Map<String, dynamic> json) =>
      CoachLoggingDraftExercise(
        exerciseId: json['exerciseId'] as String?,
        exerciseName: json['exerciseName'] as String? ?? '',
        rawExerciseName: json['rawExerciseName'] as String? ?? '',
        matched: json['matched'] == true,
        sets: (json['sets'] as num?)?.toInt(),
        repetitions: (json['repetitions'] as num?)?.toInt(),
        loadKg: (json['loadKg'] as num?)?.toDouble(),
        category: json['category'] as String? ?? 'Resistance',
        primaryTargetId: json['primaryTargetId'] as String?,
        primaryTargetLabel: json['primaryTargetLabel'] as String?,
        regionKnown: json['regionKnown'] == true,
        missingFields: ((json['missingFields'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        candidateMatches: ((json['candidateMatches'] as List?) ?? const [])
            .map(
              (item) => CoachExerciseCandidate.fromJson(
                Map<String, dynamic>.from(item as Map),
              ),
            )
            .toList(),
      );
}

@immutable
class CoachLoggingDraft {
  const CoachLoggingDraft({
    required this.status,
    required this.originalText,
    required this.proposedWorkoutDate,
    required this.summary,
    required this.clarificationQuestion,
    required this.exercises,
    required this.unresolvedFields,
    required this.requiresUserConfirmation,
    required this.persisted,
    this.createdAtUtc,
    this.assistantMessageId,
    this.continuesDraft = false,
  });

  final String status; // ready | needs_clarification | reply
  final String originalText;
  final String? proposedWorkoutDate;
  final String summary;
  final String? clarificationQuestion;
  final List<CoachLoggingDraftExercise> exercises;
  final List<String> unresolvedFields;
  final bool requiresUserConfirmation;
  final bool persisted;
  final DateTime? createdAtUtc;
  final String? assistantMessageId;
  final bool continuesDraft;

  Map<String, dynamic> toJson() => {
    'status': status,
    'originalText': originalText,
    'proposedWorkoutDate': proposedWorkoutDate,
    'summary': summary,
    'clarificationQuestion': clarificationQuestion,
    'exercises': exercises.map((exercise) => exercise.toJson()).toList(),
    'unresolvedFields': unresolvedFields,
    'requiresUserConfirmation': requiresUserConfirmation,
    'persisted': persisted,
    'assistantMessageId': ?assistantMessageId,
  };

  bool get isReady => status == 'ready';
  bool get isReply => status == 'reply';

  CoachLoggingDraftExercise? get firstConfirmableUnmatched {
    for (final entry in exercises) {
      if (!entry.matched &&
          entry.regionKnown &&
          entry.primaryTargetId != null &&
          entry.exerciseName.isNotEmpty) {
        return entry;
      }
    }
    return null;
  }

  CoachLoggingDraft copyWith({
    String? status,
    String? proposedWorkoutDate,
    List<CoachLoggingDraftExercise>? exercises,
    List<String>? unresolvedFields,
    String? clarificationQuestion,
  }) => CoachLoggingDraft(
    status: status ?? this.status,
    originalText: originalText,
    proposedWorkoutDate: proposedWorkoutDate ?? this.proposedWorkoutDate,
    summary: summary,
    clarificationQuestion: clarificationQuestion ?? this.clarificationQuestion,
    exercises: exercises ?? this.exercises,
    unresolvedFields: unresolvedFields ?? this.unresolvedFields,
    requiresUserConfirmation: requiresUserConfirmation,
    persisted: persisted,
    createdAtUtc: createdAtUtc,
    assistantMessageId: assistantMessageId,
    continuesDraft: continuesDraft,
  );

  factory CoachLoggingDraft.fromJson(Map<String, dynamic> json) =>
      CoachLoggingDraft(
        status: json['status'] as String? ?? 'needs_clarification',
        originalText: json['originalText'] as String? ?? '',
        proposedWorkoutDate: json['proposedWorkoutDate'] as String?,
        summary: json['summary'] as String? ?? '',
        clarificationQuestion: json['clarificationQuestion'] as String?,
        exercises: ((json['exercises'] as List?) ?? const [])
            .map(
              (item) => CoachLoggingDraftExercise.fromJson(
                Map<String, dynamic>.from(item as Map),
              ),
            )
            .toList(),
        unresolvedFields: ((json['unresolvedFields'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        requiresUserConfirmation: json['requiresUserConfirmation'] != false,
        persisted: json['persisted'] == true,
        assistantMessageId: json['assistantMessageId'] as String?,
        createdAtUtc: DateTime.tryParse(json['createdAtUtc'] as String? ?? '')
            ?.toUtc(),
        continuesDraft: json['continuesDraft'] == true,
      );
}

class CoachApiException implements Exception {
  const CoachApiException({
    required this.message,
    required this.reason,
    this.statusCode,
    this.originalText,
  });

  final String message;
  final String reason;
  final int? statusCode;
  final String? originalText;

  bool get isNotConfigured => reason == 'NotConfigured';
  bool get isMissingPermission => reason == 'MissingPermission';
  bool get isCancelled => reason == 'Cancelled';
  bool get isTimeout => reason == 'Timeout';
  bool get isQuotaExhausted => reason == 'QuotaExhausted';

  @override
  String toString() => 'CoachApiException($reason, $statusCode): $message';
}
