import 'package:flutter/material.dart';

import '../../../core/widgets/muscle_map.dart';
import '../../profile/domain/weight_formatters.dart';

enum OnboardingStep {
  welcome,
  ageAndSex,
  goal,
  height,
  weight,
  setup,
  trainingStyles,
  gymStory,
  // summary, // Commented out for now per redesign plan.
}

class ChoiceOption {
  const ChoiceOption(this.id, this.icon, this.title, [this.description = '']);

  final String id;
  final IconData icon;
  final String title;
  final String description;
}

class GoalTypeOption {
  const GoalTypeOption({
    required this.apiType,
    required this.icon,
    required this.title,
    required this.defaultTemplate,
    required this.description,
    required this.targetHint,
  });

  final String apiType;
  final IconData icon;
  final String title;
  final String defaultTemplate;
  final String description;
  final String targetHint;

  String targetHintFor({required bool imperial}) {
    if (!imperial) return targetHint;
    return switch (apiType) {
      'Strength' =>
        'e.g. Bench ${formatWeightLoad(100, imperial: true)} or Squat ${formatWeightLoad(140, imperial: true)}',
      'FatLoss' =>
        'e.g. Lose ${formatWeightLoad(5, imperial: true)} steadily over 12 weeks',
      _ => targetHint,
    };
  }
}

/// Canonical manual goal types (Project Plan WBS-2.1 / FR-04).
/// Each type provides an editable template text the user can keep or customize.
const goalTypeOptions = [
  GoalTypeOption(
    apiType: 'Strength',
    icon: Icons.fitness_center,
    title: 'Strength',
    defaultTemplate: 'Get stronger on main lifts',
    description: 'Increase maximal load across key compound movements.',
    targetHint: 'e.g. Bench 100 kg or Squat 140 kg',
  ),
  GoalTypeOption(
    apiType: 'Hypertrophy',
    icon: Icons.trending_up,
    title: 'Hypertrophy',
    defaultTemplate: 'Build muscle and training volume',
    description: 'Grow lean muscle with progressive weekly set volume.',
    targetHint: 'e.g. 16 weekly sets per muscle group',
  ),
  GoalTypeOption(
    apiType: 'Endurance',
    icon: Icons.bolt_outlined,
    title: 'Endurance',
    defaultTemplate: 'Stay fit and train consistently',
    description: 'Build conditioning, work capacity, and sustainable habits.',
    targetHint: 'e.g. Complete 4 sessions every week',
  ),
  GoalTypeOption(
    apiType: 'FatLoss',
    icon: Icons.local_fire_department_outlined,
    title: 'Fat Loss',
    defaultTemplate: 'Lose body fat',
    description: 'Train regularly to support sustainable fat loss.',
    targetHint: 'e.g. Lose 5 kg steadily over 12 weeks',
  ),
  GoalTypeOption(
    apiType: 'OverallFitness',
    icon: Icons.favorite_outline,
    title: 'Overall Fitness',
    defaultTemplate: 'Improve overall fitness',
    description: 'Build strength, conditioning, and stamina together.',
    targetHint: 'e.g. 3 strength + 2 cardio sessions every week',
  ),
];

const experienceLevels = [
  ChoiceOption(
    'beginner',
    Icons.flag_outlined,
    'Beginner',
    'New to training or finding my rhythm',
  ),
  ChoiceOption(
    'intermediate',
    Icons.show_chart,
    'Intermediate',
    'I train consistently',
  ),
  ChoiceOption(
    'advanced',
    Icons.workspace_premium_outlined,
    'Advanced',
    'I follow structured programs',
  ),
];

const equipmentOptions = [
  ChoiceOption('full-gym', Icons.apartment_outlined, 'Full gym'),
  ChoiceOption('dumbbells', Icons.fitness_center, 'Dumbbells'),
  ChoiceOption('barbell-rack', Icons.view_week_outlined, 'Barbell & rack'),
  ChoiceOption('machines', Icons.tune_outlined, 'Machines'),
  ChoiceOption('bodyweight', Icons.accessibility_new, 'Bodyweight only'),
];

const maxOnboardingTrainingStyles = 3;

const exercisePreferenceOptions = [
  ChoiceOption('bodybuilding', Icons.layers_outlined, 'Bodybuilding'),
  ChoiceOption('strength', Icons.fitness_center, 'Strength training'),
  ChoiceOption('powerlifting', Icons.speed_outlined, 'Powerlifting'),
  ChoiceOption('calisthenics', Icons.accessibility_new, 'Calisthenics'),
  ChoiceOption('cardio', Icons.directions_run, 'Cardio & conditioning'),
  ChoiceOption('mixed', Icons.shuffle, 'Mixed training'),
];

ChoiceOption? equipmentOptionById(String id) {
  for (final option in equipmentOptions) {
    if (option.id == id) return option;
  }
  return null;
}

ChoiceOption? exercisePreferenceOptionById(String id) {
  for (final option in exercisePreferenceOptions) {
    if (option.id == id) return option;
  }
  return null;
}

Set<String> sanitizeEquipmentIds(Iterable<String> ids) => {
  for (final id in ids)
    if (equipmentOptionById(id) != null) id,
};

Set<String> sanitizeTrainingStyleIds(Iterable<String> ids) {
  final valid = <String>{};
  for (final id in ids) {
    if (exercisePreferenceOptionById(id) == null) continue;
    valid.add(id);
    if (valid.length >= maxOnboardingTrainingStyles) break;
  }
  return valid;
}

const sexOptions = [
  ChoiceOption('male', Icons.male_rounded, 'Male'),
  ChoiceOption('female', Icons.female_rounded, 'Female'),
];

const gymStoryPromptChips = <(String label, String text)>[
  (
    'Returning after a break',
    'Returning after a break and rebuilding consistency.',
  ),
  ('Training 3x / week', 'I plan to train about 3 days a week.'),
  (
    'Joint-friendly lifts',
    'Prefer joint-friendly exercises for my shoulders and knees.',
  ),
  ('Form & consistency', 'Looking to build solid form and steady habits.'),
];

/// Countries where feet/inches and pounds are the default everyday units.
const imperialCountryCodes = {'US', 'LR', 'MM'};

bool usesImperialUnitsForCountry(String? countryCode) {
  if (countryCode == null || countryCode.trim().isEmpty) return false;
  return imperialCountryCodes.contains(countryCode.trim().toUpperCase());
}

String _wholeOrDecimal(num value) {
  final number = value.toDouble();
  return number == number.roundToDouble()
      ? number.toStringAsFixed(0)
      : number.toString();
}

String displayHeight(num? heightCm, {required bool imperial}) {
  if (heightCm == null) return imperial ? '— ft · in' : '— cm';
  if (imperial) {
    final totalInches = (heightCm / 2.54).round();
    return '${totalInches ~/ 12} ft ${totalInches % 12} in';
  }
  return '${_wholeOrDecimal(heightCm)} cm';
}

String displayWeight(num? weightKg, {required bool imperial}) {
  if (weightKg == null) return imperial ? '— lb' : '— kg';
  return imperial
      ? '${lbFromKg(weightKg.toDouble())} lb'
      : '${_wholeOrDecimal(weightKg)} kg';
}

double cmFromFeetAndInches(int feet, int inches) {
  final totalInches = (feet * 12) + inches;
  return ((totalInches * 2.54) * 10).round() / 10;
}

(int feet, int inches) feetAndInchesFromCm(int cm) {
  final totalInches = (cm / 2.54).round().clamp(48, 90);
  return (totalInches ~/ 12, totalInches % 12);
}

double kgFromLb(int lb) =>
    (weightFromDisplay(lb, imperial: true) * 10).round() / 10;

int lbFromKg(double kg) => weightForDisplay(kg, imperial: true).round();

GoalTypeOption goalTypeOptionFor(String apiType) => goalTypeOptions.firstWhere(
  (item) => item.apiType.toLowerCase() == apiType.trim().toLowerCase(),
  orElse: () => goalTypeOptions.first,
);

/// Display order of primary goal tracks shown during onboarding.
const onboardingGoalOrder = [
  'Hypertrophy',
  'FatLoss',
  'Strength',
  'OverallFitness',
  'Endurance',
];

String onboardingGoalDisplayTitle(String type) => switch (type) {
  'Strength' => 'Get stronger',
  'Hypertrophy' => 'Build muscle',
  'Endurance' => 'Improve stamina',
  'FatLoss' => 'Lose body fat',
  'OverallFitness' => 'Improve overall fitness',
  _ => goalTypeOptionFor(type).title,
};

String onboardingGoalDisplayDescription(String type) => switch (type) {
  'Strength' => 'Lift more weight over time.',
  'Hypertrophy' => 'Grow muscle with consistent training.',
  'Endurance' => 'Build stamina to keep moving longer.',
  'FatLoss' => 'Train regularly to support fat loss.',
  'OverallFitness' => 'Build strength and stamina together.',
  _ => goalTypeOptionFor(type).description,
};

String experienceLevelForId(String id) => switch (id) {
  'beginner' => 'Beginner',
  'intermediate' => 'Intermediate',
  'advanced' => 'Advanced',
  _ => id,
};

String experienceIdFromBackend(String? value) =>
    switch (value?.trim().toLowerCase()) {
      'beginner' => 'beginner',
      'intermediate' => 'intermediate',
      'advanced' => 'advanced',
      _ => '',
    };

String trainingStylesBackendValue(Iterable<String> ids) =>
    exercisePreferenceOptions
        .where((item) => ids.contains(item.id))
        .map((item) => item.title)
        .join(', ');

Set<String> trainingStyleIdsFromBackend(String? raw) {
  if (raw == null || raw.trim().isEmpty) return <String>{};
  final tokens = raw
      .split(RegExp(r'[,;\n]+'))
      .map((s) => s.trim().toLowerCase())
      .where((s) => s.isNotEmpty)
      .toSet();
  return {
    for (final option in exercisePreferenceOptions)
      if (tokens.contains(option.title.toLowerCase()) ||
          tokens.contains(option.id.toLowerCase()))
        option.id,
  };
}

/// Serializes equipment selections using tokens recognized by
/// `AiPlanningEndpoints` (`Full Gym`, `Dumbbells`, `Barbell`, `Machines`,
/// `Cable`, `Bodyweight`).
String equipmentBackendValue(Iterable<String> ids) {
  const tokenMap = {
    'full-gym': 'Full Gym',
    'dumbbells': 'Dumbbells',
    'barbell-rack': 'Barbell, Rack',
    'machines': 'Machines, Cable',
    'bodyweight': 'Bodyweight',
  };
  return equipmentOptions
      .where((item) => ids.contains(item.id))
      .map((item) => tokenMap[item.id] ?? item.title)
      .join(', ');
}

Set<String> equipmentIdsFromBackend(String? raw) {
  if (raw == null || raw.trim().isEmpty) return <String>{};
  final lower = raw.toLowerCase();
  final result = <String>{};
  if (lower.contains('full gym')) result.add('full-gym');
  if (lower.contains('dumbbell')) result.add('dumbbells');
  if (lower.contains('barbell') || lower.contains('rack')) {
    result.add('barbell-rack');
  }
  if (lower.contains('machine') || lower.contains('cable')) {
    result.add('machines');
  }
  if (lower.contains('bodyweight')) result.add('bodyweight');
  return result;
}

String themeModeToBackend(ThemeMode mode) => switch (mode) {
  ThemeMode.light => 'light',
  ThemeMode.system => 'system',
  ThemeMode.dark => 'dark',
};

ThemeMode themeModeFromBackend(String? value) =>
    switch (value?.trim().toLowerCase()) {
      'light' => ThemeMode.light,
      'system' => ThemeMode.system,
      _ => ThemeMode.dark,
    };

String sexIdFromBackend(String? value) => switch (value?.trim().toLowerCase()) {
  'male' => 'male',
  'female' => 'female',
  _ => '',
};

String sexLabelForId(String id) => switch (id.trim().toLowerCase()) {
  'male' => 'Male',
  'female' => 'Female',
  _ => '—',
};

BodyGender bodyGenderFromBackend(String? value) =>
    value?.trim().toLowerCase() == 'female'
    ? BodyGender.female
    : BodyGender.male;
