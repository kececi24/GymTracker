import 'package:flutter/material.dart';

import '../../../core/theme/gym_theme.dart';
import '../../profile/domain/weight_formatters.dart';

/// Server-owned purposes for the four-purpose AI Coach hub.
enum CoachPurpose {
  logging('logging'),
  insights('insights'),
  nutrition('nutrition'),
  programCreation('program_creation');

  const CoachPurpose(this.apiValue);

  final String apiValue;

  static CoachPurpose? tryParse(String? value) {
    if (value == null) return null;
    final normalized = value.trim().toLowerCase();
    for (final purpose in values) {
      if (purpose.apiValue == normalized) return purpose;
    }
    return null;
  }
}

/// Centralized configuration for each of the four AI Coach cards and chat flows.
/// Order matches the 2x2 hub layout:
/// 0: Upper left (Log workouts, Yellow)
/// 1: Upper right (Training insights, Orange)
/// 2: Lower left (Nutrition coach, Purple)
/// 3: Lower right (Create a program, Red)
@immutable
class CoachPurposeConfig {
  const CoachPurposeConfig({
    required this.purpose,
    required this.cardKey,
    required this.title,
    required this.shortLabel,
    required this.subtitle,
    required this.actionLabel,
    required this.icon,
    this.avatarAsset,
    required this.eyebrow,
    required this.welcomeHeadline,
    required this.welcomeDescription,
    required this.prompts,
    required this.composerHint,
    required this.permissionDescription,
    this.disclaimerNotice,
  });

  final CoachPurpose purpose;
  final String cardKey;
  final String title;
  final String shortLabel;
  final String subtitle;
  final String actionLabel;
  final IconData icon;
  final String? avatarAsset;
  final String eyebrow;
  final String welcomeHeadline;
  final String welcomeDescription;
  final List<String> prompts;
  final String composerHint;
  final String permissionDescription;
  final String? disclaimerNotice;

  List<String> promptsFor({required bool imperial}) {
    if (purpose != CoachPurpose.logging) return prompts;
    final bench = formatWeightLoad(70, imperial: imperial);
    final squat = formatWeightLoad(84, imperial: imperial);
    return [
      'Bench press 3x8 at $bench, then 3x12 push-ups',
      'Barbell back squat 4x6 at $squat and hanging leg raise 3x10',
      ...prompts,
    ];
  }

  Color accentColor(GymColors colors) => switch (purpose) {
    CoachPurpose.logging => colors.yellow,
    CoachPurpose.insights => colors.peach,
    CoachPurpose.nutrition => colors.purple,
    CoachPurpose.programCreation => colors.red,
  };

  /// Accessible text/icon foreground on top of [accentColor].
  Color onAccentColor(GymColors colors) {
    final bg = accentColor(colors);
    return bg.computeLuminance() > 0.35
        ? const Color(0xFF14141C)
        : Colors.white;
  }
}

const List<CoachPurposeConfig> coachPurposeConfigs = [
  CoachPurposeConfig(
    purpose: CoachPurpose.logging,
    cardKey: 'coach-hub-logging',
    title: 'Log workouts',
    shortLabel: 'LOGGING',
    subtitle: 'Turn past or daily workout notes into an editable log',
    actionLabel: 'OPEN',
    icon: Icons.edit_calendar_rounded,
    avatarAsset: 'assets/images/workout_log.svg',
    eyebrow: 'GYMVIA COACH · LOG WORKOUTS',
    welcomeHeadline: 'Paste a workout note\nto turn it into a log',
    welcomeDescription: 'Pick a date, paste rough notes or chat through unclear sets, and review everything before saving.',
    prompts: ['Help me log a past session from my notebook'],
    composerHint: 'Paste workout notes or answer a clarification...',
    permissionDescription: 'Allow Log Workouts to reference your saved primary goal and custom exercises for smoother logging.',
  ),
  CoachPurposeConfig(
    purpose: CoachPurpose.insights,
    cardKey: 'coach-hub-insights',
    title: 'Training insights',
    shortLabel: 'INSIGHTS',
    subtitle: 'Discuss history, progress, goals, and consistency',
    actionLabel: 'OPEN',
    icon: Icons.insights_rounded,
    avatarAsset: 'assets/images/muscles.svg',
    eyebrow: 'GYMVIA COACH · TRAINING INSIGHTS',
    welcomeHeadline: 'Understand your progress\nand training consistency',
    welcomeDescription: 'Ask follow-up questions grounded in your saved goals, gym story, and real workout history.',
    prompts: [
      'How consistent has my training been over the last 30 days?',
      'Which muscle groups have I trained most lately?',
      'Does my recent volume match my primary goal?',
    ],
    composerHint: 'Ask about your progress, consistency, or goals...',
    permissionDescription: 'Allow Training Insights to read your saved goals, gym story, and workout history metrics.',
  ),
  CoachPurposeConfig(
    purpose: CoachPurpose.nutrition,
    cardKey: 'coach-hub-nutrition',
    title: 'Nutrition coach',
    shortLabel: 'NUTRITION',
    subtitle: 'Discuss what and when to eat; keep advice in chat',
    actionLabel: 'OPEN',
    icon: Icons.restaurant_rounded,
    avatarAsset: 'assets/images/nutrition.svg',
    eyebrow: 'GYMVIA COACH · NUTRITION',
    welcomeHeadline: 'Fuel your training\nwith practical meal ideas',
    welcomeDescription: 'Ask what and when to eat around workouts. Advice stays in this conversation — nothing is logged as a food diary.',
    prompts: [
      'What should I eat 60–90 minutes before lifting?',
      'Give me high-protein post-workout meal ideas',
      'How should I time meals on rest days vs training days?',
    ],
    composerHint: 'Ask what or when to eat around training...',
    permissionDescription: 'Allow Nutrition Coach to read your primary training goal and recent weekly frequency for better context.',
    disclaimerNotice: 'AI nutrition advice may be wrong. You choose what to follow — advice stays in this chat only and is never saved as a food diary or meal plan.',
  ),
  CoachPurposeConfig(
    purpose: CoachPurpose.programCreation,
    cardKey: 'coach-hub-program_creation',
    title: 'Create a program',
    shortLabel: 'PROGRAMS',
    subtitle: 'Generate and review a reusable workout program',
    actionLabel: 'OPEN',
    icon: Icons.auto_awesome_mosaic_rounded,
    avatarAsset: 'assets/images/dumbell.svg',
    eyebrow: 'GYMVIA COACH · CREATE A PROGRAM',
    welcomeHeadline: 'Shape a reusable program\naround your preferences',
    welcomeDescription: 'Share your split, days per week, and focus in chat, then generate an editable program to review before saving.',
    prompts: [
      'I want a 3-day full-body program under 45 minutes',
      'Build an upper/lower split focusing on back and shoulders',
      'Design a beginner-friendly routine with my equipment',
    ],
    composerHint: 'Describe your split, days/week, or focus...',
    permissionDescription: 'Allow Create a Program to read your goals, experience level, equipment, and gym story when generating proposals.',
  ),
];

CoachPurposeConfig coachConfigFor(CoachPurpose purpose) =>
    coachPurposeConfigs.firstWhere((c) => c.purpose == purpose);
