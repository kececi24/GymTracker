import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../domain/home_models.dart';
import 'dashboard_components.dart';

class RadarChart extends StatelessWidget {
  const RadarChart({
    required this.data,
    this.size = 148,
    this.radiusFraction = .36,
    this.centerLabel = 'VOLUME',
    this.semanticLabel,
    this.pointColors,
    this.minVisualFraction = 0.0,
    this.smoothCurve = false,
    this.ghostValues,
    this.selectedIndex,
    this.onSelectIndex,
    super.key,
  });

  final List<MuscleFocusValue> data;
  final double size;
  final double radiusFraction;
  final String centerLabel;
  final String? semanticLabel;
  final List<Color>? pointColors;

  /// Optional inner visual baseline (e.g. `0.18`) used when at least one
  /// muscle group has >0% so logging 1–2 muscles still forms a legible
  /// polygon instead of collapsing into a 0-area line spike.
  final double minVisualFraction;

  /// Draws a smooth closed Catmull-Rom curve through the vertices instead of
  /// sharp straight segments.
  final bool smoothCurve;

  /// Optional previous-period / last-week values (`0..100`) rendered as a
  /// faint dashed ghost polygon behind the active shape.
  final List<double>? ghostValues;

  /// Currently highlighted vertex/spoke index (`0..data.length - 1`).
  final int? selectedIndex;

  /// Called with the nearest spoke index when the user taps the radar chart.
  final ValueChanged<int>? onSelectIndex;

  int? _hitTestSpoke(Offset localPos) {
    if (data.isEmpty) return null;
    final center = Offset(size / 2, size / 2);
    final delta = localPos - center;
    if (delta.distance < 8) return null;
    var angle = math.atan2(delta.dy, delta.dx) + math.pi / 2;
    if (angle < 0) angle += math.pi * 2;
    final step = math.pi * 2 / data.length;
    return (angle / step).round() % data.length;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final chart = SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _RadarPainter(
          data,
          colors,
          radiusFraction,
          centerLabel,
          pointColors: pointColors,
          minVisualFraction: minVisualFraction,
          smoothCurve: smoothCurve,
          ghostValues: ghostValues,
          selectedIndex: selectedIndex,
        ),
      ),
    );
    return Semantics(
      image: true,
      label: semanticLabel ?? 'Muscle volume radar chart',
      child: onSelectIndex == null
          ? chart
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (details) {
                final hit = _hitTestSpoke(details.localPosition);
                if (hit != null) onSelectIndex!(hit);
              },
              child: chart,
            ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  const _RadarPainter(
    this.data,
    this.colors,
    this.radiusFraction,
    this.centerLabel, {
    this.pointColors,
    this.minVisualFraction = 0.0,
    this.smoothCurve = false,
    this.ghostValues,
    this.selectedIndex,
  });

  final List<MuscleFocusValue> data;
  final GymColors colors;
  final double radiusFraction;
  final String centerLabel;
  final List<Color>? pointColors;
  final double minVisualFraction;
  final bool smoothCurve;
  final List<double>? ghostValues;
  final int? selectedIndex;

  double _visualFraction(double valuePercent) {
    final clamped = (valuePercent / 100).clamp(0.0, 1.0);
    if (minVisualFraction <= 0) return clamped;
    return minVisualFraction + (1 - minVisualFraction) * clamped;
  }

  Color _colorFor(int index, MuscleFocusValue item) {
    final overrides = pointColors;
    if (overrides != null && index < overrides.length) {
      return overrides[index];
    }
    return item.colorRole.resolve(colors);
  }

  Offset _point(Size size, int index, double fraction) {
    final angle = math.pi * 2 * index / data.length - math.pi / 2;
    final radius = size.shortestSide * radiusFraction * fraction;
    return size.center(Offset.zero) +
        Offset(math.cos(angle) * radius, math.sin(angle) * radius);
  }

  Path _polygon(Size size, double fraction) {
    final path = Path();
    for (var i = 0; i < data.length; i++) {
      final point = _point(size, i, fraction);
      i == 0
          ? path.moveTo(point.dx, point.dy)
          : path.lineTo(point.dx, point.dy);
    }
    return path..close();
  }

  Path _buildClosedPath(List<Offset> points, {required bool smooth}) {
    final path = Path();
    if (points.isEmpty) return path;
    if (!smooth || points.length < 3) {
      path.moveTo(points.first.dx, points.first.dy);
      for (var i = 1; i < points.length; i++) {
        path.lineTo(points[i].dx, points[i].dy);
      }
      return path..close();
    }
    final n = points.length;
    path.moveTo(points.first.dx, points.first.dy);
    for (var i = 0; i < n; i++) {
      final p0 = points[(i - 1 + n) % n];
      final p1 = points[i];
      final p2 = points[(i + 1) % n];
      final p3 = points[(i + 2) % n];
      // Standard closed Catmull-Rom to cubic Bezier conversion (tension 0.65
      // keeps curves lush without overshooting grid rings).
      const factor = 1 / 8.0;
      final c1 = Offset(
        p1.dx + (p2.dx - p0.dx) * factor,
        p1.dy + (p2.dy - p0.dy) * factor,
      );
      final c2 = Offset(
        p2.dx - (p3.dx - p1.dx) * factor,
        p2.dy - (p3.dy - p1.dy) * factor,
      );
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }
    return path..close();
  }

  void _drawDashedPath(Canvas canvas, Path path, Paint paint) {
    const dashLength = 5.0;
    const gapLength = 4.0;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = math.min(distance + dashLength, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashLength + gapLength;
      }
    }
  }

  Path _dot(Offset center, double radius) {
    final path = Path();
    for (var i = 0; i < 12; i++) {
      final angle = math.pi * 2 * i / 12;
      final x = center.dx + math.cos(angle) * radius;
      final y = center.dy + math.sin(angle) * radius;
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;
    final line = Paint()
      ..color = colors.hairline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    for (var level = 1; level <= 4; level++) {
      canvas.drawPath(_polygon(size, level / 4), line);
    }
    final activeSelection =
        selectedIndex != null &&
            selectedIndex! >= 0 &&
            selectedIndex! < data.length
        ? selectedIndex
        : null;
    for (var i = 0; i < data.length; i++) {
      final isSelected = i == activeSelection;
      final spokeColor = isSelected
          ? _colorFor(i, data[i]).withValues(alpha: 0.65)
          : colors.text.withValues(alpha: 0.12);
      final spoke = Paint()
        ..color = spokeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? 2.0 : 0.8;
      canvas.drawLine(size.center(Offset.zero), _point(size, i, 1), spoke);
    }

    // Optional faint dashed previous-period / last-week ghost outline behind main shape.
    final ghosts = ghostValues;
    if (ghosts != null &&
        ghosts.length == data.length &&
        ghosts.any((v) => v > 0)) {
      final ghostPoints = [
        for (var i = 0; i < data.length; i++)
          _point(size, i, _visualFraction(ghosts[i])),
      ];
      final ghostPath = _buildClosedPath(ghostPoints, smooth: smoothCurve);
      canvas.drawPath(
        ghostPath,
        Paint()..color = colors.muted.withValues(alpha: 0.08),
      );
      _drawDashedPath(
        canvas,
        ghostPath,
        Paint()
          ..color = colors.muted.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round,
      );
    }

    final isEmpty = data.every((item) => item.value == 0);
    final dataPoints = [
      for (var i = 0; i < data.length; i++)
        _point(size, i, _visualFraction(data[i].value)),
    ];
    final dataPath = _buildClosedPath(dataPoints, smooth: smoothCurve);
    if (!isEmpty) {
      canvas.drawPath(
        dataPath,
        Paint()
          ..shader = RadialGradient(
            colors: [
              colors.accent.withValues(alpha: 0.35),
              colors.accent.withValues(alpha: 0.05),
            ],
          ).createShader(Offset.zero & size),
      );
      canvas.drawPath(
        dataPath,
        Paint()
          ..color = colors.accent.withValues(alpha: 0.5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4,
      );
      canvas.drawPath(
        dataPath,
        Paint()
          ..color = colors.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    } else if (minVisualFraction > 0) {
      final baselinePoints = [
        for (var i = 0; i < data.length; i++)
          _point(size, i, minVisualFraction),
      ];
      final baselinePath = _buildClosedPath(
        baselinePoints,
        smooth: smoothCurve,
      );
      canvas.drawPath(
        baselinePath,
        Paint()..color = colors.accent.withValues(alpha: 0.08),
      );
      canvas.drawPath(
        baselinePath,
        Paint()
          ..color = colors.accent.withValues(alpha: 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    } else {
      canvas.drawPath(
        _dot(
          size.center(Offset.zero),
          math.max(2.5, size.shortestSide * 0.009),
        ),
        Paint()..color = colors.accent,
      );
    }
    for (var i = 0; i < data.length; i++) {
      final item = data[i];
      final itemColor = _colorFor(i, item);
      final isSelected = i == activeSelection;
      if (!isEmpty || minVisualFraction > 0) {
        final fraction = isEmpty
            ? minVisualFraction
            : _visualFraction(item.value);
        final point = _point(size, i, fraction);
        final dotRadius = math.max(3.0, size.shortestSide * 0.014);
        if (isSelected) {
          canvas.drawPath(
            _dot(point, dotRadius + 5.5),
            Paint()..color = itemColor.withValues(alpha: 0.28),
          );
          canvas.drawPath(
            _dot(point, dotRadius + 2.2),
            Paint()..color = itemColor,
          );
          canvas.drawPath(
            _dot(point, dotRadius * 0.6),
            Paint()..color = colors.card,
          );
        } else {
          canvas.drawPath(
            _dot(point, dotRadius + 2.2),
            Paint()..color = itemColor.withValues(alpha: 0.32),
          );
          canvas.drawPath(_dot(point, dotRadius), Paint()..color = itemColor);
        }
      }
      final labelPoint = _point(size, i, 1.22);
      final baseLabelColor = pointColors != null
          ? itemColor
          : (item.value >= 80 ? itemColor : colors.muted);
      final labelColor = activeSelection != null && !isSelected
          ? baseLabelColor.withValues(alpha: 0.55)
          : baseLabelColor;
      final painter = TextPainter(
        text: TextSpan(
          text: item.label,
          style: GymTypography.display(
            fontSize: math.max(
              isSelected ? 10.5 : 9.5,
              size.shortestSide * (isSelected ? 0.042 : 0.038),
            ),
            color: labelColor,
            fontWeight: FontWeight.w700,
            letterSpacing: size.shortestSide * 0.0014,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final rawLabelX = labelPoint.dx < size.width / 2 - 2
          ? labelPoint.dx - painter.width
          : labelPoint.dx > size.width / 2 + 2
          ? labelPoint.dx
          : labelPoint.dx - painter.width / 2;
      final labelX = rawLabelX
          .clamp(2.0, math.max(2.0, size.width - painter.width - 2.0))
          .toDouble();
      final labelY = (labelPoint.dy - painter.height / 2)
          .clamp(2.0, math.max(2.0, size.height - painter.height - 2.0))
          .toDouble();
      painter.paint(canvas, Offset(labelX, labelY));
    }
    final center = TextPainter(
      text: TextSpan(
        text: centerLabel,
        style: GymTypography.display(
          fontSize: math.max(7, size.shortestSide * 0.026),
          color: colors.radarLabel,
          letterSpacing: 0.3,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    center.paint(
      canvas,
      size.center(Offset(-center.width / 2, isEmpty ? 8 : -center.height / 2)),
    );
  }

  @override
  bool shouldRepaint(covariant _RadarPainter oldDelegate) =>
      data != oldDelegate.data ||
      colors != oldDelegate.colors ||
      radiusFraction != oldDelegate.radiusFraction ||
      centerLabel != oldDelegate.centerLabel ||
      pointColors != oldDelegate.pointColors ||
      minVisualFraction != oldDelegate.minVisualFraction ||
      smoothCurve != oldDelegate.smoothCurve ||
      ghostValues != oldDelegate.ghostValues ||
      selectedIndex != oldDelegate.selectedIndex;
}
