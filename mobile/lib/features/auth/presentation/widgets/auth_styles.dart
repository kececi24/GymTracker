import 'package:flutter/material.dart';

const authPage = Color(0xFF050508);
const authHeroStart = Color(0xFF0A0A14);
const authHeroEnd = Color(0xFF0D0D1C);
const authCard = Color(0xFF13131F);
const authText = Color(0xFFF0F0F8);
const authMuted = Color(0xFF77778F);
const authAccent = Color(0xFFFF3D00);
const authHairline = Color(0x1FFFFFFF);

class AuthEntryBackground extends StatelessWidget {
  const AuthEntryBackground({super.key});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [authHeroStart, authHeroEnd],
      ),
    ),
    child: Stack(
      children: [
        Positioned(
          left: -90,
          right: -30,
          bottom: -170,
          height: 420,
          child: DecoratedBox(
            key: const ValueKey('auth-entry-glow'),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [authAccent.withValues(alpha: .23), Colors.transparent],
              ),
            ),
          ),
        ),
        const Positioned.fill(
          child: CustomPaint(
            key: ValueKey('auth-entry-grid'),
            painter: _AuthEntryGridPainter(authAccent),
          ),
        ),
      ],
    ),
  );
}

class _AuthEntryGridPainter extends CustomPainter {
  const _AuthEntryGridPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: .035)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 38) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += 38) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _AuthEntryGridPainter oldDelegate) =>
      oldDelegate.color != color;
}

class AuthBackground extends StatelessWidget {
  const AuthBackground({super.key});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [authHeroStart, authPage],
      ),
    ),
    child: Align(
      alignment: const Alignment(0.85, -0.9),
      child: Container(
        width: 220,
        height: 220,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [authAccent.withValues(alpha: .12), Colors.transparent],
          ),
        ),
      ),
    ),
  );
}
