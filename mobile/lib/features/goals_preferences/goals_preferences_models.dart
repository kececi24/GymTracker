import 'package:flutter/foundation.dart';

enum GoalType {
  strength('Strength', 'Strength'),
  hypertrophy('Hypertrophy', 'Hypertrophy'),
  endurance('Endurance', 'Endurance'),
  fatLoss('FatLoss', 'Fat Loss'),
  overallFitness('OverallFitness', 'Overall Fitness');

  const GoalType(this.apiValue, this.displayLabel);
  final String apiValue;
  final String displayLabel;

  static GoalType fromApi(String? value) =>
      switch (value?.trim().toLowerCase()) {
        'hypertrophy' => GoalType.hypertrophy,
        'endurance' => GoalType.endurance,
        'fatloss' => GoalType.fatLoss,
        'overallfitness' => GoalType.overallFitness,
        _ => GoalType.strength,
      };
}

@immutable
class UserGoal {
  const UserGoal({
    required this.id,
    required this.goalType,
    required this.title,
    this.targetMetric,
    this.targetDate,
    this.isPrimary = false,
    this.isActive = true,
  });

  final String id;
  final GoalType goalType;
  final String title;
  final String? targetMetric;
  final String? targetDate;
  final bool isPrimary;
  final bool isActive;

  factory UserGoal.fromJson(Map<String, dynamic> json) => UserGoal(
    id: json['id'] as String,
    goalType: GoalType.fromApi(json['goalType'] as String?),
    title: json['title'] as String? ?? '',
    targetMetric: json['targetMetric'] as String?,
    targetDate: json['targetDate'] as String?,
    isPrimary: json['isPrimary'] as bool? ?? false,
    isActive: json['isActive'] as bool? ?? true,
  );
}

@immutable
class UserPreferences {
  const UserPreferences({
    this.experienceLevel,
    this.availableEquipment,
    this.preferredTrainingStyles,
    this.themePreference = 'dark',
    this.displayTimezone = 'UTC',
    this.workoutRemindersEnabled = true,
    this.defaultReminderLeadMinutes = 30,
    this.allowFriendRequests = false,
    this.allowWorkoutSharing = false,
    this.friendRequestsPromptAnswered = false,
    this.workoutSharingPromptDismissed = false,
    this.sex,
  });

  final String? experienceLevel;
  final String? availableEquipment;
  final String? preferredTrainingStyles;
  final String themePreference;
  final String displayTimezone;
  final bool workoutRemindersEnabled;
  final int defaultReminderLeadMinutes;
  final bool allowFriendRequests;
  final bool allowWorkoutSharing;
  final bool friendRequestsPromptAnswered;
  final bool workoutSharingPromptDismissed;
  final String? sex;

  factory UserPreferences.fromJson(Map<String, dynamic> json) =>
      UserPreferences(
        experienceLevel: json['experienceLevel'] as String?,
        availableEquipment: json['availableEquipment'] as String?,
        preferredTrainingStyles: json['preferredTrainingStyles'] as String?,
        themePreference: json['themePreference'] as String? ?? 'dark',
        displayTimezone: json['displayTimezone'] as String? ?? 'UTC',
        workoutRemindersEnabled:
            json['workoutRemindersEnabled'] as bool? ?? true,
        defaultReminderLeadMinutes:
            (json['defaultReminderLeadMinutes'] as num?)?.round() ?? 30,
        allowFriendRequests: json['allowFriendRequests'] as bool? ?? false,
        allowWorkoutSharing: json['allowWorkoutSharing'] as bool? ?? false,
        friendRequestsPromptAnswered:
            json['friendRequestsPromptAnswered'] as bool? ?? false,
        workoutSharingPromptDismissed:
            json['workoutSharingPromptDismissed'] as bool? ?? false,
        sex: json['sex'] as String?,
      );

  UserPreferences copyWith({
    String? experienceLevel,
    String? availableEquipment,
    String? preferredTrainingStyles,
    String? themePreference,
    String? displayTimezone,
    bool? workoutRemindersEnabled,
    int? defaultReminderLeadMinutes,
    bool? allowFriendRequests,
    bool? allowWorkoutSharing,
    bool? friendRequestsPromptAnswered,
    bool? workoutSharingPromptDismissed,
    String? sex,
  }) => UserPreferences(
    experienceLevel: experienceLevel ?? this.experienceLevel,
    availableEquipment: availableEquipment ?? this.availableEquipment,
    preferredTrainingStyles:
        preferredTrainingStyles ?? this.preferredTrainingStyles,
    themePreference: themePreference ?? this.themePreference,
    displayTimezone: displayTimezone ?? this.displayTimezone,
    workoutRemindersEnabled:
        workoutRemindersEnabled ?? this.workoutRemindersEnabled,
    defaultReminderLeadMinutes:
        defaultReminderLeadMinutes ?? this.defaultReminderLeadMinutes,
    allowFriendRequests: allowFriendRequests ?? this.allowFriendRequests,
    allowWorkoutSharing: allowWorkoutSharing ?? this.allowWorkoutSharing,
    friendRequestsPromptAnswered:
        friendRequestsPromptAnswered ?? this.friendRequestsPromptAnswered,
    workoutSharingPromptDismissed:
        workoutSharingPromptDismissed ?? this.workoutSharingPromptDismissed,
    sex: sex ?? this.sex,
  );
}
