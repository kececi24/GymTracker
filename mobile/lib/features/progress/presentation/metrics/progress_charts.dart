import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/gym_typography.dart';
import '../progress_formatters.dart';

/// Paints a weekly bar or line trend chart with dynamic Y-axis gutter sizing,
/// deduplicated nice ticks, slot-centered X geometry, and collision-free X
/// labels.
class WeeklyTrendPainter extends CustomPainter {
  const WeeklyTrendPainter({
    required this.values,
    required this.labels,
    required this.color,
    required this.gridColor,
    required this.labelColor,
    required this.bars,
    this.integerAxis = false,
    this.textScaler = TextScaler.noScaling,
  });

  final List<double?> values;
  final List<String> labels;
  final Color color;
  final Color gridColor;
  final Color labelColor;
  final bool bars;
  final bool integerAxis;
  final TextScaler textScaler;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 48 || size.height <= 30 || values.isEmpty) return;
    final points = values.whereType<double>().toList();
    if (points.isEmpty) return;

    final maximum = points.reduce(math.max);
    final ticks = computeNiceYAxisTicks(
      maximum,
      integerOnly: integerAxis,
      targetSteps: 2,
    );
    final scaleMaximum = ticks.last <= 0 ? 1.0 : ticks.last;

    final axisStyle = GymTypography.display(
      fontSize: 10,
      fontWeight: FontWeight.w500,
      color: labelColor,
    );

    final yPainters = <TextPainter>[
      for (final tick in ticks)
        TextPainter(
          text: TextSpan(
            text: formatCompactAxisValue(tick, integerOnly: integerAxis),
            style: axisStyle,
          ),
          textDirection: TextDirection.ltr,
          textScaler: textScaler,
          maxLines: 1,
        )..layout(),
    ];

    final xPainters = <TextPainter>[
      for (var index = 0; index < values.length; index++)
        TextPainter(
          text: TextSpan(
            text: index < labels.length ? labels[index] : 'W${index + 1}',
            style: axisStyle,
          ),
          textDirection: TextDirection.ltr,
          textScaler: textScaler,
          maxLines: 1,
        )..layout(),
    ];

    final maxYLabelWidth = yPainters.fold<double>(
      0,
      (best, painter) => math.max(best, painter.width),
    );
    final maxXLabelWidth = xPainters.fold<double>(
      24,
      (best, painter) => math.max(best, painter.width),
    );
    final maxXLabelHeight = xPainters.fold<double>(
      12,
      (best, painter) => math.max(best, painter.height),
    );

    final left = math.min(
      size.width * 0.35,
      math.max(24.0, maxYLabelWidth + 8.0),
    );
    const right = 8.0;
    final top = math.max(8.0, (yPainters.last.height / 2) + 2.0);
    final bottom = maxXLabelHeight + 10.0;

    final chart = Rect.fromLTRB(
      left,
      top,
      size.width - right,
      size.height - bottom,
    );
    if (chart.width <= 12 || chart.height <= 12) return;

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var i = 0; i < ticks.length; i++) {
      final fraction = (ticks[i] / scaleMaximum).clamp(0.0, 1.0);
      final y = chart.bottom - chart.height * fraction;
      canvas.drawLine(Offset(chart.left, y), Offset(chart.right, y), gridPaint);
      final painter = yPainters[i];
      final labelX = math.max(0.0, chart.left - painter.width - 6.0);
      painter.paint(canvas, Offset(labelX, y - painter.height / 2));
    }

    final slotWidth = chart.width / values.length;
    double slotX(int index) => chart.left + slotWidth * (index + 0.5);
    final barWidth = math.max(2.0, math.min(20.0, slotWidth * 0.55));
    final centers = <Offset?>[];

    for (var index = 0; index < values.length; index++) {
      final value = values[index];
      if (value == null) {
        centers.add(null);
        continue;
      }
      final x = slotX(index);
      final fraction = (value / scaleMaximum).clamp(0.0, 1.0);
      final y = chart.bottom - chart.height * fraction;
      centers.add(Offset(x, y));
      if (bars) {
        final barTop = math.min(y, chart.bottom - 1);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(
              x - barWidth / 2,
              barTop,
              x + barWidth / 2,
              chart.bottom,
            ),
            const Radius.circular(3),
          ),
          Paint()..color = color.withValues(alpha: .85),
        );
      }
    }

    if (!bars) {
      final linePaint = Paint()
        ..color = color
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round;
      for (var index = 1; index < centers.length; index++) {
        final previous = centers[index - 1];
        final current = centers[index];
        if (previous == null || current == null) continue;
        canvas.drawLine(previous, current, linePaint);
      }
      final dotPaint = Paint()..color = color;
      for (final point in centers.whereType<Offset>()) {
        canvas.drawCircle(point, 3.5, dotPaint);
      }
    }

    _paintXAxisLabels(
      canvas: canvas,
      size: size,
      chart: chart,
      xPainters: xPainters,
      maxXLabelWidth: maxXLabelWidth,
      slotX: slotX,
    );
  }

  @override
  bool shouldRepaint(covariant WeeklyTrendPainter oldDelegate) =>
      !listEquals(oldDelegate.values, values) ||
      !listEquals(oldDelegate.labels, labels) ||
      oldDelegate.color != color ||
      oldDelegate.gridColor != gridColor ||
      oldDelegate.labelColor != labelColor ||
      oldDelegate.bars != bars ||
      oldDelegate.integerAxis != integerAxis ||
      oldDelegate.textScaler != textScaler;
}

/// Paints a metric detail area/line chart directly in logical coordinates (no
/// distorting non-uniform scaling) with distinct Y-axis ticks, dated or
/// slot-centered points, and collision-free X-axis labels.
class DetailChartPainter extends CustomPainter {
  const DetailChartPainter({
    required this.values,
    required this.weekLabels,
    this.pointDates = const [],
    this.rangeStart,
    this.rangeEnd,
    required this.color,
    required this.card,
    required this.hairline,
    required this.muted,
    this.integerAxis = false,
    this.showSingleValueBaseline = false,
    this.showEmptyZeroBaseline = false,
    this.connectAcrossGaps = false,
    this.textScaler = TextScaler.noScaling,
  });

  final List<double?> values;
  final List<String> weekLabels;
  final List<DateTime> pointDates;
  final DateTime? rangeStart;
  final DateTime? rangeEnd;
  final Color color;
  final Color card;
  final Color hairline;
  final Color muted;
  final bool integerAxis;
  final bool showSingleValueBaseline;
  final bool showEmptyZeroBaseline;
  final bool connectAcrossGaps;
  final TextScaler textScaler;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 48 || size.height <= 40) return;

    final axisStyle = GymTypography.display(
      fontSize: 10,
      fontWeight: FontWeight.w600,
      color: muted,
    );

    final recorded = values.whereType<double>().toList();
    final showBaseline = showSingleValueBaseline && recorded.length == 1;
    final showEmptyZero = showEmptyZeroBaseline && recorded.isEmpty;
    final List<double> ticks = recorded.isEmpty
        ? (showEmptyZero ? const [0.0, 1.0] : const [])
        : computeRangeYAxisTicks(
            recorded.reduce(math.min),
            recorded.reduce(math.max),
            integerOnly: integerAxis,
            targetSteps: 3,
          );

    final yPainters = <TextPainter>[
      for (final tick in ticks)
        TextPainter(
          text: TextSpan(
            text: formatCompactAxisValue(tick, integerOnly: integerAxis),
            style: axisStyle,
          ),
          textDirection: TextDirection.ltr,
          textScaler: textScaler,
          maxLines: 1,
        )..layout(),
    ];

    final xPainters = <TextPainter>[
      for (var index = 0; index < values.length; index++)
        TextPainter(
          text: TextSpan(
            text: index < weekLabels.length
                ? weekLabels[index]
                : 'W${index + 1}',
            style: axisStyle,
          ),
          textDirection: TextDirection.ltr,
          textScaler: textScaler,
          maxLines: 1,
        )..layout(),
    ];

    final maxYLabelWidth = yPainters.fold<double>(
      0,
      (best, painter) => math.max(best, painter.width),
    );
    final maxXLabelWidth = xPainters.fold<double>(
      24,
      (best, painter) => math.max(best, painter.width),
    );
    final maxXLabelHeight = xPainters.fold<double>(
      12,
      (best, painter) => math.max(best, painter.height),
    );

    final left = ticks.isEmpty
        ? 12.0
        : math.min(size.width * 0.35, math.max(28.0, maxYLabelWidth + 8.0));
    const right = 10.0;
    final top = yPainters.isEmpty
        ? 12.0
        : math.max(10.0, (yPainters.last.height / 2) + 4.0);
    final bottom = values.isEmpty ? 12.0 : maxXLabelHeight + 12.0;

    final chart = Rect.fromLTRB(
      left,
      top,
      size.width - right,
      size.height - bottom,
    );
    if (chart.width <= 12 || chart.height <= 12) return;
    final useDates =
        pointDates.length == values.length &&
        rangeStart != null &&
        rangeEnd != null &&
        rangeEnd!.isAfter(rangeStart!);
    double pointX(int index) {
      if (showBaseline) return chart.right;
      if (!useDates) {
        return chart.left + chart.width / values.length * (index + 0.5);
      }
      final total = rangeEnd!.difference(rangeStart!).inMilliseconds;
      final elapsed = pointDates[index].difference(rangeStart!).inMilliseconds;
      return chart.left + (elapsed / total).clamp(0.0, 1.0) * chart.width;
    }

    final gridPaint = Paint()
      ..color = hairline
      ..strokeWidth = 1;

    if (ticks.isEmpty) {
      for (var row = 0; row < 4; row++) {
        final y = chart.top + (chart.height * row / 3);
        canvas.drawLine(
          Offset(chart.left, y),
          Offset(chart.right, y),
          gridPaint,
        );
      }
    } else {
      final chartMin = ticks.first;
      final chartMax = ticks.last;
      final range = math.max(chartMax - chartMin, 1e-6);

      for (var i = 0; i < ticks.length; i++) {
        final fraction = ((ticks[i] - chartMin) / range).clamp(0.0, 1.0);
        final y = chart.bottom - fraction * chart.height;
        canvas.drawLine(
          Offset(chart.left, y),
          Offset(chart.right, y),
          gridPaint,
        );
        final painter = yPainters[i];
        final labelX = math.max(0.0, chart.left - painter.width - 6.0);
        painter.paint(canvas, Offset(labelX, y - painter.height / 2));
      }

      if (values.isNotEmpty) {
        final points = <Offset?>[
          for (var index = 0; index < values.length; index++)
            if (values[index] case final value?)
              Offset(
                pointX(index),
                chart.bottom -
                    ((value - chartMin) / range).clamp(0.0, 1.0) * chart.height,
              )
            else
              null,
        ];

        final areaShader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: .32), color.withValues(alpha: 0)],
        ).createShader(chart);
        final areaPaint = Paint()..shader = areaShader;
        final linePaint = Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round;

        final linePoints = connectAcrossGaps
            ? points.whereType<Offset>().toList()
            : points;
        for (var index = 1; index < linePoints.length; index++) {
          final previous = linePoints[index - 1];
          final current = linePoints[index];
          if (previous == null || current == null) continue;
          final line = Path()
            ..moveTo(previous.dx, previous.dy)
            ..lineTo(current.dx, current.dy);
          final area = Path.from(line)
            ..lineTo(current.dx, chart.bottom)
            ..lineTo(previous.dx, chart.bottom)
            ..close();
          canvas.drawPath(area, areaPaint);
          canvas.drawPath(line, linePaint);
        }

        if (showBaseline) {
          _paintSingleValueBaseline(
            canvas,
            startX: chart.left,
            point: points.whereType<Offset>().single,
            color: color,
          );
        } else if (showEmptyZero) {
          _paintZeroConstantBaseline(
            canvas,
            left: chart.left,
            right: chart.right,
            y: chart.bottom,
            bottom: chart.bottom,
            color: color,
            strokeWidth: 2.5,
          );
        }

        final fillPaint = Paint()..color = card;
        final strokePaint = Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5;
        for (final point in points.whereType<Offset>()) {
          canvas.drawCircle(point, 4, fillPaint);
          canvas.drawCircle(point, 4, strokePaint);
        }
      } else if (showEmptyZero) {
        _paintZeroConstantBaseline(
          canvas,
          left: chart.left,
          right: chart.right,
          y: chart.bottom,
          bottom: chart.bottom,
          color: color,
          strokeWidth: 2.5,
        );
      }
    }

    if (values.isNotEmpty) {
      _paintXAxisLabels(
        canvas: canvas,
        size: size,
        chart: chart,
        xPainters: xPainters,
        maxXLabelWidth: maxXLabelWidth,
        slotX: pointX,
      );
    }
  }

  @override
  bool shouldRepaint(covariant DetailChartPainter oldDelegate) =>
      !listEquals(oldDelegate.values, values) ||
      !listEquals(oldDelegate.weekLabels, weekLabels) ||
      !listEquals(oldDelegate.pointDates, pointDates) ||
      oldDelegate.rangeStart != rangeStart ||
      oldDelegate.rangeEnd != rangeEnd ||
      oldDelegate.color != color ||
      oldDelegate.card != card ||
      oldDelegate.hairline != hairline ||
      oldDelegate.muted != muted ||
      oldDelegate.integerAxis != integerAxis ||
      oldDelegate.showSingleValueBaseline != showSingleValueBaseline ||
      oldDelegate.showEmptyZeroBaseline != showEmptyZeroBaseline ||
      oldDelegate.connectAcrossGaps != connectAcrossGaps ||
      oldDelegate.textScaler != textScaler;
}

/// Paints a compact sparkline whose slots span the full card width for any
/// period length (4, 8, or 12 weeks).
class MiniChartPainter extends CustomPainter {
  const MiniChartPainter(
    this.values,
    this.color, {
    this.pointDates = const [],
    this.rangeStart,
    this.rangeEnd,
    this.showSingleValueBaseline = false,
    this.showEmptyZeroBaseline = false,
    this.connectAcrossGaps = false,
  });

  final List<double?> values;
  final Color color;
  final List<DateTime> pointDates;
  final DateTime? rangeStart;
  final DateTime? rangeEnd;
  final bool showSingleValueBaseline;
  final bool showEmptyZeroBaseline;
  final bool connectAcrossGaps;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final recorded = values.whereType<double>().toList();
    if (recorded.isEmpty) {
      if (!showEmptyZeroBaseline) return;
      final y = size.height * 0.78;
      _paintZeroConstantBaseline(
        canvas,
        left: 2,
        right: math.max(2.0, size.width - 2.0),
        y: y,
        bottom: size.height,
        color: color,
        strokeWidth: 2,
      );
      return;
    }
    if (values.isEmpty) return;
    final showBaseline = showSingleValueBaseline && recorded.length == 1;

    final minimum = recorded.reduce(math.min);
    final maximum = recorded.reduce(math.max);
    final span = maximum - minimum;
    final slots = math.max(values.length, 1);
    final slotWidth = size.width / slots;
    final useDates =
        pointDates.length == values.length &&
        rangeStart != null &&
        rangeEnd != null &&
        rangeEnd!.isAfter(rangeStart!);
    double pointX(int index) {
      if (showBaseline) return math.max(2.0, size.width - 2.0);
      if (!useDates) return slotWidth * (index + 0.5);
      final total = rangeEnd!.difference(rangeStart!).inMilliseconds;
      final elapsed = pointDates[index].difference(rangeStart!).inMilliseconds;
      return ((elapsed / total).clamp(0.0, 1.0) * size.width).clamp(
        2.0,
        math.max(2.0, size.width - 2.0),
      );
    }

    final points = <Offset?>[
      for (var index = 0; index < values.length; index++)
        if (values[index] case final value?)
          Offset(
            pointX(index),
            span == 0
                ? size.height * 0.5
                : size.height -
                      ((value - minimum) / span) * size.height * 0.75 -
                      size.height * 0.125,
          )
        else
          null,
    ];

    final areaPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [color.withValues(alpha: .25), color.withValues(alpha: 0)],
      ).createShader(Offset.zero & size);
    final linePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;

    final linePoints = connectAcrossGaps
        ? points.whereType<Offset>().toList()
        : points;
    for (var index = 1; index < linePoints.length; index++) {
      final previous = linePoints[index - 1];
      final current = linePoints[index];
      if (previous == null || current == null) continue;
      final line = Path()
        ..moveTo(previous.dx, previous.dy)
        ..lineTo(current.dx, current.dy);
      final fill = Path.from(line)
        ..lineTo(current.dx, size.height)
        ..lineTo(previous.dx, size.height)
        ..close();
      canvas.drawPath(fill, areaPaint);
      canvas.drawPath(line, linePaint);
    }

    if (showBaseline) {
      _paintSingleValueBaseline(
        canvas,
        startX: 2,
        point: points.whereType<Offset>().single,
        color: color,
      );
    }

    final dotPaint = Paint()..color = color;
    for (final point in points.whereType<Offset>()) {
      canvas.drawCircle(point, 2, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant MiniChartPainter oldDelegate) =>
      !listEquals(oldDelegate.values, values) ||
      !listEquals(oldDelegate.pointDates, pointDates) ||
      oldDelegate.rangeStart != rangeStart ||
      oldDelegate.rangeEnd != rangeEnd ||
      oldDelegate.showSingleValueBaseline != showSingleValueBaseline ||
      oldDelegate.showEmptyZeroBaseline != showEmptyZeroBaseline ||
      oldDelegate.connectAcrossGaps != connectAcrossGaps ||
      oldDelegate.color != color;
}

void _paintZeroConstantBaseline(
  Canvas canvas, {
  required double left,
  required double right,
  required double y,
  required double bottom,
  required Color color,
  required double strokeWidth,
}) {
  if (right <= left) return;
  if (bottom > y) {
    final area = Path()
      ..moveTo(left, y)
      ..lineTo(right, y)
      ..lineTo(right, bottom)
      ..lineTo(left, bottom)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: .16), color.withValues(alpha: 0)],
        ).createShader(Rect.fromLTRB(left, y, right, bottom)),
    );
  }
  canvas.drawLine(
    Offset(left, y),
    Offset(right, y),
    Paint()
      ..color = color.withValues(alpha: .45)
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round,
  );
  final dotPaint = Paint()..color = color.withValues(alpha: .55);
  canvas.drawCircle(Offset(left, y), 2, dotPaint);
  canvas.drawCircle(Offset(right, y), 2, dotPaint);
}

void _paintSingleValueBaseline(
  Canvas canvas, {
  required double startX,
  required Offset point,
  required Color color,
}) {
  canvas.drawLine(
    Offset(startX, point.dy),
    point,
    Paint()
      ..color = color.withValues(alpha: .5)
      ..strokeWidth = 2,
  );
}

void _paintXAxisLabels({
  required Canvas canvas,
  required Size size,
  required Rect chart,
  required List<TextPainter> xPainters,
  required double maxXLabelWidth,
  required double Function(int index) slotX,
}) {
  final count = xPainters.length;
  if (count == 0) return;
  final stride = xAxisLabelStride(
    count,
    availableWidth: chart.width,
    minLabelWidth: maxXLabelWidth + 6.0,
  );
  double? lastRightEdge;
  for (var index = 0; index < count; index++) {
    if (index % stride != 0 && index != count - 1) continue;
    final painter = xPainters[index];
    final maxDx = math.max(0.0, size.width - painter.width);
    final minDx = math.min(chart.left, maxDx);
    final dx = (slotX(index) - painter.width / 2)
        .clamp(minDx, maxDx)
        .toDouble();
    if (lastRightEdge != null && dx < lastRightEdge + 4.0) continue;
    painter.paint(canvas, Offset(dx, chart.bottom + 6.0));
    lastRightEdge = dx + painter.width;
  }
}
