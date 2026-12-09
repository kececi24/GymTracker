import 'package:flutter/material.dart';

enum OnboardingStep {
  age,
  body,
  goal,
  exercisePreferences,
  experience,
  equipment,
  theme,
  summary,
  notifications,
  permission,
}

class ChoiceOption {
  const ChoiceOption(this.id, this.emoji, this.title, [this.description = '']);

  final String id;
  final String emoji;
  final String title;
  final String description;
}

const onboardingGoals = [
  ChoiceOption(
    'build-muscle',
    '🧱',
    'Build Muscle',
    'Add size and shape with hypertrophy training.',
  ),
  ChoiceOption(
    'get-stronger',
    '⚡',
    'Get Stronger',
    'Increase strength across your main lifts.',
  ),
  ChoiceOption(
    'powerlifting',
    '🏋️',
    'Powerlifting',
    'Focus on squat, bench, and deadlift performance.',
  ),
  ChoiceOption(
    'lose-fat',
    '🔥',
    'Lose Fat',
    'Train consistently while improving body composition.',
  ),
  ChoiceOption(
    'stay-fit',
    '🌟',
    'Stay Fit',
    'Build a balanced, sustainable fitness routine.',
  ),
];

const experienceLevels = [
  ChoiceOption(
    'beginner',
    '🌱',
    'Beginner',
    'I am building my training foundation.',
  ),
  ChoiceOption(
    'intermediate',
    '📈',
    'Intermediate',
    'I train consistently and know the main lifts.',
  ),
  ChoiceOption(
    'advanced',
    '🏆',
    'Advanced',
    'I follow structured programming and progression.',
  ),
];

const equipmentOptions = [
  ChoiceOption('full-gym', '🏢', 'Full gym'),
  ChoiceOption('dumbbells', '🏋️', 'Dumbbells'),
  ChoiceOption('barbell-rack', '⚙️', 'Barbell & rack'),
  ChoiceOption('machines', '🎛️', 'Machines'),
  ChoiceOption('bodyweight', '🤸', 'Bodyweight only'),
];

const exercisePreferenceOptions = [
  ChoiceOption('bodybuilding', '🏗️', 'Bodybuilding'),
  ChoiceOption('strength', '⚡', 'Strength training'),
  ChoiceOption('powerlifting', '🏋️', 'Powerlifting'),
  ChoiceOption('calisthenics', '🤸', 'Calisthenics'),
  ChoiceOption('cardio', '🏃', 'Cardio & conditioning'),
  ChoiceOption('mixed', '🔀', 'Mixed training'),
];

/// Countries where feet/inches and pounds are the default everyday units.
const imperialCountryCodes = {'US', 'LR', 'MM'};

bool usesImperialUnitsForCountry(String? countryCode) {
  if (countryCode == null || countryCode.trim().isEmpty) return false;
  return imperialCountryCodes.contains(countryCode.trim().toUpperCase());
}

double cmFromFeetAndInches(int feet, int inches) {
  final totalInches = (feet * 12) + inches;
  return ((totalInches * 2.54) * 10).round() / 10;
}

(int feet, int inches) feetAndInchesFromCm(int cm) {
  final totalInches = (cm / 2.54).round().clamp(48, 95);
  return (totalInches ~/ 12, totalInches % 12);
}

double kgFromLb(int lb) => ((lb / 2.20462) * 10).round() / 10;

int lbFromKg(double kg) => (kg * 2.20462).round();

String goalTitleForId(String id) =>
    onboardingGoals.where((item) => item.id == id).firstOrNull?.title ?? id;

String experienceLevelForId(String id) => switch (id) {
  'beginner' => 'Beginner',
  'intermediate' => 'Intermediate',
  'advanced' => 'Advanced',
  _ => id,
};

String trainingStylesBackendValue(Iterable<String> ids) =>
    exercisePreferenceOptions
        .where((item) => ids.contains(item.id))
        .map((item) => item.title)
        .join(', ');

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
