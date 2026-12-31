import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../application/coach_purpose.dart';
import 'coach_avatar.dart';

/// Square-feeling hub card modeled after [WorkoutHubScreen] with purpose-specific
/// accent color, illustrated [CoachAvatar], distinct icon badge, and reduced-motion support.
class CoachHubCard extends StatelessWidget {
  const CoachHubCard({
    required this.config,
    required this.width,
    required this.onTap,
    required this.shineAnimation,
    required this.shineIndex,
    required this.animationsEnabled,
    this.hasSavedHistory = false,
    super.key,
  });

  final CoachPurposeConfig config;
  final double width;
  final VoidCallback onTap;
  final Animation<double> shineAnimation;
  final int shineIndex;
  final bool animationsEnabled;
  final bool hasSavedHistory;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final accent = switch (config.purpose) {
      CoachPurpose.logging => colors.yellow,
      CoachPurpose.programCreation => colors.accent,
      CoachPurpose.nutrition =>
        Theme.of(context).brightness == Brightness.dark
            ? GymViaPalette.coralFlame.bright
            : GymViaPalette.coralFlame.deep,
      CoachPurpose.insights =>
        Theme.of(context).brightness == Brightness.dark
            ? GymViaPalette.skyCyan.bright
            : GymViaPalette.skyCyan.deep,
    };
    final dark = Theme.of(context).brightness == Brightness.dark;
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final cardHeight = 252 + (textScale - 1).clamp(0.0, 2.0) * 140;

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
            label: '${config.title}. ${config.subtitle}',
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
                      color: accent.withValues(
                        alpha: (dark ? .20 : .28) * glow,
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
                            accent.withValues(alpha: .28),
                            accent.withValues(alpha: .65),
                            glow,
                          )!
                        : accent.withValues(alpha: dark ? .24 : .28),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: Key(config.cardKey),
                  onTap: onTap,
                  child: SizedBox(
                    width: width,
                    height: cardHeight,
                    child: Stack(
                      children: [
                        child!,
                        if (shining)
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
                                      height: cardHeight + 40,
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            Colors.white.withValues(alpha: 0),
                                            Colors.white.withValues(
                                              alpha: dark ? .10 : .24,
                                            ),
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
              left: -10,
              bottom: -10,
              child: Icon(
                config.icon,
                size: 108,
                color: accent.withValues(alpha: dark ? .09 : .08),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      CoachAvatar(
                        accent: accent,
                        size: 46,
                        badgeIcon: config.icon,
                        avatarAsset: config.avatarAsset,
                      ),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: dark ? .16 : .12),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            config.shortLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GymTypography.display(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              letterSpacing: .8,
                              color: accent,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    config.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GymTypography.display(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: colors.text,
                      height: 1.12,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: Text(
                      config.subtitle,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: GymTypography.body(
                        fontSize: 12,
                        color: colors.muted,
                        height: 1.35,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (hasSavedHistory)
                        Flexible(
                          child: Text(
                            'CONTINUES',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GymTypography.display(
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                              letterSpacing: .6,
                              color: colors.muted,
                            ),
                          ),
                        )
                      else
                        const SizedBox.shrink(),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            config.actionLabel,
                            style: GymTypography.display(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: .7,
                              color: accent,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.arrow_forward_rounded,
                            color: accent,
                            size: 16,
                          ),
                        ],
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
