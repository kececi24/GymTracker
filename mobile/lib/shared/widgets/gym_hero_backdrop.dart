import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/gym_theme.dart';

/// Gradient, grid, and optional glow for hero and full-screen layouts.
class GymHeroBackdrop extends StatelessWidget {
  const GymHeroBackdrop({
    this.showAccentGlow = false,
    this.gridOpacity = .055,
    super.key,
  }) : _authScale = null,
       _child = null;

  const GymHeroBackdrop.auth({
    required double scale,
    required Widget this._child,
    super.key,
  }) : showAccentGlow = true,
       gridOpacity = .035,
       _authScale = scale;

  final bool showAccentGlow;
  final double gridOpacity;
  final double? _authScale;
  final Widget? _child;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final scale = _authScale;
    final gradient = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [colors.heroStart, colors.heroEnd],
        ),
      ),
    );
    final grid = CustomPaint(
      painter: _HeroGridPainter(
        colors.accent,
        gridOpacity,
        scale == null ? 38.0 : math.max(24.0, 38.0 * scale),
      ),
    );
    if (scale != null) {
      return Stack(
        children: [
          Positioned.fill(child: gradient),
          Positioned(
            left: -90 * scale,
            right: -30 * scale,
            bottom: -170 * scale,
            height: 420 * scale,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    colors.accent.withValues(alpha: .23),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned.fill(child: grid),
          Positioned.fill(child: _child!),
        ],
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        gradient,
        grid,
        if (showAccentGlow)
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(.65, .65),
                radius: 1.05,
                colors: [
                  colors.accent.withValues(alpha: .16),
                  colors.accent.withValues(alpha: .035),
                  Colors.transparent,
                ],
                stops: const [0, .45, 1],
              ),
            ),
          ),
      ],
    );
  }
}

class _HeroGridPainter extends CustomPainter {
  const _HeroGridPainter(this.accent, this.opacity, this.spacing);

  final Color accent;
  final double opacity;
  final double spacing;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = accent.withValues(alpha: opacity)
      ..strokeWidth = 1;
    for (var x = 0.0; x <= size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = 0.0; y <= size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _HeroGridPainter oldDelegate) =>
      accent != oldDelegate.accent ||
      opacity != oldDelegate.opacity ||
      spacing != oldDelegate.spacing;
}
