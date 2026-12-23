import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../shared/widgets/gym_hero_backdrop.dart';

/// The entry point for the four existing workout flows.
class WorkoutHubScreen extends StatefulWidget {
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
  State<WorkoutHubScreen> createState() => _WorkoutHubScreenState();
}

class _WorkoutHubScreenState extends State<WorkoutHubScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shineController;

  @override
  void initState() {
    super.initState();
    _shineController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateAnimation();
  }

  @override
  void didUpdateWidget(covariant WorkoutHubScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isVisible != widget.isVisible) _updateAnimation();
  }

  void _updateAnimation() {
    if (widget.isVisible && !MediaQuery.disableAnimationsOf(context)) {
      if (!_shineController.isAnimating) _shineController.repeat();
    } else {
      _shineController.stop();
    }
  }

  @override
  void dispose() {
    _shineController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final animationsEnabled =
        widget.isVisible && !MediaQuery.disableAnimationsOf(context);
    final cards = [
      (
        key: 'workout-hub-log',
        title: 'Live workout',
        subtitle: widget.hasDraft
            ? 'Resume workout'
            : 'Track exercises, sets and reps',
        icon: Icons.fitness_center_rounded,
        iconAsset: null,
        action: widget.onLogWorkout,
      ),
      (
        key: 'workout-hub-library',
        title: 'Workout Library',
        subtitle: 'Find a ready-made program',
        icon: Icons.grid_view_rounded,
        iconAsset: null,
        action: widget.onBrowseWorkouts,
      ),
      (
        key: 'workout-hub-create',
        title: 'Create a program',
        subtitle: 'Build a routine to reuse',
        icon: Icons.edit_note_rounded,
        iconAsset: 'assets/images/training.svg',
        action: widget.onCreateProgram,
      ),
      (
        key: 'workout-hub-coach',
        title: 'AI Coach',
        subtitle: 'Chat and review suggestions',
        icon: Icons.auto_awesome_rounded,
        iconAsset: 'assets/images/coach.svg',
        action: widget.onOpenCoach,
      ),
    ];

    return Stack(
      children: [
        const Positioned.fill(child: GymHeroBackdrop(showAccentGlow: true)),
        LayoutBuilder(
          builder: (context, constraints) {
            final maxWidth = (constraints.maxWidth - 24).clamp(0.0, 900.0);
            final twoColumns = maxWidth >= 320;
            final cardWidth = twoColumns ? (maxWidth - 12) / 2 : maxWidth;
            return SingleChildScrollView(
              key: const Key('workout-hub-screen'),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Stack(
                  children: [
                    const Positioned.fill(
                      child: GymHeroBackdrop(showAccentGlow: true),
                    ),
                    Align(
                      alignment: Alignment.topCenter,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 112),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 900),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'GYMVIA',
                                style: GymTypography.display(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.5,
                                  color: colors.accent,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                'WORKOUT',
                                style: GymTypography.display(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w700,
                                  color: colors.text,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                'Choose how you want to train.',
                                style: GymTypography.body(
                                  fontSize: 14,
                                  color: colors.muted,
                                ),
                              ),
                              const SizedBox(height: 24),
                              Wrap(
                                spacing: 12,
                                runSpacing: 12,
                                children: [
                                  for (final (index, card) in cards.indexed)
                                    _HubCard(
                                      cardKey: Key(card.key),
                                      width: cardWidth,
                                      title: card.title,
                                      subtitle: card.subtitle,
                                      icon: card.icon,
                                      iconAsset: card.iconAsset,
                                      onTap: card.action,
                                      shineAnimation: _shineController,
                                      shineIndex: index,
                                      animationsEnabled: animationsEnabled,
                                    ),
                                ],
                              ),
                              if (widget.onLogCompletedWorkout != null) ...[
                                const SizedBox(height: 12),
                                _LogCompletedButton(
                                  onTap: widget.onLogCompletedWorkout!,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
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

class _HubCard extends StatelessWidget {
  const _HubCard({
    required this.cardKey,
    required this.width,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.iconAsset,
    required this.onTap,
    required this.shineAnimation,
    required this.shineIndex,
    required this.animationsEnabled,
  });

  final Key cardKey;
  final double width;
  final String title;
  final String subtitle;
  final IconData icon;
  final String? iconAsset;
  final VoidCallback onTap;
  final Animation<double> shineAnimation;
  final int shineIndex;
  final bool animationsEnabled;

  Widget _icon(double size, Color color) => iconAsset == null
      ? Icon(icon, color: color, size: size)
      : SvgPicture.asset(
          iconAsset!,
          width: size,
          height: size,
          fit: BoxFit.contain,
          excludeFromSemantics: true,
        );

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: shineAnimation,
        builder: (context, child) {
          final cardProgress = shineAnimation.value * 4 - shineIndex;
          final shining =
              animationsEnabled && cardProgress >= 0 && cardProgress < 1;
          final progress = shining ? cardProgress.clamp(0.0, 1.0) : 0.0;
          final glow = shining ? 1 - ((progress * 2) - 1).abs() : 0.0;
          return Semantics(
            button: true,
            label: '$title. $subtitle',
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: .12),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                  if (shining)
                    BoxShadow(
                      color: colors.accent.withValues(
                        alpha: (dark ? .18 : .32) * glow,
                      ),
                      blurRadius: dark ? 16 : 22,
                      spreadRadius: dark ? 1 : 3,
                    ),
                ],
              ),
              child: Material(
                color: colors.card,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                  side: BorderSide(
                    color: dark && shining
                        ? Color.lerp(
                            colors.hairline,
                            colors.accent.withValues(alpha: .42),
                            glow,
                          )!
                        : colors.hairline,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: cardKey,
                  onTap: onTap,
                  child: SizedBox(
                    width: width,
                    height: 250 + (textScale - 1).clamp(0.0, 2.0) * 120,
                    child: Stack(
                      children: [
                        child!,
                        if (shining && !dark)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Transform.translate(
                                  offset: Offset(
                                    (-.35 + 1.4 * progress) * width,
                                    0,
                                  ),
                                  child: Transform.rotate(
                                    angle: -.28,
                                    child: Container(
                                      width: width * .24,
                                      height: 280,
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            Colors.white.withValues(alpha: 0),
                                            Colors.white.withValues(alpha: .24),
                                            Colors.white.withValues(alpha: 0),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
        child: Stack(
          children: [
            Positioned(
              right: -8,
              bottom: -8,
              child: Opacity(opacity: .07, child: _icon(110, colors.accent)),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: colors.accent.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: _icon(27, colors.accent),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GymTypography.display(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: colors.text,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GymTypography.body(
                      fontSize: 12,
                      color: colors.muted,
                    ),
                  ),
                  const Spacer(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        'OPEN',
                        style: GymTypography.display(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: .7,
                          color: colors.accent,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Icon(
                        Icons.arrow_forward_rounded,
                        color: colors.accent,
                        size: 17,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
