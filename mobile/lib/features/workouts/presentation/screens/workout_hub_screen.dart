import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../shared/widgets/gym_hero_backdrop.dart';
import '../../../../shared/widgets/gymvia/gymvia_ui.dart';

/// The entry point for the four existing workout flows.
class WorkoutHubScreen extends StatelessWidget {
  const WorkoutHubScreen({
    required this.onLogWorkout,
    required this.onCreateProgram,
    required this.onBrowseWorkouts,
    required this.onOpenCoach,
    required this.hasDraft,
    required this.isVisible,
    this.onLogCompletedWorkout,
    super.key,
  });

  final VoidCallback onLogWorkout;
  final VoidCallback onCreateProgram;
  final VoidCallback onBrowseWorkouts;
  final VoidCallback onOpenCoach;
  final bool hasDraft;
  final bool isVisible;

  /// Records an already-completed workout at a past date and time.
  final VoidCallback? onLogCompletedWorkout;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final cards = [
      (
        key: 'workout-hub-log',
        title: 'Live workout',
        subtitle: hasDraft
            ? 'Resume workout'
            : 'Track exercises, sets and reps',
        icon: Icons.fitness_center_rounded,
        iconAsset: null,
        action: onLogWorkout,
      ),
      (
        key: 'workout-hub-library',
        title: 'Workout Library',
        subtitle: 'Find a ready-made program',
        icon: Icons.grid_view_rounded,
        iconAsset: null,
        action: onBrowseWorkouts,
      ),
      (
        key: 'workout-hub-create',
        title: 'Create a program',
        subtitle: 'Build a routine to reuse',
        icon: Icons.edit_note_rounded,
        iconAsset: 'assets/images/training.svg',
        action: onCreateProgram,
      ),
      (
        key: 'workout-hub-coach',
        title: 'AI Coach',
        subtitle: 'Chat and review suggestions',
        icon: Icons.auto_awesome_rounded,
        iconAsset: 'assets/images/coach.svg',
        action: onOpenCoach,
      ),
    ];

    return Stack(
      children: [
        const Positioned.fill(child: GymHeroBackdrop(showAccentGlow: true)),
        LayoutBuilder(
          builder: (context, c) {
            final constrained = (c.maxWidth - 32).clamp(0.0, 760.0);
            final columns =
                constrained >= 340 &&
                    MediaQuery.textScalerOf(context).scale(1) <= 1.4
                ? 2
                : 1;
            final width = (constrained - (columns - 1) * 10) / columns;
            return SingleChildScrollView(
              key: const Key('workout-hub-screen'),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
              child: Center(
                child: SizedBox(
                  width: constrained,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'GYMVIA',
                        style: GymTypography.display(
                          fontSize: 11,
                          color: colors.accent,
                          letterSpacing: 1.6,
                        ),
                      ),
                      Text(
                        'WORKOUT',
                        style: GymTypography.display(
                          fontSize: 30,
                          color: colors.text,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'Choose how you want to train.',
                        style: GymTypography.body(
                          fontSize: 14,
                          color: colors.muted,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final card in cards)
                            SizedBox(
                              width: width,
                              child: GymViaCard(
                                key: Key(card.key),
                                onTap: card.action,
                                semanticLabel:
                                    '${card.title}. ${card.subtitle}',
                                highlighted: card.key == 'workout-hub-log',
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        DecoratedBox(
                                          decoration: BoxDecoration(
                                            color: colors.accentSoft,
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.all(10),
                                            child: card.iconAsset != null
                                                ? SvgPicture.asset(
                                                    card.iconAsset!,
                                                    width: 24,
                                                    height: 24,
                                                    excludeFromSemantics: true,
                                                  )
                                                : Icon(
                                                    card.icon,
                                                    color: colors.accent,
                                                    size: 24,
                                                  ),
                                          ),
                                        ),
                                        const Spacer(),
                                        Icon(
                                          Icons.arrow_forward_rounded,
                                          size: 18,
                                          color: colors.muted,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      card.title,
                                      style: GymTypography.display(
                                        fontSize: 20,
                                        color: colors.text,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      card.subtitle,
                                      style: GymTypography.body(
                                        fontSize: 13,
                                        color: colors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (onLogCompletedWorkout != null) ...[
                        const SizedBox(height: 12),
                        _LogCompletedButton(onTap: onLogCompletedWorkout!),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _LogCompletedButton extends StatelessWidget {
  const _LogCompletedButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        key: const Key('workout-hub-log-completed'),
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          backgroundColor: colors.card,
          foregroundColor: colors.text,
          side: BorderSide(color: colors.hairline),
          minimumSize: const Size(0, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        icon: Icon(Icons.history_rounded, color: colors.accent),
        label: Text(
          'Log a completed workout',
          style: GymTypography.display(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: colors.text,
          ),
        ),
      ),
    );
  }
}
