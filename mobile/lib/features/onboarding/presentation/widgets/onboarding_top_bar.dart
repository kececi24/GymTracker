import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';

class OnboardingTopBar extends StatelessWidget {
  const OnboardingTopBar({
    required this.stepIndex,
    required this.totalSteps,
    required this.canGoBack,
    required this.saving,
    required this.themePreference,
    required this.scale,
    required this.onBack,
    required this.onToggleTheme,
    super.key,
  });

  final int stepIndex;
  final int totalSteps;
  final bool canGoBack;
  final bool saving;
  final ThemeMode themePreference;
  final double scale;
  final VoidCallback onBack;
  final VoidCallback onToggleTheme;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final s = scale;
    return Padding(
      padding: EdgeInsets.fromLTRB(14 * s, 10 * s, 18 * s, 6 * s),
      child: Row(
        children: [
          SizedBox(
            width: math.max(48.0, 48 * s),
            height: math.max(48.0, 48 * s),
            child: Visibility(
              visible: canGoBack,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: IconButton(
                key: const ValueKey('onboarding-back'),
                onPressed: saving ? null : onBack,
                tooltip: 'Go to previous step',
                icon: Icon(
                  Icons.chevron_left,
                  color: colors.text,
                  size: 27 * s,
                ),
              ),
            ),
          ),
          SizedBox(width: 6 * s),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'STEP ${stepIndex + 1} OF $totalSteps',
                  style: GymTypography.display(
                    color: colors.muted,
                    fontSize: 10 * s,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.4 * s,
                  ),
                ),
                SizedBox(height: 5 * s),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3 * s),
                  child: LinearProgressIndicator(
                    value: (stepIndex + 1) / totalSteps,
                    minHeight: 4 * s,
                    backgroundColor: colors.hairline,
                    valueColor: AlwaysStoppedAnimation(colors.accent),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 6 * s),
          IconButton(
            key: const ValueKey('onboarding-theme-toggle'),
            onPressed: saving ? null : onToggleTheme,
            tooltip: themePreference == ThemeMode.light
                ? 'Switch to dark theme'
                : 'Switch to light theme',
            icon: Icon(
              themePreference == ThemeMode.light
                  ? Icons.dark_mode_outlined
                  : Icons.light_mode_outlined,
              color: colors.text,
              size: 21 * s,
            ),
          ),
        ],
      ),
    );
  }
}
