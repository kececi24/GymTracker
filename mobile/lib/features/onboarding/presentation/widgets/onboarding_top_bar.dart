import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../shared/widgets/gymvia/tactile_pressable.dart';

import 'package:flutter/services.dart';

import '../../../../core/theme/gym_typography.dart';
import '../theme/onboarding_palette.dart';

/// Nike Training Club inspired top bar featuring the GymVia biceps brand mark,
/// sleek segmented pill progress bars, back button, and optional top-right Skip.
class OnboardingTopBar extends StatelessWidget {
  const OnboardingTopBar({
    required this.currentSegment,
    required this.totalSegments,
    required this.canGoBack,
    required this.saving,
    required this.showSkip,
    required this.scale,
    required this.onBack,
    this.onSkip,
    super.key,
  });

  /// 1-based active segment index (e.g. `1..7` for the 7 setup steps).
  final int currentSegment;
  final int totalSegments;
  final bool canGoBack;
  final bool saving;
  final bool showSkip;
  final double scale;
  final VoidCallback onBack;
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) {
    final palette = OnboardingPalette.of(context);
    final s = scale;
    final buttonSize = math.max(48.0, 48 * s);

    return Padding(
      padding: EdgeInsets.fromLTRB(12 * s, 8 * s, 16 * s, 8 * s),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              if (canGoBack)
                SizedBox(
                  width: buttonSize,
                  height: buttonSize,
                  child: IconButton(
                    key: const ValueKey('onboarding-back'),
                    onPressed: saving
                        ? null
                        : () {
                            HapticFeedback.selectionClick();
                            onBack();
                          },
                    tooltip: 'Go to previous step',
                    icon: Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: palette.text,
                      size: 19 * s,
                    ),
                  ),
                )
              else
                SizedBox(width: 8 * s),
              Image.asset(
                'assets/images/biceps_logo.webp',
                width: 22 * s,
                height: 22 * s,
                fit: BoxFit.contain,
                excludeFromSemantics: true,
              ),
              SizedBox(width: 7 * s),
              Expanded(
                child: Text(
                  'GymVia',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GymTypography.body(
                    color: palette.text,
                    fontSize: 16 * s,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3 * s,
                  ),
                ),
              ),
              if (showSkip && onSkip != null)
                TextButton(
                  key: const ValueKey('onboarding-skip-step'),
                  onPressed: saving
                      ? null
                      : () {
                          HapticFeedback.selectionClick();
                          onSkip!();
                        },
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    padding: EdgeInsets.symmetric(horizontal: 10 * s),
                    foregroundColor: palette.muted,
                  ),
                  child: Text(
                    'Skip',
                    style: GymTypography.body(
                      color: palette.muted,
                      fontSize: 14 * s,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                )
              else
                Padding(
                  padding: EdgeInsets.only(right: 4 * s),
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.25,
                    child: Text(
                      'SETUP $currentSegment / $totalSegments',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GymTypography.body(
                        color: palette.muted,
                        fontSize: 10.5 * s,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0 * s,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: 6 * s),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 10 * s),
            child: Semantics(
              label: 'Setup step $currentSegment of $totalSegments',
              child: Row(
                children: [
                  for (var i = 1; i <= totalSegments; i++) ...[
                    if (i > 1) SizedBox(width: 5 * s),
                    Expanded(
                      child: AnimatedContainer(
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 220),
                        curve: kGymViaEaseOut,
                        height: 3.5 * s,
                        decoration: BoxDecoration(
                          color: i <= currentSegment
                              ? palette.accent
                              : palette.progressTrack,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
