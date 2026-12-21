import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/gym_theme.dart';
import '../../core/theme/gym_typography.dart';

/// Stadium-shaped primary CTA button.
class GymPrimaryButton extends StatelessWidget {
  const GymPrimaryButton({
    required this.label,
    required this.onPressed,
    this.buttonKey,
    this.isLoading = false,
    this.scale = 1.0,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final Key? buttonKey;
  final bool isLoading;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: double.infinity,
        minHeight: math.max(48.0, 52 * scale),
      ),
      child: FilledButton(
        key: buttonKey,
        onPressed: isLoading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: colors.accent,
          disabledBackgroundColor: colors.accent.withValues(alpha: .25),
          foregroundColor: Colors.white,
          shape: const StadiumBorder(),
          elevation: 0,
          shadowColor: colors.accent,
          padding: EdgeInsets.symmetric(
            horizontal: 20 * scale,
            vertical: 12 * scale,
          ),
        ),
        child: isLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Colors.white,
                ),
              )
            : Text(
                label,
                textAlign: TextAlign.center,
                style: GymTypography.display(
                  color: Colors.white,
                  fontSize: 15 * scale,
                  fontWeight: FontWeight.w700,
                  letterSpacing: .85 * scale,
                ),
              ),
      ),
    );
  }
}
