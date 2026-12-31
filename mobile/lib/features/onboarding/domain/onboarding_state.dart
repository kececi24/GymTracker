import 'package:flutter/material.dart';

import '../data/onboarding_options.dart';

/// Immutable domain state for the onboarding flow.
///
/// Owns form values, unit conversions, step validation, draft serialization /
/// restoration, and backend payload construction without depending on UI
/// widgets or controllers.
@immutable
class OnboardingState {
  const OnboardingState({
    required this.uid,
    required this.initialProfile,
    required this.fallbackDisplayName,
    required this.age,
    required this.heightUnit,
    required this.heightCm,
    required this.heightFeet,
    required this.heightInches,
    required this.weightUnit,
    required this.bodyWeight,
    required this.themePreference,
    this.stepIndex = 0,
    this.editStart,
    this.editComplete,
    this.saving = false,
    this.error,
    this.goalType = '',
    this.sex = '',
    this.experienceLevel = '',
    this.gymStory = '',
    this.equipment = const <String>{},
    this.exercisePreferences = const <String>{},
    this.remindersEnabled = true,
    this.reminderLeadTime = 30,
    this.deviceTimezone,
  });

  /// Schema version written to persisted onboarding drafts.
  ///
  /// v1 (unversioned) used the legacy 8-step order:
  ///   0:goal, 1:body, 2:experienceLevel, 3:gymStory, 4:age, 5:equipment,
  ///   6:trainingStyles, 7:summary (formerly 7:privacy, 8:summary).
  /// v2 uses the current order in [OnboardingStep].
  static const int currentDraftVersion = 2;

  factory OnboardingState.fromInitialProfile({
    required String uid,
    required Map<String, dynamic> initialProfile,
    required String fallbackDisplayName,
    required ThemeMode currentTheme,
    required String? localeCountryCode,
  }) {
    final useImperial = usesImperialUnitsForCountry(localeCountryCode);

    final initialAge = (initialProfile['age'] as num?)?.round();
    final age = initialAge != null ? initialAge.clamp(16, 80) : 25;

    final sex = sexIdFromBackend(initialProfile['sex'] as String?);
    final experienceLevel = experienceIdFromBackend(
      initialProfile['experienceLevel'] as String?,
    );

    final initialHeightCm = (initialProfile['heightCm'] as num?)?.round();
    final heightCm = initialHeightCm != null
        ? initialHeightCm.clamp(120, 230)
        : 175;
    final (ft, inches) = feetAndInchesFromCm(heightCm);
    final heightFeet = ft.clamp(4, 7);
    final heightInches = inches.clamp(0, 11);
    final heightUnit = useImperial ? 'ft' : 'cm';

    final initialWeightKg =
        (initialProfile['weightKg'] as num?)?.toDouble() ?? 75.0;
    final String weightUnit;
    final int bodyWeight;
    if (useImperial) {
      weightUnit = 'lb';
      bodyWeight = lbFromKg(initialWeightKg).clamp(77, 550);
    } else {
      weightUnit = 'kg';
      bodyWeight = initialWeightKg.round().clamp(35, 250);
    }

    final equipment = Set<String>.unmodifiable(
      equipmentIdsFromBackend(initialProfile['availableEquipment'] as String?),
    );
    final exercisePreferences = Set<String>.unmodifiable(
      trainingStyleIdsFromBackend(
        initialProfile['preferredTrainingStyles'] as String?,
      ),
    );

    var goalType = '';
    final existingGoal = (initialProfile['primaryGoal'] as String? ?? '')
        .trim();
    if (existingGoal.isNotEmpty) {
      final matched = goalTypeOptions.where(
        (o) =>
            o.defaultTemplate.toLowerCase() == existingGoal.toLowerCase() ||
            o.apiType.toLowerCase() == existingGoal.toLowerCase() ||
            o.title.toLowerCase() == existingGoal.toLowerCase(),
      );
      goalType = matched.isNotEmpty ? matched.first.apiType : 'Strength';
    }

    final gymStory = (initialProfile['gymStory'] as String? ?? '').trim();

    var remindersEnabled = true;
    var reminderLeadTime = 30;
    if (initialProfile['workoutRemindersEnabled'] is bool) {
      remindersEnabled = initialProfile['workoutRemindersEnabled'] as bool;
    }
    final initialLead = (initialProfile['defaultReminderLeadMinutes'] as num?)
        ?.round();
    if (initialLead != null && const [15, 30, 60].contains(initialLead)) {
      reminderLeadTime = initialLead;
    } else if (initialLead == 0) {
      remindersEnabled = false;
    }

    // Keep the currently active theme (e.g. Light after sign-out/re-register)
    // instead of letting a brand-new backend default ('dark') override it.
    return OnboardingState(
      uid: uid,
      initialProfile: Map<String, dynamic>.unmodifiable(initialProfile),
      fallbackDisplayName: fallbackDisplayName,
      age: age,
      heightUnit: heightUnit,
      heightCm: heightCm,
      heightFeet: heightFeet,
      heightInches: heightInches,
      weightUnit: weightUnit,
      bodyWeight: bodyWeight,
      themePreference: currentTheme,
      goalType: goalType,
      sex: sex,
      experienceLevel: experienceLevel,
      gymStory: gymStory,
      equipment: equipment,
      exercisePreferences: exercisePreferences,
      remindersEnabled: remindersEnabled,
      reminderLeadTime: reminderLeadTime,
    );
  }

  final String uid;
  final Map<String, dynamic> initialProfile;
  final String fallbackDisplayName;

  final int stepIndex;
  final int? editStart;
  final int? editComplete;
  final bool saving;
  final String? error;

  final String goalType;
  final String sex;
  final String experienceLevel;
  final int age;
  final String heightUnit;
  final int heightCm;
  final int heightFeet;
  final int heightInches;
  final String weightUnit;
  final int bodyWeight;
  final String gymStory;
  final Set<String> equipment;
  final Set<String> exercisePreferences;
  final ThemeMode themePreference;
  final bool remindersEnabled;
  final int reminderLeadTime;
  final String? deviceTimezone;

  OnboardingStep get step => OnboardingStep.values[stepIndex];
  bool get isEditing => editStart != null;
  bool get isAtEditComplete => isEditing && stepIndex == editComplete;
  bool get canGoBack => stepIndex > 0 || isEditing;
  bool get isOptionalStep =>
      step == OnboardingStep.trainingStyles || step == OnboardingStep.gymStory;
  int get totalSetupSteps => OnboardingStep.values.length - 1;
  int get weightMin => weightUnit == 'kg' ? 35 : 77;
  int get weightMax => weightUnit == 'kg' ? 250 : 550;

  String get cacheUid {
    final explicit = uid.trim();
    if (explicit.isNotEmpty) return explicit;
    return (initialProfile['firebaseUid'] as String? ?? '').trim();
  }

  String get displayName {
    final fromProfile = (initialProfile['displayName'] as String? ?? '').trim();
    if (fromProfile.isNotEmpty) return fromProfile;
    final fallback = fallbackDisplayName.trim();
    if (fallback.isNotEmpty) return fallback;
    return 'Athlete';
  }

  String get firstName {
    final parts = displayName.split(RegExp(r'\s+'));
    return parts.first.isEmpty ? 'Athlete' : parts.first;
  }

  String get initials {
    final parts = displayName.trim().split(RegExp(r'\s+'));
    final value = parts
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
    return value.isEmpty ? 'AT' : value;
  }

  String get displayTimezone {
    final fromProfile = (initialProfile['displayTimezone'] as String? ?? '')
        .trim();
    if (fromProfile.isNotEmpty && fromProfile.toUpperCase() != 'UTC') {
      return fromProfile;
    }
    final detected = deviceTimezone?.trim() ?? '';
    if (detected.isNotEmpty) return detected;
    return fromProfile.isEmpty ? 'UTC' : fromProfile;
  }

  GoalTypeOption get selectedGoalOption =>
      goalTypeOptionFor(goalType.isEmpty ? 'Strength' : goalType);

  String get primaryGoalToSave => selectedGoalOption.defaultTemplate;

  String get experienceLevelLabel => experienceLevel.isEmpty
      ? 'Beginner'
      : experienceLevelForId(experienceLevel);

  double get heightCmToSave => heightUnit == 'cm'
      ? heightCm.toDouble()
      : cmFromFeetAndInches(heightFeet, heightInches);

  double get weightKgToSave =>
      weightUnit == 'kg' ? bodyWeight.toDouble() : kgFromLb(bodyWeight);

  int get totalHeightInches => ((heightFeet * 12) + heightInches).clamp(48, 90);

  bool get canContinue => switch (step) {
    OnboardingStep.welcome => true,
    OnboardingStep.ageAndSex => sex.isNotEmpty,
    OnboardingStep.goal => goalType.isNotEmpty,
    OnboardingStep.height => true,
    OnboardingStep.weight => true,
    OnboardingStep.setup => experienceLevel.isNotEmpty && equipment.isNotEmpty,
    OnboardingStep.trainingStyles => true,
    OnboardingStep.gymStory => gymStory.trim().length <= 1500,
  };

  bool get isOptionalStepEmpty => switch (step) {
    OnboardingStep.gymStory => gymStory.trim().isEmpty,
    OnboardingStep.trainingStyles => exercisePreferences.isEmpty,
    _ => false,
  };

  OnboardingState copyWith({
    int? stepIndex,
    int? editStart,
    int? editComplete,
    bool clearEdit = false,
    bool? saving,
    String? error,
    bool clearError = false,
    String? goalType,
    String? sex,
    String? experienceLevel,
    int? age,
    String? heightUnit,
    int? heightCm,
    int? heightFeet,
    int? heightInches,
    String? weightUnit,
    int? bodyWeight,
    String? gymStory,
    Set<String>? equipment,
    Set<String>? exercisePreferences,
    ThemeMode? themePreference,
    bool? remindersEnabled,
    int? reminderLeadTime,
    String? deviceTimezone,
  }) {
    return OnboardingState(
      uid: uid,
      initialProfile: initialProfile,
      fallbackDisplayName: fallbackDisplayName,
      stepIndex: stepIndex ?? this.stepIndex,
      editStart: clearEdit ? null : (editStart ?? this.editStart),
      editComplete: clearEdit ? null : (editComplete ?? this.editComplete),
      saving: saving ?? this.saving,
      error: clearError ? null : (error ?? this.error),
      goalType: goalType ?? this.goalType,
      sex: sex ?? this.sex,
      experienceLevel: experienceLevel ?? this.experienceLevel,
      age: age ?? this.age,
      heightUnit: heightUnit ?? this.heightUnit,
      heightCm: heightCm ?? this.heightCm,
      heightFeet: heightFeet ?? this.heightFeet,
      heightInches: heightInches ?? this.heightInches,
      weightUnit: weightUnit ?? this.weightUnit,
      bodyWeight: bodyWeight ?? this.bodyWeight,
      gymStory: gymStory ?? this.gymStory,
      equipment: equipment != null
          ? Set<String>.unmodifiable(equipment)
          : this.equipment,
      exercisePreferences: exercisePreferences != null
          ? Set<String>.unmodifiable(exercisePreferences)
          : this.exercisePreferences,
      themePreference: themePreference ?? this.themePreference,
      remindersEnabled: remindersEnabled ?? this.remindersEnabled,
      reminderLeadTime: reminderLeadTime ?? this.reminderLeadTime,
      deviceTimezone: deviceTimezone ?? this.deviceTimezone,
    );
  }

  Map<String, dynamic> toDraftJson() => {
    'draftVersion': currentDraftVersion,
    'stepIndex': stepIndex,
    'goalType': goalType,
    'sex': sex,
    'experienceLevel': experienceLevel,
    'age': age,
    'heightUnit': heightUnit,
    'heightCm': heightCm,
    'heightFeet': heightFeet,
    'heightInches': heightInches,
    'weightUnit': weightUnit,
    'bodyWeight': bodyWeight,
    'gymStory': gymStory,
    'equipment': equipment.toList(),
    'exercisePreferences': exercisePreferences.toList(),
    'themePreference': themeModeToBackend(themePreference),
    'remindersEnabled': remindersEnabled,
    'reminderLeadTime': reminderLeadTime,
  };

  /// Restores saved draft fields onto the current state, returning the updated
  /// state along with any theme preference that should be previewed.
  ({OnboardingState state, ThemeMode? restoredTheme}) applyDraft(
    Map<String, dynamic> draft,
  ) {
    final savedStep = (draft['stepIndex'] as num?)?.round();
    final draftVersion = (draft['draftVersion'] as num?)?.round();

    var nextGoalType = goalType;
    final savedGoalType = draft['goalType'] as String?;
    if (savedGoalType != null && savedGoalType.trim().isNotEmpty) {
      final normalizedGoal = savedGoalType.trim().toLowerCase();
      for (final option in goalTypeOptions) {
        if (option.apiType.toLowerCase() == normalizedGoal) {
          nextGoalType = option.apiType;
          break;
        }
      }
    }

    var nextSex = sex;
    final savedSex = sexIdFromBackend(draft['sex'] as String?);
    if (savedSex.isNotEmpty) nextSex = savedSex;

    var nextLevel = experienceLevel;
    final savedLevel = experienceIdFromBackend(
      draft['experienceLevel'] as String?,
    );
    if (savedLevel.isNotEmpty) nextLevel = savedLevel;

    var nextAge = age;
    final savedAge = (draft['age'] as num?)?.round();
    if (savedAge != null) nextAge = savedAge.clamp(16, 80);

    var nextHeightUnit = heightUnit;
    final savedHeightUnit = draft['heightUnit'] as String?;
    if (savedHeightUnit == 'cm' || savedHeightUnit == 'ft') {
      nextHeightUnit = savedHeightUnit!;
    }

    var nextHeightCm = heightCm;
    final savedHeightCm = (draft['heightCm'] as num?)?.round();
    if (savedHeightCm != null) nextHeightCm = savedHeightCm.clamp(120, 230);

    var nextHeightFeet = heightFeet;
    final savedHeightFeet = (draft['heightFeet'] as num?)?.round();
    if (savedHeightFeet != null) nextHeightFeet = savedHeightFeet.clamp(4, 7);

    var nextHeightInches = heightInches;
    final savedHeightInches = (draft['heightInches'] as num?)?.round();
    if (savedHeightInches != null) {
      nextHeightInches = savedHeightInches.clamp(0, 11);
    }
    final clampedTotalInches = ((nextHeightFeet * 12) + nextHeightInches).clamp(
      48,
      90,
    );
    nextHeightFeet = clampedTotalInches ~/ 12;
    nextHeightInches = clampedTotalInches % 12;

    var nextWeightUnit = weightUnit;
    final savedWeightUnit = draft['weightUnit'] as String?;
    if (savedWeightUnit == 'kg' || savedWeightUnit == 'lb') {
      nextWeightUnit = savedWeightUnit!;
    }

    final nextWeightMin = nextWeightUnit == 'kg' ? 35 : 77;
    final nextWeightMax = nextWeightUnit == 'kg' ? 250 : 550;
    var nextBodyWeight = bodyWeight;
    final savedWeight = (draft['bodyWeight'] as num?)?.round();
    if (savedWeight != null) {
      nextBodyWeight = savedWeight.clamp(nextWeightMin, nextWeightMax);
    }

    var nextGymStory = gymStory;
    final savedGymStory = draft['gymStory'] as String?;
    if (savedGymStory != null) {
      nextGymStory = savedGymStory;
    }

    var nextEquipment = equipment;
    if (draft['equipment'] is List) {
      nextEquipment = Set<String>.unmodifiable(
        sanitizeEquipmentIds((draft['equipment'] as List).whereType<String>()),
      );
    }

    var nextPreferences = exercisePreferences;
    if (draft['exercisePreferences'] is List) {
      nextPreferences = Set<String>.unmodifiable(
        sanitizeTrainingStyleIds(
          (draft['exercisePreferences'] as List).whereType<String>(),
        ),
      );
    }

    var nextTheme = themePreference;
    ThemeMode? restoredTheme;
    final savedTheme = draft['themePreference'] as String?;
    if (savedTheme != null && savedTheme.isNotEmpty) {
      nextTheme = themeModeFromBackend(savedTheme);
      restoredTheme = nextTheme;
    }

    var nextRemindersEnabled = remindersEnabled;
    if (draft['remindersEnabled'] is bool) {
      nextRemindersEnabled = draft['remindersEnabled'] as bool;
    }

    var nextLead = reminderLeadTime;
    final savedLead = (draft['reminderLeadTime'] as num?)?.round();
    if (savedLead != null && const [15, 30, 60].contains(savedLead)) {
      nextLead = savedLead;
    }

    final nextStepIndex = _resolveRestoredStepIndex(
      draftVersion: draftVersion,
      savedStep: savedStep,
      restoredSex: nextSex,
      restoredGoalType: nextGoalType,
      restoredExperienceLevel: nextLevel,
      restoredEquipment: nextEquipment,
    );

    return (
      state: copyWith(
        stepIndex: nextStepIndex,
        goalType: nextGoalType,
        sex: nextSex,
        experienceLevel: nextLevel,
        age: nextAge,
        heightUnit: nextHeightUnit,
        heightCm: nextHeightCm,
        heightFeet: nextHeightFeet,
        heightInches: nextHeightInches,
        weightUnit: nextWeightUnit,
        bodyWeight: nextBodyWeight,
        gymStory: nextGymStory,
        equipment: nextEquipment,
        exercisePreferences: nextPreferences,
        themePreference: nextTheme,
        remindersEnabled: nextRemindersEnabled,
        reminderLeadTime: nextLead,
      ),
      restoredTheme: restoredTheme,
    );
  }

  int _resolveRestoredStepIndex({
    required int? draftVersion,
    required int? savedStep,
    required String restoredSex,
    required String restoredGoalType,
    required String restoredExperienceLevel,
    required Set<String> restoredEquipment,
  }) {
    if (savedStep == null) return stepIndex;
    if (draftVersion != null && draftVersion >= currentDraftVersion) {
      return savedStep.clamp(0, OnboardingStep.values.length - 1);
    }

    // Legacy (v1, unversioned) step order:
    //   0:goal, 1:body, 2:experienceLevel, 3:gymStory, 4:age,
    //   5:equipment, 6:trainingStyles, 7+:privacy/summary.
    // Users who closed at or before legacy step 4 have not confirmed age yet,
    // so resume at ageAndSex while preserving all restored answers.
    if (savedStep <= 4) {
      return OnboardingStep.ageAndSex.index;
    }

    final int? earliestMissingRequired = restoredSex.isEmpty
        ? OnboardingStep.ageAndSex.index
        : restoredGoalType.isEmpty
        ? OnboardingStep.goal.index
        : (restoredExperienceLevel.isEmpty || restoredEquipment.isEmpty)
        ? OnboardingStep.setup.index
        : null;

    final int mappedTarget = switch (savedStep) {
      5 => OnboardingStep.setup.index,
      6 => OnboardingStep.trainingStyles.index,
      _ => OnboardingStep.gymStory.index,
    };

    if (earliestMissingRequired != null &&
        earliestMissingRequired < mappedTarget) {
      return earliestMissingRequired;
    }
    return mappedTarget;
  }

  Map<String, Object?> toOnboardingPayload({bool includeGymStory = true}) {
    final trimmedStory = includeGymStory ? gymStory.trim() : '';
    final goalOption = selectedGoalOption;
    return {
      'displayName': displayName,
      'age': age,
      if (sex.isNotEmpty) 'sex': sex,
      'heightCm': heightCmToSave,
      'weightKg': weightKgToSave,
      if (experienceLevel.isNotEmpty)
        'experienceLevel': experienceLevelForId(experienceLevel),
      'primaryGoal': primaryGoalToSave,
      'primaryGoalType': goalOption.apiType,
      'preferredTrainingStyles': trainingStylesBackendValue(
        exercisePreferences,
      ),
      'availableEquipment': equipmentBackendValue(equipment),
      'themePreference': themeModeToBackend(themePreference),
      'workoutRemindersEnabled': remindersEnabled,
      'defaultReminderLeadMinutes': remindersEnabled ? reminderLeadTime : 0,
      'displayTimezone': displayTimezone,
      if (trimmedStory.isNotEmpty) 'gymStory': trimmedStory,
    };
  }

  Map<String, dynamic> buildCompletedProfile(Map<String, dynamic> saved) => {
    ...initialProfile,
    ...saved,
    'onboardingCompleted': true,
    if (sex.isNotEmpty) 'sex': sex,
    if (experienceLevel.isNotEmpty)
      'experienceLevel': experienceLevelForId(experienceLevel),
    'workoutRemindersEnabled': remindersEnabled,
    'defaultReminderLeadMinutes': remindersEnabled ? reminderLeadTime : 0,
  };
}
