import 'package:flutter/foundation.dart';

import 'coach_purpose.dart';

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
  });

  final String? id;
  final String role;
  final String text;
  final DateTime createdAtUtc;
  final String? imageData;
  final String? imageMimeType;
  final Map<String, dynamic>? program;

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
  });

  final String id;
  final String purpose;
  final List<CoachMessageItem> messages;

  factory CoachConversationDetail.fromJson(Map<String, dynamic> json) =>
      CoachConversationDetail(
        id: json['id'] as String,
        purpose: json['purpose'] as String? ?? 'legacy',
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
    this.program,
  });

  final String text;
  final DateTime createdAtUtc;
  final String purpose;
  final bool limitedContext;
  final String permissionStatus;
  final Map<String, dynamic>? program;

  factory CoachSendResult.fromJson(Map<String, dynamic> json) =>
      CoachSendResult(
        text: json['text'] as String? ?? '',
        createdAtUtc:
            DateTime.tryParse(json['createdAtUtc'] as String? ?? '')?.toUtc() ??
            DateTime.now().toUtc(),
        purpose: json['purpose'] as String? ?? 'legacy',
        limitedContext: json['limitedContext'] == true,
        permissionStatus: json['permissionStatus'] as String? ?? 'unset',
        program: json['program'] as Map<String, dynamic>?,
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
  });

  final String status; // ready | needs_clarification
  final String originalText;
  final String? proposedWorkoutDate;
  final String summary;
  final String? clarificationQuestion;
  final List<CoachLoggingDraftExercise> exercises;
  final List<String> unresolvedFields;
  final bool requiresUserConfirmation;
  final bool persisted;

  bool get isReady => status == 'ready';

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
