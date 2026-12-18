import 'package:flutter/material.dart';

import '../theme/gym_theme.dart';

/// The gradient and fine grid used behind the Home hero.
class GymHeroBackdrop extends StatelessWidget {
  const GymHeroBackdrop({
    this.showAccentGlow = false,
    this.gridOpacity = .055,
    super.key,
  });

  final bool showAccentGlow;
  final double gridOpacity;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [colors.heroStart, colors.heroEnd],
            ),
          ),
          child: CustomPaint(
            painter: _HeroGridPainter(colors.accent, gridOpacity),
          ),
        ),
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
  const _HeroGridPainter(this.accent, this.opacity);

  final Color accent;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = accent.withValues(alpha: opacity)
      ..strokeWidth = 1;
    const spacing = 38.0;
    for (var x = 0.0; x <= size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = 0.0; y <= size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _HeroGridPainter oldDelegate) =>
      accent != oldDelegate.accent || opacity != oldDelegate.opacity;
}
