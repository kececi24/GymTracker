import 'dart:math' as math;

import 'package:flutter/material.dart';

class VolumeTrendPainter extends CustomPainter {
  const VolumeTrendPainter({
    required this.values,
    required this.lineColor,
    required this.fillTop,
    required this.fillBottom,
    required this.baselineColor,
    this.strokeWidth = 2,
    this.showGrid = false,
    this.showPoints = false,
    this.pointFillColor,
    this.selectedIndex,
    this.topPadding = 8,
    this.bottomPadding = 6,
    this.horizontalPadding = 0,
  });

  final List<double> values;
  final Color lineColor;
  final Color fillTop;
  final Color fillBottom;
  final Color baselineColor;
  final double strokeWidth;
  final bool showGrid;
  final bool showPoints;
  final Color? pointFillColor;
  final int? selectedIndex;
  final double topPadding;
  final double bottomPadding;
  final double horizontalPadding;

  @override
  void paint(Canvas canvas, Size size) {
    final left = horizontalPadding;
    final right = math.max(left, size.width - horizontalPadding);
    final plotWidth = math.max(0.0, right - left);
    final baselineY = size.height - bottomPadding;

    if (showGrid) {
      final gridPaint = Paint()
        ..color = baselineColor
        ..strokeWidth = 1;
      for (final fraction in const [0.0, 0.5, 1.0]) {
        final y = topPadding + (baselineY - topPadding) * fraction;
        canvas.drawLine(Offset(left, y), Offset(right, y), gridPaint);
      }
    }

    if (values.isEmpty || values.every((v) => v <= 0)) {
      canvas.drawLine(
        Offset(left, baselineY),
        Offset(right, baselineY),
        Paint()
          ..color = baselineColor
          ..strokeWidth = 1.5,
      );
      return;
    }

    final maxVal = values.reduce(math.max);
    final scaleMax = maxVal <= 0 ? 1.0 : maxVal;
    final count = values.length;
    final usableHeight = math.max(1.0, baselineY - topPadding);
    final points = List<Offset>.generate(count, (i) {
      final x = count == 1 ? right : left + plotWidth * i / (count - 1);
      // Anchor strictly at zero baseline so visual heights stay proportional.
      final normalized = (values[i] / scaleMax).clamp(0.0, 1.0);
      final y = baselineY - normalized * usableHeight;
      return Offset(x, y);
    });

    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final midX = (p0.dx + p1.dx) / 2;
      line.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    final fill = Path.from(line)
      ..lineTo(points.last.dx, baselineY)
      ..lineTo(points.first.dx, baselineY)
      ..close();

    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [fillTop, fillBottom],
        ).createShader(Rect.fromLTRB(0, topPadding, size.width, baselineY)),
    );
    canvas.drawLine(
      Offset(left, baselineY),
      Offset(right, baselineY),
      Paint()
        ..color = baselineColor
        ..strokeWidth = showGrid ? 1.4 : 1.0,
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round,
    );

    if (showPoints) {
      final activeIdx = (selectedIndex ?? (points.length - 1)).clamp(
        0,
        points.length - 1,
      );
      final activePoint = points[activeIdx];
      canvas.drawLine(
        Offset(activePoint.dx, activePoint.dy),
        Offset(activePoint.dx, baselineY),
        Paint()
          ..color = lineColor.withValues(alpha: 0.30)
          ..strokeWidth = 1.2,
      );
      final innerColor = pointFillColor ?? Colors.white;
      for (var i = 0; i < points.length; i++) {
        final p = points[i];
        final isSelected = i == activeIdx;
        if (isSelected) {
          canvas.drawCircle(
            p,
            9,
            Paint()..color = lineColor.withValues(alpha: 0.22),
          );
          canvas.drawCircle(p, 5, Paint()..color = lineColor);
          canvas.drawCircle(p, 2.2, Paint()..color = innerColor);
        } else {
          canvas.drawCircle(p, 3.2, Paint()..color = lineColor);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant VolumeTrendPainter old) =>
      old.values != values ||
      old.lineColor != lineColor ||
      old.fillTop != fillTop ||
      old.baselineColor != baselineColor ||
      old.strokeWidth != strokeWidth ||
      old.showGrid != showGrid ||
      old.showPoints != showPoints ||
      old.selectedIndex != selectedIndex;
}
