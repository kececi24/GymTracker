import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/theme/gym_theme.dart';

/// Shared illustrated AI Coach avatar reused across the 2x2 Coach Hub and
/// inside every purpose chat, recolored with the active purpose accent.
class CoachAvatar extends StatelessWidget {
  const CoachAvatar({
    required this.accent,
    this.size = 44,
    this.badgeIcon,
    this.avatarAsset,
    super.key,
  });

  final Color accent;
  final double size;
  final IconData? badgeIcon;
  final String? avatarAsset;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final surfaceBg = dark
        ? Color.alphaBlend(accent.withValues(alpha: 0.16), colors.card)
        : Color.alphaBlend(accent.withValues(alpha: 0.12), colors.surface);
    final visorBg = dark ? const Color(0xFF0A0B14) : const Color(0xFF1A1B27);

    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (avatarAsset != null)
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: dark ? 0.24 : 0.14),
                      blurRadius: size * 0.28,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: SvgPicture.asset(
                  avatarAsset!,
                  width: size,
                  height: size,
                  excludeFromSemantics: true,
                ),
              )
            else
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: surfaceBg,
                  border: Border.all(
                    color: accent.withValues(alpha: dark ? 0.55 : 0.45),
                    width: size >= 40 ? 1.8 : 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: dark ? 0.24 : 0.14),
                      blurRadius: size * 0.28,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: CustomPaint(
                  painter: _CoachIllustrationPainter(
                    accent: accent,
                    visorBg: visorBg,
                    bodyInk: colors.text,
                    dark: dark,
                  ),
                ),
              ),
            if (badgeIcon != null)
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  width: size * 0.42,
                  height: size * 0.42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent,
                    border: Border.all(color: colors.card, width: 1.6),
                  ),
                  child: Icon(
                    badgeIcon,
                    size: size * 0.24,
                    color: accent.computeLuminance() > 0.35
                        ? const Color(0xFF14141C)
                        : Colors.white,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CoachIllustrationPainter extends CustomPainter {
  const _CoachIllustrationPainter({
    required this.accent,
    required this.visorBg,
    required this.bodyInk,
    required this.dark,
  });

  final Color accent;
  final Color visorBg;
  final Color bodyInk;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;

    // Athletic shoulders silhouette at bottom.
    final shoulderPaint = Paint()..color = accent.withValues(alpha: 0.28);
    final shoulderPath = Path()
      ..moveTo(w * 0.2, h * 0.90)
      ..quadraticBezierTo(cx, h * 0.66, w * 0.8, h * 0.90)
      ..close();
    canvas.drawPath(shoulderPath, shoulderPaint);

    // Headset ear pods.
    final podPaint = Paint()..color = accent;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(w * 0.19, h * 0.52),
          width: w * 0.10,
          height: h * 0.22,
        ),
        Radius.circular(w * 0.05),
      ),
      podPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(w * 0.81, h * 0.52),
          width: w * 0.10,
          height: h * 0.22,
        ),
        Radius.circular(w * 0.05),
      ),
      podPaint,
    );

    // Coach helmet / head shell.
    final headRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, h * 0.50),
        width: w * 0.56,
        height: h * 0.46,
      ),
      Radius.circular(w * 0.18),
    );
    final headPaint = Paint()
      ..color = dark ? const Color(0xFF1D1E2E) : const Color(0xFFFFFFFF);
    canvas.drawRRect(headRect, headPaint);

    final headStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.045).clamp(1.0, 2.2)
      ..color = accent;
    canvas.drawRRect(headRect, headStroke);

    // Top athletic headband / signal crest.
    final crestPaint = Paint()
      ..color = accent
      ..strokeCap = StrokeCap.round
      ..strokeWidth = (w * 0.055).clamp(1.2, 2.6);
    canvas.drawLine(
      Offset(cx - w * 0.10, h * 0.22),
      Offset(cx + w * 0.10, h * 0.22),
      crestPaint,
    );

    // Visor face plate.
    final visorRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, h * 0.51),
        width: w * 0.44,
        height: h * 0.24,
      ),
      Radius.circular(w * 0.09),
    );
    canvas.drawRRect(visorRect, Paint()..color = visorBg);

    // Expressive glowing eyes inside visor.
    final eyePaint = Paint()..color = accent;
    canvas.drawCircle(Offset(cx - w * 0.10, h * 0.50), w * 0.048, eyePaint);
    canvas.drawCircle(Offset(cx + w * 0.10, h * 0.50), w * 0.048, eyePaint);

    // Subtle encouraging smile arc.
    final smilePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.038).clamp(1.0, 1.8)
      ..strokeCap = StrokeCap.round
      ..color = accent.withValues(alpha: 0.9);
    final smileRect = Rect.fromCenter(
      center: Offset(cx, h * 0.54),
      width: w * 0.14,
      height: h * 0.09,
    );
    canvas.drawArc(smileRect, 0.2, 2.74, false, smilePaint);
  }

  @override
  bool shouldRepaint(covariant _CoachIllustrationPainter oldDelegate) =>
      oldDelegate.accent != accent ||
      oldDelegate.visorBg != visorBg ||
      oldDelegate.dark != dark;
}
